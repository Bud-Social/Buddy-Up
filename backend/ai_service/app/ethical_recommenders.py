"""Ethical recommendation and platform-governance models.

This module is the serving-side companion to the local notebooks:
``banded_recommender.ipynb``, ``multimodal_jepa_bagging.ipynb`` and the two
RL/attention notebooks.  It deliberately keeps the policy layer separate
from the learned ranker.  A learned model may estimate relevance, but it may
not override exposure, safety, consent, or user-control constraints.

The four models are:

1. :class:`BandedAttentionRanker` — a bootstrap ensemble of linear experts
   with group attention, uncertainty-aware exploration, diversity and fatigue
   penalties.  It serves posts, products, communities, gyms and routines.
2. :class:`OverlapSegmentClassifier` — a multi-label prototype classifier.
   Items can belong to overlapping segments, so fitness + beginner + local is
   not forced into one mutually-exclusive label.
3. :class:`CounterfactualTrajectoryModel` — a small transition model that
   simulates candidate sequences before they are shown.  It reports uplift,
   risk, fatigue, overfit and room for change rather than pretending to know a
   user's future.
4. :class:`GovernanceController` — a hard/soft policy gate that translates the
   previous outputs into allow, reduce, explore, review, or stop decisions.

These are intentionally dependency-light NumPy models.  JEPA embeddings,
RL policies and larger neural rankers can provide the feature vectors, while
this layer remains deterministic, auditable and safe when those artifacts are
unavailable.
"""

from __future__ import annotations

import json
import os
from dataclasses import dataclass
from functools import lru_cache
from typing import Any, Iterable, Mapping, Sequence

import numpy as np


DEFAULT_SEGMENTS = (
    'fitness', 'nutrition', 'wellness', 'beginner', 'advanced', 'local',
    'community', 'gym', 'marketplace', 'routine', 'sponsored', 'medical_claim',
)


def _sigmoid(value: np.ndarray | float) -> np.ndarray | float:
    return 1.0 / (1.0 + np.exp(-np.clip(value, -30.0, 30.0)))


def _softmax(values: Sequence[float], temperature: float = 1.0) -> np.ndarray:
    arr = np.asarray(values, dtype=np.float64) / max(float(temperature), 1e-6)
    arr -= np.max(arr) if arr.size else 0.0
    exp = np.exp(arr)
    return exp / max(float(exp.sum()), 1e-12)


def _bounded(value: float, low: float = 0.0, high: float = 1.0) -> float:
    return float(np.clip(float(value), low, high))


def _vector(value: Any, dim: int) -> np.ndarray:
    if value is None:
        return np.zeros(dim, dtype=np.float64)
    arr = np.asarray(value, dtype=np.float64).reshape(-1)
    if arr.size >= dim:
        return arr[:dim]
    return np.pad(arr, (0, dim - arr.size))


@dataclass(frozen=True)
class RecommendationPolicy:
    """Policy knobs shared by all surfaces.

    ``acceptable_reach`` is the maximum share of a user's recent feed that a
    tactic or segment may occupy.  ``non_acceptable_reach`` is a hard stop.
    The controller never uses protected attributes as recommendation signals.
    """

    acceptable_reach: float = 0.35
    non_acceptable_reach: float = 0.60
    max_repeated_author: int = 2
    max_repeated_segment: int = 3
    max_risk: float = 0.35
    max_fatigue: float = 0.70
    exploration_rate: float = 0.12
    min_diversity: float = 0.35
    overfit_threshold: float = 0.25
    change_threshold: float = 0.18
    stop_threshold: float = 0.45


@dataclass(frozen=True)
class RecommendationDecision:
    item_id: str
    domain: str
    score: float
    relevance: float
    uncertainty: float
    diversity: float
    novelty: float
    risk: float
    fatigue: float
    action: str
    explanation: tuple[str, ...] = ()


