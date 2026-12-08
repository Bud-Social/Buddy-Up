"""Training/promotion checks shared by recommender pipelines.

The checks are intentionally model-agnostic.  They prevent a better offline
metric from silently promoting a model that concentrates exposure, increases
risk, or removes user choice.  No protected attribute is accepted here.
"""
from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Iterable


AUDIO_DERIVED_PRINCIPLES = (
    'measure structural bottlenecks, not only clicks',
    'optimize ecosystem health over short-term engagement',
    'use bounded exploration with holdouts and rollback',
    'preserve explanation, mute, reset, opt-out, and appeal controls',
)


def audit_ranked_items(items: Iterable[dict[str, Any]], *, acceptable_reach: float = .35,
                       non_acceptable_reach: float = .60) -> dict[str, Any]:
    """Return promotion evidence for a ranked batch."""
    rows = list(items)
    if not rows:
        return {'status': 'no_data', 'remedy': 'collect a representative holdout batch'}
    active = [row for row in rows if row.get('action') not in ('review', 'cooldown', 'stop')]
    reach = len(active) / len(rows)
    segments: dict[str, int] = {}
    for row in active:
        segment = str(row.get('segment') or 'unknown')
        segments[segment] = segments.get(segment, 0) + 1
    largest = max(segments.values(), default=0) / max(len(active), 1)
    status = 'pass'
    remedy = 'continue monitoring with a holdout and user controls'
    if reach > non_acceptable_reach or largest > non_acceptable_reach:
        status = 'stop'
        remedy = 'block promotion, reduce exposure, inspect the bottleneck, and roll back'
    elif reach > acceptable_reach or largest > acceptable_reach:
        status = 'change'
        remedy = 'add underrepresented alternatives and run a counterfactual review'
    return {
        'status': status,
        'acceptable_reach': acceptable_reach,
        'non_acceptable_reach': non_acceptable_reach,
        'observed_reach': round(reach, 6),
        'largest_segment_share': round(largest, 6),
        'segment_counts': segments,
        'remedy': remedy,
        'principles': list(AUDIO_DERIVED_PRINCIPLES),
    }


def write_policy_manifest(output_dir: Path) -> Path:
    """Write a portable governance manifest beside every training output."""
    output_dir.mkdir(parents=True, exist_ok=True)
    path = output_dir / 'recommendation-governance.json'
    path.write_text(json.dumps({
        'policy_version': 'audio-informed-v1',
        'protected_attributes_used': [],
        'principles': list(AUDIO_DERIVED_PRINCIPLES),
        'promotion_requirements': [
            'report acceptable and non-acceptable reach',
            'report segment concentration and counterfactual room for change',
            'retain user explanation, mute, reset, opt-out, and appeal paths',
            'keep a rollback-ready holdout before promotion',
        ],
    }, indent=2) + '\n', encoding='utf-8')
    return path
