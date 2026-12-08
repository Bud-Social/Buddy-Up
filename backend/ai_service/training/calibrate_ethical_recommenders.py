"""Fit and audit the ethical ranker from the recommendation data contract.

This is intentionally conservative: it fits relevance expert weights only;
exposure, safety, consent, and user-control limits remain explicit policy.
The output is safe to canary only when the input manifest says
``reviewed_consent``. Bootstrap data produces a clearly non-promotable file.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

import numpy as np

from app.ethical_recommenders import (
    BandedAttentionRanker,
    GovernanceController,
    RecommendationPolicy,
)


def _read(path: Path) -> list[dict[str, Any]]:
    rows = []
    with path.open(encoding='utf-8') as handle:
        for line in handle:
            if line.strip():
                rows.append(json.loads(line))
    return rows


def _fit(train: list[dict[str, Any]], members: int, seed: int) -> tuple[np.ndarray, np.ndarray]:
    x = np.asarray([row['features'] for row in train], dtype=np.float64)
    y = np.asarray([float(row['label']) for row in train], dtype=np.float64)
    if x.ndim != 2 or x.shape[1] != 16 or len(x) < 20:
        raise ValueError('training data needs at least 20 rows with 16 features')
    # Ridge regression estimates a stable relevance direction without using
    # protected traits or turning engagement into an unrestricted objective.
    reg = 0.25 * np.eye(x.shape[1])
    base = np.linalg.solve(x.T @ x + reg, x.T @ (y * 2.0 - 1.0))
    rng = np.random.default_rng(seed)
    weights = []
    queries = []
    for _ in range(max(2, members)):
        noise = rng.normal(0.0, 0.04, x.shape[1])
        weights.append((base + noise).tolist())
        queries.append(rng.normal(0.0, 0.25, x.shape[1]).tolist())
    return np.asarray(weights), np.asarray(queries)


def _metrics(rows: list[dict[str, Any]], weights: np.ndarray, queries: np.ndarray) -> dict[str, Any]:
    # Keep promotion checks bounded on CPU while preserving deterministic
    # coverage; the full holdout remains available for a scheduled audit.
    rows = rows[:5000]
    ranker = BandedAttentionRanker(members=len(weights))
    ranker.set_members(weights, queries)
    candidates = [{**row, 'id': row['item_id'], 'segment': (row.get('segments') or ['unknown'])[0]}
                  for row in rows]
    decisions = ranker.rank(candidates, domain='calibration', policy=RecommendationPolicy())
    pred = np.asarray([decision.relevance for decision in decisions])
    truth = np.asarray([float(row['label']) for row in rows])
    auc_like = float(np.mean((pred >= 0.5) == (truth > 0.5)))
    segments: dict[str, int] = {}
    for decision in decisions:
        if decision.action not in ('review', 'cooldown'):
            segment = next((row.get('segments', ['unknown'])[0] for row in rows
                             if row['item_id'] == decision.item_id), 'unknown')
            segments[segment] = segments.get(segment, 0) + 1
    reach = sum(segments.values()) / max(len(decisions), 1)
    governance = GovernanceController().evaluate(
        observed_reach=reach,
        segment_reach={key: value / max(sum(segments.values()), 1) for key, value in segments.items()},
        risk=max((float(row.get('risk', 0.0)) for row in rows), default=0.0),
        policy=RecommendationPolicy(),
    )
    return {
        'relevance_accuracy': round(auc_like, 6),
        'observed_reach': round(reach, 6),
        'segments': segments,
        'governance': governance.__dict__,
    }


def calibrate(data_dir: Path, output: Path, seed: int = 7, members: int = 8) -> dict[str, Any]:
    train = _read(data_dir / 'train.jsonl')
    validation = _read(data_dir / 'validation.jsonl')
    test = _read(data_dir / 'test.jsonl')
    manifest_path = data_dir / 'manifest.json'
    if not manifest_path.exists():
        manifest_path = data_dir.parent / 'manifest.json'
    manifest = json.loads(manifest_path.read_text(encoding='utf-8'))
    weights, queries = _fit(train, members, seed)
    validation_metrics = _metrics(validation, weights, queries)
    test_metrics = _metrics(test, weights, queries)
    source_status = manifest.get('status', 'unknown')
    promotable = source_status == 'reviewed_consent' and test_metrics['governance']['decision'] == 'allow'
    result = {
        'calibration_version': 'ethical-ranker-v1',
        'weights': weights.tolist(),
        'queries': queries.tolist(),
        'policy': {key: getattr(RecommendationPolicy(), key) for key in RecommendationPolicy.__dataclass_fields__},
        'validation': validation_metrics,
        'test': test_metrics,
        'source_status': source_status,
        'protected_attributes_used': [],
        'promotable': promotable,
        'canary': {
            'enabled': promotable,
            'traffic_percent': 5 if promotable else 0,
            'rollback_on': ['non_acceptable_reach', 'risk_budget_exceeded', 'user_control_unavailable', 'holdout_regression'],
        },
        'remedy': ('canary at 5% with rollback monitoring' if promotable else
                   'do not promote; replace bootstrap/demo data with reviewed consented interactions'),
    }
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-dir', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--seed', type=int, default=7)
    args = parser.parse_args()
    print(json.dumps(calibrate(args.data_dir, args.output, args.seed), indent=2))


if __name__ == '__main__':
    main()