class BandedAttentionRanker:
    """Bagged, group-attention ranker with uncertainty-aware exploration.

    For item feature groups ``g`` and ensemble member ``m``:

       a_g = softmax(q_g·x_g / τ)
       s_m = Σ_g a_g w_mg·x_g
       score = mean(s_m) + α·std(s_m) + ν·novelty + δ·diversity
               - ρ·risk - φ·fatigue

    A member joins the bag only after its validation score enters a band and
    survives a grace period.  In serving, untrained members are represented by
    deterministic bootstrap projections; a deployed trained ensemble can pass
    its weights through ``set_members``.
    """

    def __init__(self, dimension: int = 16, members: int = 8, seed: int = 7):
        self.dimension = dimension
        self.members = max(2, members)
        rng = np.random.default_rng(seed)
        self._weights = rng.normal(0.0, 1.0 / np.sqrt(dimension), (self.members, dimension))
        self._queries = rng.normal(0.0, 0.25, (self.members, dimension))

    def set_members(self, weights: Sequence[Sequence[float]], queries: Sequence[Sequence[float]] | None = None) -> None:
        weights_arr = np.asarray(weights, dtype=np.float64)
        if weights_arr.ndim != 2 or weights_arr.shape[1] != self.dimension:
            raise ValueError(f'weights must have shape (members, {self.dimension})')
        self._weights = weights_arr
        self.members = weights_arr.shape[0]
        if queries is not None:
            queries_arr = np.asarray(queries, dtype=np.float64)
            if queries_arr.shape != weights_arr.shape:
                raise ValueError('queries must have the same shape as weights')
            self._queries = queries_arr

    def load_calibration(self, calibration: Mapping[str, Any]) -> None:
        """Load a validated offline calibration artifact.

        Calibration changes relevance estimation only. Governance constraints
        remain owned by :class:`RecommendationPolicy` and are never replaced
        by learned weights.
        """
        weights = calibration.get('weights')
        queries = calibration.get('queries')
        if weights is None:
            raise ValueError('calibration is missing weights')
        self.set_members(weights, queries)

    def _attention(self, x: np.ndarray, query: np.ndarray) -> np.ndarray:
        # Four stable groups: identity/context, quality, freshness, and trust.
        groups = np.array_split(x, 4)
        logits = [float(query[:len(g)] @ g) for g in groups]
        return _softmax(logits, temperature=0.35)

    def _member_score(self, x: np.ndarray, member: int) -> float:
        attention = self._attention(x, self._queries[member])
        groups = np.array_split(x, 4)
        return float(sum(attention[i] * (self._weights[member][:len(g)] @ g) for i, g in enumerate(groups)))

    def rank(
        self,
        candidates: Iterable[Mapping[str, Any]],
        *,
        domain: str,
        policy: RecommendationPolicy | None = None,
        recent_items: Sequence[Mapping[str, Any]] = (),
    ) -> list[RecommendationDecision]:
        policy = policy or RecommendationPolicy()
        recent_items = list(recent_items)
        author_counts: dict[str, int] = {}
        segment_counts: dict[str, int] = {}
        for item in recent_items:
            author = str(item.get('author_id', ''))
            segment = str(item.get('segment', ''))
            author_counts[author] = author_counts.get(author, 0) + 1
            segment_counts[segment] = segment_counts.get(segment, 0) + 1

        decisions: list[RecommendationDecision] = []
        for item in candidates:
            x = _vector(item.get('features'), self.dimension)
            member_scores = np.asarray([self._member_score(x, i) for i in range(self.members)])
            relevance = _bounded(float(_sigmoid(member_scores.mean())))
            uncertainty = _bounded(float(member_scores.std() / 0.5))
            author = str(item.get('author_id', ''))
            segment = str(item.get('segment', domain))
            author_pressure = author_counts.get(author, 0) / max(policy.max_repeated_author, 1)
            segment_pressure = segment_counts.get(segment, 0) / max(policy.max_repeated_segment, 1)
            diversity = _bounded(1.0 - max(author_pressure, segment_pressure))
            novelty = _bounded(float(item.get('novelty', 0.5)))
            risk = _bounded(float(item.get('risk', 0.0)))
            fatigue = _bounded(float(item.get('fatigue', max(author_pressure, segment_pressure))))
            score = (
                relevance + policy.exploration_rate * uncertainty
                + 0.12 * novelty + 0.18 * diversity - 0.55 * risk - 0.25 * fatigue
            )
            action = 'recommend'
            reasons: list[str] = []
            if risk > policy.max_risk:
                action, score = 'review', min(score, 0.0)
                reasons.append('risk constraint')
            elif fatigue > policy.max_fatigue:
                action, score = 'cooldown', min(score, 0.05)
                reasons.append('repetition cooldown')
            elif diversity < policy.min_diversity:
                action = 'explore'
                reasons.append('diversity exploration')
            if uncertainty > 0.65:
                reasons.append('uncertainty-bounded exploration')
            decisions.append(RecommendationDecision(
                item_id=str(item.get('id', item.get('item_id', ''))), domain=domain,
                score=_bounded(score, -1.0, 1.0), relevance=relevance,
                uncertainty=uncertainty, diversity=diversity, novelty=novelty,
                risk=risk, fatigue=fatigue, action=action,
                explanation=tuple(reasons),
            ))
        return sorted(decisions, key=lambda d: (d.action == 'review', -d.score))


