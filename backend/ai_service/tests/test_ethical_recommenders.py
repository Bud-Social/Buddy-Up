import numpy as np

from app.ethical_recommenders import (
    BandedAttentionRanker,
    CounterfactualTrajectoryModel,
    GovernanceController,
    OverlapSegmentClassifier,
    RecommendationPolicy,
    recommend,
)


def test_ranker_keeps_risky_items_out_of_recommendations():
    result = BandedAttentionRanker(seed=1).rank(
        [
            {'id': 'safe', 'features': [1] * 16, 'risk': 0.0},
            {'id': 'risky', 'features': [1] * 16, 'risk': 0.9},
        ],
        domain='posts',
    )
    risky = next(item for item in result if item.item_id == 'risky')
    assert risky.action == 'review'


def test_segments_support_overlapping_labels():
    classifier = OverlapSegmentClassifier(seed=2)
    prediction = classifier.predict(np.ones(16), threshold=0.0)
    assert len(prediction.segments) > 1
    assert prediction.overlaps


def test_trajectory_reports_a_change_or_stop_remedy():
    assessment = CounterfactualTrajectoryModel(seed=3).assess(
        [0.5, 0.2, 0.5, 0.5, 0.8], [[1.0] * 16] * 8,
    )
    assert assessment.tactic in {'continue', 'review', 'change', 'stop'}
    assert assessment.remedy


def test_governance_hard_stops_non_acceptable_reach():
    result = GovernanceController().evaluate(observed_reach=0.8)
    assert result.decision == 'stop'
    assert not result.accepted


def test_orchestration_returns_all_four_models():
    result = recommend(
        'marketplace',
        [{'id': 'p1', 'features': [0.1] * 16}],
        policy=RecommendationPolicy(),
    )
    assert len(result['items']) == 1
    assert len(result['trajectory']) == 6
    assert len(result['models']) == 4
