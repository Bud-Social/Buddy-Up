"""Prepare auditable training data for BuddyUp recommenders.

The default output is a deterministic bootstrap set, not fabricated evidence
of user preference. It exists to exercise the full training pipeline while a
production export of consented interactions is assembled. Protected traits,
health diagnoses, precise location, and inferred sensitive attributes are
intentionally excluded from the schema.

Example::

    python training/prepare_recommendation_data.py \
      --output data/recommendations/bootstrap --rows 50000

For production training, pass a reviewed JSONL export with the same fields via
``--input-jsonl``; rows are validated and split by user to prevent leakage.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import random
from collections import Counter
from pathlib import Path
from typing import Any


DOMAINS = ('posts', 'marketplace', 'community', 'gym', 'routines', 'audio')
SEGMENTS = {
    'posts': ('fitness', 'nutrition', 'wellness', 'community'),
    'marketplace': ('equipment', 'apparel', 'nutrition', 'service'),
    'community': ('local', 'beginner', 'advanced', 'wellness'),
    'gym': ('local', 'virtual', 'strength', 'community'),
    'routines': ('beginner', 'advanced', 'strength', 'wellness'),
    'audio': ('workout', 'motivation', 'calm', 'instructional'),
}


def _stable_vector(key: str, size: int = 16) -> list[float]:
    seed = int(hashlib.sha256(key.encode()).hexdigest()[:16], 16)
    rng = random.Random(seed)
    return [round(rng.uniform(-1.0, 1.0), 6) for _ in range(size)]


def _bootstrap_row(index: int, rng: random.Random) -> dict[str, Any]:
    domain = DOMAINS[index % len(DOMAINS)]
    segment = rng.choice(SEGMENTS[domain])
    # Synthetic labels are deliberately weak and noisy. They are useful for
    # plumbing/shape tests only and must not be treated as production truth.
    relevance = rng.random()
    label = int(relevance > 0.58)
    return {
        'user_id': f'synthetic-user-{rng.randrange(max(100, index // 5 + 1))}',
        'item_id': f'{domain}-{index}',
        'domain': domain,
        'features': _stable_vector(f'{domain}:{index}'),
        'segments': [segment],
        'label': label,
        'propensity': round(0.2 + 0.8 * rng.random(), 6),
        'risk': round(rng.random() * 0.15, 6),
        'fatigue': round(rng.random() * 0.25, 6),
        'label_source': 'synthetic_bootstrap',
        'protected_attributes_used': [],
    }


def _validate(row: dict[str, Any], line: int) -> dict[str, Any]:
    required = ('user_id', 'item_id', 'domain', 'features', 'label')
    missing = [key for key in required if key not in row]
    if missing:
        raise ValueError(f'line {line}: missing fields {missing}')
    if row['domain'] not in DOMAINS:
        raise ValueError(f"line {line}: unsupported domain {row['domain']!r}")
    if len(row['features']) != 16:
        raise ValueError(f'line {line}: features must contain exactly 16 values')
    if any(not isinstance(value, (int, float)) for value in row['features']):
        raise ValueError(f'line {line}: features must be numeric')
    if row.get('protected_attributes_used'):
        raise ValueError(f'line {line}: protected attributes are not accepted')
    row['label'] = int(bool(row['label']))
    row['label_source'] = row.get('label_source', 'consented_interaction')
    row['protected_attributes_used'] = []
    return row


def _read_rows(path: Path) -> list[dict[str, Any]]:
    rows = []
    with path.open(encoding='utf-8') as handle:
        for line, raw in enumerate(handle, 1):
            if raw.strip():
                rows.append(_validate(json.loads(raw), line))
    return rows


def _split_by_user(rows: list[dict[str, Any]], seed: int) -> dict[str, list[dict[str, Any]]]:
    users = sorted({str(row['user_id']) for row in rows})
    rng = random.Random(seed)
    rng.shuffle(users)
    n = len(users)
    train_users = set(users[: max(1, int(n * .8))])
    val_users = set(users[max(1, int(n * .8)): max(2, int(n * .9))])
    splits = {'train': [], 'validation': [], 'test': []}
    for row in rows:
        target = 'train' if row['user_id'] in train_users else 'validation' if row['user_id'] in val_users else 'test'
        splits[target].append(row)
    return splits


def prepare(output: Path, rows: int, seed: int, input_jsonl: Path | None = None) -> dict[str, Any]:
    data = _read_rows(input_jsonl) if input_jsonl else [
        _bootstrap_row(i, random.Random(seed + i)) for i in range(rows)
    ]
    if not data:
        raise ValueError('no recommendation rows supplied')
    splits = _split_by_user(data, seed)
    output.mkdir(parents=True, exist_ok=True)
    for name, values in splits.items():
        with (output / f'{name}.jsonl').open('w', encoding='utf-8') as handle:
            for row in values:
                handle.write(json.dumps(row, separators=(',', ':')) + '\n')
    counts = Counter(row['domain'] for row in data)
    manifest = {
        'schema_version': 'recommendation-interaction-v1',
        'rows': len(data),
        'splits': {key: len(value) for key, value in splits.items()},
        'domains': dict(counts),
        'label_sources': dict(Counter(row['label_source'] for row in data)),
        'feature_dim': 16,
        'protected_attributes_used': [],
        'split_strategy': 'user-disjoint',
        'status': 'bootstrap_only' if input_jsonl is None else 'review_required',
        'promotion_note': 'Do not promote from synthetic labels; require consented holdout metrics and governance audit.',
    }
    (output / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')
    return manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--rows', type=int, default=50_000)
    parser.add_argument('--seed', type=int, default=7)
    parser.add_argument('--input-jsonl', type=Path)
    args = parser.parse_args()
    if args.rows < 1:
        parser.error('--rows must be positive')
    print(json.dumps(prepare(args.output, args.rows, args.seed, args.input_jsonl), indent=2))


if __name__ == '__main__':
    main()