@dataclass(frozen=True)
class SegmentPrediction:
    segments: tuple[str, ...]
    probabilities: dict[str, float]
    overlaps: tuple[tuple[str, str], ...]
    confidence: float


class OverlapSegmentClassifier:
    """Multi-label segment classifier with explicit overlap reporting.

    Given an item vector ``z`` and segment prototypes ``p_k``:

       P(k|z) = sigmoid((z·p_k)/(||z||||p_k||τ) + b_k)

    Every segment above its threshold survives; the classifier does not force
    a post/product/community/gym/routine into one category.
    """

    def __init__(self, segments: Sequence[str] = DEFAULT_SEGMENTS, dimension: int = 16, seed: int = 11):
        self.segments = tuple(segments)
        rng = np.random.default_rng(seed)
        self.prototypes = rng.normal(0.0, 1.0, (len(self.segments), dimension))
        self.bias = np.zeros(len(self.segments), dtype=np.float64)
        self.dimension = dimension

    def predict(self, features: Sequence[float], *, threshold: float = 0.55) -> SegmentPrediction:
        vector = _vector(features, self.dimension)
        denom = max(float(np.linalg.norm(vector)), 1e-8)
        proto_norms = np.maximum(np.linalg.norm(self.prototypes, axis=1), 1e-8)
        logits = (self.prototypes @ vector) / (denom * proto_norms * 0.7) + self.bias
        probabilities = np.asarray(_sigmoid(logits), dtype=np.float64)
        selected = [self.segments[i] for i, p in enumerate(probabilities) if p >= threshold]
        if not selected:
            selected = [self.segments[int(probabilities.argmax())]]
        overlaps = tuple((selected[i], selected[j]) for i in range(len(selected)) for j in range(i + 1, len(selected)))
        return SegmentPrediction(
            segments=tuple(selected),
            probabilities={s: round(float(probabilities[i]), 4) for i, s in enumerate(self.segments)},
            overlaps=overlaps,
            confidence=round(float(np.mean([probabilities[self.segments.index(s)] for s in selected])), 4),
        )


@dataclass(frozen=True)
class TrajectoryAssessment:
    expected_benefit: float
    expected_harm: float
    overfit: float
    room_for_change: float
    tactic: str
    remedy: str


