"""Pay a courier their commission when an order is delivered.

Exactly once, by construction:

* ``CourierPayout.order`` is a OneToOne, so a second delivery transition finds
  the existing row;
* every wallet credit carries ``courier_payout:<order>:<artifact>`` as its
  idempotency key, so even a payout row created by another code path cannot
  double-credit the courier.

The commission comes from the same floored per-artifact estimate the courier
dashboard already shows, so the number a courier sees before delivery is the
number they are paid after it.
"""

from django.db import transaction
from django.utils import timezone

from apps.wallet.utils import credit_artifacts

from .models import CourierPayout, Order
from .serializers import ARTIFACT_VALUES, estimate_commission_artifacts


@transaction.atomic
def pay_courier_for_order(order):
    """``CourierPayout`` or None. Safe to call on every delivered transition."""
    order = Order.objects.select_for_update().get(pk=order.pk)
    personnel = order.delivery_personnel
    if personnel is None:
        return None

    existing = CourierPayout.objects.filter(order=order).first()
    if existing is not None:
        return existing

    commission = estimate_commission_artifacts(
        order.total_artifacts or {}, personnel.commission_rate,
    )
    payable = {key: value for key, value in commission.items() if value > 0}
    if not payable:
        return None

    usd = sum(ARTIFACT_VALUES.get(key, 0) * value for key, value in payable.items())
    payout = CourierPayout.objects.create(
        order=order,
        courier=personnel,
        commission_rate=personnel.commission_rate,
        artifacts=payable,
        total_usd=round(usd, 2),
        paid_at=timezone.now(),
    )
    for artifact_type, quantity in payable.items():
        credit_artifacts(
            personnel.profile, artifact_type, quantity,
            idempotency_key=f'courier_payout:{order.id}:{artifact_type}',
            reference_id=f'courier_payout:{order.id}',
        )
    return payout
