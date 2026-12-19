"""Grant what a paid order bought, exactly once.

Artifact checkout provisions inline (the buyer's debit and the grant are one
transaction). Real-money orders deliberately provision nothing at checkout
because the charge is still in flight. This module is the other half: it runs
after the provider confirms, reconstructing the grant from the persisted
Order/OrderItem snapshot.

Idempotency is the ``Order.entitlements_provisioned_at`` marker, written under
a row lock in the same transaction as the grants. A replayed settlement finds
the marker and grants nothing again.

A failure rolls the whole grant back and leaves the marker unset: the order is
paid and retryable, never half-provisioned.
"""

from django.db import transaction
from django.db.models import F
from django.utils import timezone

from apps.wallet.models import ArtifactTransaction
from apps.wallet.utils import credit_creator_artifacts, platform_cut

from .models import (
    DiscountCode, DiscountUsage, EventTicket, InventoryReservation,
    MarketplaceEvent, MealPlan, MealPlanPurchase, Order, Product,
    TrainingProgramme, TrainingProgrammePurchase,
)
from .serializers import ARTIFACT_VALUES


class OrderProvisioningError(RuntimeError):
    """A paid order that cannot be granted yet (e.g. stock ran out)."""


@transaction.atomic
def provision_order(order):
    order = Order.objects.select_for_update().get(pk=order.pk)
    if order.entitlements_provisioned_at is not None:
        return order
    if order.payment_status != 'paid':
        raise OrderProvisioningError('Only a paid order can be provisioned.')

    items = list(
        order.items.select_related('meal_plan', 'programme', 'product', 'event', 'creator')
    )

    # Lock every resource the grant touches, in id order.
    product_ids = sorted({item.product_id for item in items if item.product_id})
    products = {
        product.pk: product
        for product in Product.objects.select_for_update().filter(pk__in=product_ids)
    }
    event_ids = sorted({item.event_id for item in items if item.event_id})
    events = {
        event.pk: event
        for event in MarketplaceEvent.objects.select_for_update().filter(pk__in=event_ids)
    }

    for item in items:
        paid_total = item.paid_artifacts or {}

        if item.item_type == 'meal_plan' and item.meal_plan_id:
            for _ in range(item.quantity):
                MealPlanPurchase.objects.get_or_create(
                    meal_plan_id=item.meal_plan_id, buyer=order.buyer,
                )
            MealPlan.objects.filter(pk=item.meal_plan_id).update(
                purchase_count=F('purchase_count') + item.quantity,
            )

        elif item.item_type == 'programme' and item.programme_id:
            for _ in range(item.quantity):
                TrainingProgrammePurchase.objects.get_or_create(
                    programme_id=item.programme_id, buyer=order.buyer,
                )
            TrainingProgramme.objects.filter(pk=item.programme_id).update(
                purchase_count=F('purchase_count') + item.quantity,
            )

        elif item.item_type == 'event_ticket' and item.event_id:
            event = events.get(item.event_id)
            if event is not None:
                if event.capacity > 0 and (event.attendee_count + item.quantity) > event.capacity:
                    raise OrderProvisioningError(
                        f'"{event.title}" sold out before this payment settled.'
                    )
                # The tier chosen in the cart is not persisted on OrderItem;
                # the ticket is minted at the default tier.
                for _ in range(item.quantity):
                    EventTicket.objects.create(
                        event=event,
                        holder=order.buyer,
                        tier='Standard',
                        price_paid_artifacts={
                            key: value // item.quantity
                            for key, value in paid_total.items()
                            if value >= item.quantity
                        },
                    )
                event.attendee_count += item.quantity
                event.save(update_fields=['attendee_count'])

        elif item.item_type == 'product' and item.product_id:
            product = products.get(item.product_id)
            if product is not None:
                if product.stock_tracking_enabled:
                    if product.stock_quantity < item.quantity:
                        raise OrderProvisioningError(
                            f'"{product.name}" is out of stock for a paid order.'
                        )
                    product.stock_quantity -= item.quantity
                    InventoryReservation.objects.create(
                        product=product, order=order, quantity=item.quantity,
                        status='consumed',
                    )
                product.click_count += item.quantity
                product.save(update_fields=[
                    'click_count', 'stock_quantity', 'updated_at',
                ] if product.stock_tracking_enabled else ['click_count', 'updated_at'])

        # Creator share, on the post-discount amount the buyer actually paid.
        if item.creator_id and paid_total:
            for artifact_type, total in paid_total.items():
                if total <= 0:
                    continue
                cut = platform_cut('marketplace', artifact_type, total)
                creator_qty = total - cut
                if creator_qty > 0:
                    credit_creator_artifacts(
                        item.creator, artifact_type, creator_qty,
                        idempotency_key=f'order_provision:{order.id}:{item.id}:{artifact_type}',
                        reference_id=f'order:{order.id}',
                    )
                    ArtifactTransaction.objects.create(
                        user=item.creator,
                        transaction_type='marketplace',
                        artifact_type=artifact_type,
                        quantity=creator_qty,
                        direction='credit',
                        counterparty=order.buyer,
                        status='completed',
                        clearance_at=timezone.now(),
                        reference_id=f'order:{order.id}',
                        description=f'Sale: {item.item_type} to @{order.buyer.username}',
                    )
                if cut > 0:
                    ArtifactTransaction.objects.create(
                        user=item.creator,
                        transaction_type='platform_cut',
                        artifact_type=artifact_type,
                        quantity=cut,
                        direction='debit',
                        status='completed',
                        reference_id=f'order:{order.id}',
                        description=f'Platform fee on {item.item_type} sale',
                    )

    if order.discount_code_id:
        discount = order.discount_code
        savings_usd = round(sum(
            ARTIFACT_VALUES.get(key, 0) * value
            for key, value in (order.discount_artifacts or {}).items()
        ), 2)
        DiscountUsage.objects.create(
            discount=discount,
            user=order.buyer,
            cart=None,
            order_artifacts=order.items_total_artifacts,
            discount_artifacts_applied=order.discount_artifacts,
            savings_artifacts=order.discount_artifacts,
            savings_usd=savings_usd,
            was_successful=True,
        )
        DiscountCode.objects.filter(pk=discount.pk).update(times_used=F('times_used') + 1)

    order.entitlements_provisioned_at = timezone.now()
    order.save(update_fields=['entitlements_provisioned_at', 'updated_at'])
    return order