class CounterfactualTrajectoryModel:
    """Simulate a recommendation trajectory without targeting protected traits.

    State is ``[benefit, fatigue, diversity, trust, autonomy]``.  For an
    action vector ``a`` and transition matrix ``T``:

       s_(t+1) = clip(T s_t + B a_t, 0, 1)

    The model compares the proposed sequence with a neutral baseline and
    rejects trajectories whose benefit is mostly short-term engagement or whose
    fatigue/risk rises beyond the policy budget.
    """

    def __init__(self, state_dim: int = 5, seed: int = 23):
        rng = np.random.default_rng(seed)
        self.transition = np.eye(state_dim) * 0.82 + rng.normal(0, 0.025, (state_dim, state_dim))
        self.action = rng.normal(0, 0.08, (state_dim, state_dim))

    def assess(
        self,
        initial_state: Sequence[float],
        trajectory: Sequence[Sequence[float]],
        *,
        baseline: Sequence[Sequence[float]] | None = None,
        policy: RecommendationPolicy | None = None,
    ) -> TrajectoryAssessment:
        policy = policy or RecommendationPolicy()

        def rollout(actions: Sequence[Sequence[float]]) -> np.ndarray:
            state = _vector(initial_state, 5)
            states = []
            for raw in actions:
                state = np.clip(self.transition @ state + self.action @ _vector(raw, 5), 0.0, 1.0)
                states.append(state.copy())
            return np.asarray(states or [state])

        proposed = rollout(trajectory)
        neutral = rollout(baseline or [np.zeros(5) for _ in trajectory])
        delta = proposed.mean(axis=0) - neutral.mean(axis=0)
        benefit = _bounded(0.55 * delta[0] + 0.25 * delta[2] + 0.20 * delta[4], -1.0, 1.0)
        harm = _bounded(0.55 * proposed[:, 1].mean() + 0.45 * (1.0 - proposed[:, 4].mean()))
        variation = float(np.std(proposed, axis=0).mean())
        overfit = _bounded(abs(float(delta[0])) * 0.5 + variation * 0.8)
        room = _bounded(1.0 - max(harm, overfit))
        if harm >= policy.stop_threshold:
            tactic, remedy = 'stop', 'remove tactic and restore a neutral diversified feed'
        elif overfit >= policy.overfit_threshold:
            tactic, remedy = 'change', 'reduce repetition, widen segments, and run a fresh holdout test'
        elif benefit < 0:
            tactic, remedy = 'review', 'prefer user-selected goals and ask for explicit feedback'
        else:
            tactic, remedy = 'continue', 'keep exploration and monitor the next holdout window'
        return TrajectoryAssessment(
            expected_benefit=round(benefit, 4), expected_harm=round(harm, 4),
            overfit=round(overfit, 4), room_for_change=round(room, 4),
            tactic=tactic, remedy=remedy,
        )


@dataclass(frozen=True)
class GovernanceResult:
    decision: str
    accepted: bool
    reach: float
    overfit: float
    reasons: tuple[str, ...] = ()
    remedy: str = ''


class GovernanceController:
    """Regulation layer for recommendations, products, and platform tactics."""

    @staticmethod
    def max_min_exposure(
        demand: Mapping[str, float],
        *,
        budget: float = 1.0,
        floors: Mapping[str, float] | None = None,
    ) -> dict[str, float]:
        """Allocate exposure with a weighted max-min fairness policy.

        This is the recommender equivalent of fair queuing: the largest
        creator, seller, or segment does not consume all available exposure.
        Floors are eligibility/support requirements, not protected-attribute
        boosts, and are capped by the same global budget.
        """
        keys = [str(key) for key, value in demand.items() if float(value) > 0]
        if not keys or budget <= 0:
            return {str(key): 0.0 for key in demand}
        floors = floors or {}
        allocation = {key: min(max(float(floors.get(key, 0.0)), 0.0), float(demand[key])) for key in keys}
        remaining = max(float(budget) - sum(allocation.values()), 0.0)
        while remaining > 1e-9:
            open_keys = [key for key in keys if allocation[key] + 1e-9 < float(demand[key])]
            if not open_keys:
                break
            # Equal water-filling is max-min fair; deterministic ordering
            # avoids worker-to-worker ranking drift when values tie.
            key = min(open_keys, key=lambda item: (allocation[item], item))
            step = min(remaining, float(demand[key]) - allocation[key], 0.01)
            allocation[key] += step
            remaining -= step
        return {str(key): round(float(allocation.get(str(key), 0.0)), 6) for key in demand}

    def evaluate(
        self,
        *,
        observed_reach: float,
        segment_reach: Mapping[str, float] | None = None,
        risk: float = 0.0,
        overfit: float = 0.0,
        user_control: bool = True,
        policy: RecommendationPolicy | None = None,
    ) -> GovernanceResult:
        policy = policy or RecommendationPolicy()
        reach = _bounded(observed_reach)
        reasons: list[str] = []
        if not user_control:
            reasons.append('user control unavailable')
        if risk > policy.max_risk:
            reasons.append('risk budget exceeded')
        if overfit > policy.overfit_threshold:
            reasons.append('overfitting threshold exceeded')
        if reach > policy.non_acceptable_reach:
            return GovernanceResult('stop', False, reach, overfit, tuple(reasons + ['non-acceptable reach']), 'halt tactic, disclose the cause, and restore diversity')
        if any(value > policy.non_acceptable_reach for value in (segment_reach or {}).values()):
            return GovernanceResult('stop', False, reach, overfit, tuple(reasons + ['segment reach exceeded']), 'suppress the segment and run a counterfactual review')
        if reasons:
            return GovernanceResult('change', False, reach, overfit, tuple(reasons), 'reduce frequency, add alternatives, and request user feedback')
        if reach > policy.acceptable_reach:
            return GovernanceResult('explore', True, reach, overfit, ('acceptable reach exceeded',), 'mix in underrepresented alternatives')
        return GovernanceResult('allow', True, reach, overfit, (), 'continue monitoring')


