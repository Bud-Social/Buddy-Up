"""Live gift ledger aggregation.

Gift settlement writes durable ``ArtifactTransaction`` rows with
``reference_id=f'live_<live_id>'`` (sender debits of type ``tip_sent``).
The Redis hash ``live_gifts:<live_id>`` mirrors the running totals for the
websocket push; for anything that must survive the live (ended live,
replay browse, leaderboard) the transaction ledger is the source of truth.
"""


def live_gift_totals(live_id):
    """Per-artifact gifted totals for a live, e.g. {'dumbbell': 3}."""
    from apps.wallet.models import ArtifactTransaction

    totals = {}
    rows = ArtifactTransaction.objects.filter(
        reference_id=f'live_{live_id}',
        transaction_type='tip_sent',
    )
    for row in rows:
        quantity = int(row.quantity or 0)
        totals[row.artifact_type] = totals.get(row.artifact_type, 0) + quantity
    return totals


def live_gift_summary(live_id):
    """Totals plus the top givers for a live."""
    from apps.wallet.models import ArtifactTransaction

    givers = {}
    rows = ArtifactTransaction.objects.filter(
        reference_id=f'live_{live_id}',
        transaction_type='tip_sent',
    )
    for row in rows:
        entry = givers.setdefault(
            row.user_id,
            {'user_id': str(row.user_id), 'username': row.user.username, 'total': 0, 'count': 0},
        )
        entry['total'] += int(row.quantity or 0)
        entry['count'] += 1
    top_givers = sorted(
        givers.values(),
        key=lambda g: (-g['total'], g['username']),
    )[:10]
    return {
        'totals': live_gift_totals(live_id),
        'top_givers': top_givers,
    }
