"""Refund a paid order: revoke what it granted and record who paid for it.

Two rails, and they are not interchangeable:

* ``provider`` -- M-Pesa/card. The provider returns the money to the buyer;
  this service records it and revokes the entitlements. It never credits the
  buyer's wallet on this rail.
* ``artifacts`` -- the buyer paid from their wallet. The buyer is credited the
  full amount, creators are clawed back only what they still hold, and the
  platform absorbs the remainder. Every leg is stored on ``OrderRefund``.

Exactly once: ``OrderRefund.order`` is a OneToOne and the order row is locked.
A replay is a 409, never a second credit.
"""

from django.db import transaction
from django.db.models import F
from django.db.models.functions import Greatest

from apps.profiles.models import Profile
from apps.wallet.utils import (
    credit_artifacts, deduct_creator_artifacts, platform_cut,
)

from .models import (
    EventTicket, InventoryReservation, MarketplaceEvent, MealPlan,
    MealPlanPurchase, Order, OrderRefund, Product, TrainingProgramme,
    TrainingProgrammePurchase,
)


class OrderRefundError(RuntimeError):
    def __init__(self, message, *, http_status=400):
        super().__init__(message)
        self.http_status = http_status


# Statuses in which the physical goods already reached the buyer: refunding
# them must not put the stock back on the shelf.
NON_RESTOCKABLE_STATUSES = {'delivered', 'completed'}


def _revoke_entitlements(order):
    """Remove what the order granted, without deleting the evidence.

    Tickets are marked ``refunded`` (the wallet and door list must keep
    showing them); purchases are deleted so the buyer can buy again; stock is
    restored only if the order never left the shop.
    """
    for item in order.items.all():
        if item.item_type == 'meal_plan' and item.meal_plan_id:
            MealPlanPurchase.objects.filter(
                meal_plan_id=item.meal_plan_id, buyer=order.buyer,
            ).delete()
            MealPlan.objects.filter(pk=item.meal_plan_id).update(
                purchase_count=Greatest(F('purchase_count') - item.quantity, 0),
            )
        elif item.item_type == 'programme' and item.programme_id:
            TrainingProgrammePurchase.objects.filter(
                programme_id=item.programme_id, buyer=order.buyer,
            ).delete()
            TrainingProgramme.objects.filter(pk=item.programme_id).update(
                purchase_count=Greatest(F('purchase_count') - item.quantity, 0),
            )
        elif item.item_type == 'event_ticket' and item.event_id:
            # EventTicket has no order FK, and a buyer can hold only one live
            # ticket per event, so the buyer's active tickets for that event
            # are this order's tickets.
            tickets = list(EventTicket.objects.filter(
                event_id=item.event_id, holder=order.buyer, status='active',
            ).order_by('-created_at')[:item.quantity])
            for ticket in tickets:
                ticket.status = 'refunded'
                ticket.save(update_fields=['status'])
            if tickets:
                MarketplaceEvent.objects.filter(pk=item.event_id).update(
                    attendee_count=Greatest(F('attendee_count') - len(tickets), 0),
                )
        elif (item.item_type == 'product' and item.product_id
              and order.status not in NON_RESTOCKABLE_STATUSES):
            product = Product.objects.select_for_update().get(pk=item.product_id)
            product.stock_quantity += item.quantity
            product.save(update_fields=['stock_quantity', 'updated_at'])
            InventoryReservation.objects.filter(
                order=order, product_id=item.product_id, status='consumed',
            ).update(status='released')


def _creator_shares(order):
    """What each creator was credited, by the same arithmetic as provisioning."""
    shares = {}
    for item in order.items.select_related('creator'):
        if not item.creator_id:
            continue
        for artifact_type, total in (item.paid_artifacts or {}).items():
            if total <= 0:
                continue
            cut = platform_cut('marketplace', artifact_type, total)
            creator_qty = total - cut
            if creator_qty > 0:
                bucket = shares.setdefault(item.creator, {})
                bucket[artifact_type] = bucket.get(artifact_type, 0) + creator_qty
    return shares


@transaction.atomic
def refund_order(order, *, actor, rail, reason, provider_reference=''):
    order = Order.objects.select_for_update().get(pk=order.pk)
    # Duplicate first: a replay of a completed refund must read as a conflict,
    # not as "this order is not paid" (it is refunded by then).
    if OrderRefund.objects.filter(order=order).exists():
        raise OrderRefundError('This order has already been refunded.', http_status=409)
    if order.payment_status != 'paid':
        raise OrderRefundError(
            f'Only a paid order can be refunded (this one is {order.payment_status}).')

    reason = (reason or '').strip()[:2000]
    if not reason:
        raise OrderRefundError('A reason is required.')
    if rail not in dict(OrderRefund.RAIL_CHOICES):
        raise OrderRefundError('rail must be provider or artifacts.')
    provider_reference = (provider_reference or '').strip()[:120]
    if rail == 'provider' and not provider_reference:
        raise OrderRefundError('Record the provider reference for a provider refund.')

    amount = {key: value for key, value in (order.total_artifacts or {}).items() if value > 0}
    clawback = {}
    absorbed = {}

    if rail == 'artifacts':
        # The platform funds the buyer's refund first, then recovers what the
        # creators still hold. Deductions are capped at the balance, so a
        # creator can never be driven negative.
        for artifact_type, quantity in amount.items():
            credit_artifacts(
                order.buyer, artifact_type, quantity,
                idempotency_key=f'order_refund:{order.id}:buyer:{artifact_type}',
                reference_id=f'order_refund:{order.id}',
            )
        for creator, shares in _creator_shares(order).items():
            locked = Profile.objects.select_for_update().get(pk=creator.pk)
            balance = dict(locked.creator_balance or {})
            recovered = {}
            for artifact_type, owed in shares.items():
                available = max(int(balance.get(artifact_type, 0) or 0), 0)
                take = min(owed, available)
                if take > 0 and deduct_creator_artifacts(
                    locked, artifact_type, take,
                    idempotency_key=f'order_refund:{order.id}:clawback:{creator.pk}:{artifact_type}',
                    reference_id=f'order_refund:{order.id}',
                ):
                    recovered[artifact_type] = take
                absorbed[artifact_type] = absorbed.get(artifact_type, 0) + (owed - take)
            if recovered:
                clawback[locked.username] = recovered

    _revoke_entitlements(order)

    refund = OrderRefund.objects.create(
        order=order,
        actor=actor,
        rail=rail,
        reason=reason,
        amount_artifacts=amount if rail == 'artifacts' else {},
        creator_clawback=clawback,
        platform_absorbed=absorbed,
        provider_reference=provider_reference,
        courier_payout_reversed=False,
    )

    order.set_status('cancelled', note=f'Refunded ({rail}): {reason}')
    order.payment_status = 'refunded'
    order.save(update_fields=['payment_status'])
    return refund