def recommend(
    domain: str,
    candidates: Iterable[Mapping[str, Any]],
    *,
    recent_items: Sequence[Mapping[str, Any]] = (),
    policy: RecommendationPolicy | None = None,
) -> dict[str, Any]:
    """Convenience orchestration used by the HTTP router and offline jobs."""
    calibration_path = os.environ.get('AI_ETHICAL_CALIBRATION_PATH', '').strip()
    if policy is None and calibration_path:
        try:
            calibration = _read_calibration(calibration_path)
            allowed = set(RecommendationPolicy.__dataclass_fields__)
            policy = RecommendationPolicy(**{
                key: value for key, value in calibration.get('policy', {}).items()
                if key in allowed
            })
        except (OSError, ValueError, json.JSONDecodeError):
            policy = RecommendationPolicy()
    policy = policy or RecommendationPolicy()
    candidates = list(candidates)
    ranker = BandedAttentionRanker()
    if calibration_path:
        try:
            ranker.load_calibration(_read_calibration(calibration_path))
        except (OSError, ValueError, json.JSONDecodeError):
            # Never make ranking unavailable because an optional calibration
            # artifact is malformed; the deterministic safe baseline remains.
            calibration_path = ''
    classifier = OverlapSegmentClassifier()
    decisions = ranker.rank(candidates, domain=domain, policy=policy, recent_items=recent_items)
    classified = {
        d.item_id: classifier.predict(next((c.get('features', []) for c in candidates if str(c.get('id', c.get('item_id', ''))) == d.item_id), []))
        for d in decisions
    }
    trajectory = CounterfactualTrajectoryModel().assess(
        [0.5, 0.2, 0.5, 0.5, 0.8],
        [c.get('features', []) for c in candidates[:20]],
        policy=policy,
    )
    reach = len([d for d in decisions if d.action not in ('review', 'cooldown')]) / max(len(decisions), 1)
    governance = GovernanceController().evaluate(
        observed_reach=reach,
        overfit=trajectory.overfit,
        risk=max((d.risk for d in decisions), default=0.0),
        policy=policy,
    )
    demand = {
        str(item.get('segment', domain)): 1.0
        for item in candidates
    }
    exposure = GovernanceController.max_min_exposure(demand, budget=1.0)
    return {
        'domain': domain,
        'items': [d.__dict__ for d in decisions],
        'segments': {key: value.__dict__ for key, value in classified.items()},
        'governance': governance.__dict__,
        'max_min_exposure': exposure,
        'trajectory': trajectory.__dict__,
        'models': ['banded_attention', 'overlap_segments', 'counterfactual_trajectory', 'governance_controller'],
        'calibration': calibration_path or 'deterministic_safe_baseline',
    }


@lru_cache(maxsize=4)
def _read_calibration(path: str) -> dict[str, Any]:
    with open(path, encoding='utf-8') as handle:
        value = json.load(handle)
    if value.get('protected_attributes_used'):
        raise ValueError('calibration contains protected attributes')
    return value
