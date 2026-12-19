"""Move stock between two shops the same operator manages.

Every transfer is symmetric: the source gets a negative ``InventoryAdjustment``
and the destination a positive one, referencing the same transfer id. Stock is
locked in a stable order so two opposite transfers cannot deadlock, and the
whole movement is one transaction - a transfer either happens on both sides or
on neither.
"""

from django.db import transaction

from .models import (
    InventoryAdjustment, Product, ShopMembership, StockTransfer, StockTransferItem,
)


class StockTransferError(ValueError):
    def __init__(self, message, *, code='transfer_invalid', http_status=400):
        super().__init__(message)
        self.code = code
        self.http_status = http_status


def _resolve_destination(source, to_shop, requested_id):
    """The product that receives the stock, matched or created.

    Precedence: an explicit id the caller owns in the destination shop, then
    barcode, then exact name, then a clone of the source so a transfer between
    branches of a new shop is not blocked by having to create the listing
    first.
    """
    if requested_id:
        try:
            return Product.objects.get(id=requested_id, shop=to_shop)
        except (Product.DoesNotExist, ValueError, TypeError):
            raise StockTransferError(
                'The destination product is not in the receiving shop.',
            )

    if source.barcode:
        matches = list(Product.objects.filter(
            shop=to_shop, barcode__iexact=source.barcode)[:2])
        if len(matches) == 1:
            return matches[0]
        if len(matches) > 1:
            raise StockTransferError(
                'More than one product in the receiving shop has that barcode; '
                'choose a destination product explicitly.'
            )

    matches = list(Product.objects.filter(shop=to_shop, name__iexact=source.name)[:2])
    if len(matches) == 1:
        return matches[0]
    if len(matches) > 1:
        raise StockTransferError(
            'More than one product in the receiving shop has that name; choose '
            'a destination product explicitly.'
        )

    return None  # created after the lock


def _clone_product(source, to_shop):
    return Product.objects.create(
        shop=to_shop,
        name=source.name,
        brand=source.brand,
        description=source.description,
        highlights=source.highlights,
        category=source.category,
        image_url=source.image_url,
        gallery_urls=source.gallery_urls,
        content_rating=source.content_rating,
        variants=source.variants,
        barcode=source.barcode,
        affiliate_url=source.affiliate_url,
        price_display=source.price_display,
        delivery_modes=source.delivery_modes,
        fulfillment_details=source.fulfillment_details,
        recommended_by=source.recommended_by,
        stock_quantity=0,
        stock_tracking_enabled=True,
    )


@transaction.atomic
def create_transfer(*, from_shop, to_shop, actor, items, notes=''):
    if from_shop.pk == to_shop.pk:
        raise StockTransferError('A shop cannot transfer stock to itself.')

    managed = set(ShopMembership.objects.filter(
        profile=actor, shop__in=[from_shop, to_shop], role__in=('owner', 'manager'),
    ).values_list('shop_id', flat=True))
    if not {from_shop.pk, to_shop.pk} <= managed:
        raise StockTransferError(
            'You must manage both shops to move stock between them.',
            code='not_operator', http_status=403,
        )

    parsed = []
    for item in items or []:
        product_id = str(item.get('product_id') or '').strip()
        try:
            quantity = int(item.get('quantity') or 0)
        except (TypeError, ValueError):
            quantity = 0
        if not product_id or quantity <= 0:
            raise StockTransferError('Each item needs a product and a positive quantity.')
        parsed.append((product_id, quantity, item.get('destination_product_id')))
    if not parsed:
        raise StockTransferError('Add at least one item to transfer.')

    # Lock every existing counterpart in one stable order.
    source_ids = {product_id for product_id, _, _ in parsed}
    source_products = {
        str(product.pk): product
        for product in Product.objects.select_for_update().filter(
            id__in=source_ids, shop=from_shop)
    }
    if len(source_products) != len(source_ids):
        raise StockTransferError('One of the products is not in the sending shop.')

    destinations = {}
    for product_id, _, requested_id in parsed:
        source = source_products[product_id]
        destinations[product_id] = _resolve_destination(source, to_shop, requested_id)
    for key in sorted(destinations):
        destination = destinations[key]
        if destination is not None:
            destinations[key] = Product.objects.select_for_update().get(pk=destination.pk)

    transfer = StockTransfer.objects.create(
        from_shop=from_shop, to_shop=to_shop, requested_by=actor,
        status='completed', notes=(notes or '')[:200],
    )

    for product_id, quantity, _ in parsed:
        source = source_products[product_id]
        if source.stock_quantity < quantity:
            raise StockTransferError(
                f'"{source.name}" has only {source.stock_quantity} in stock.'
            )
        destination = destinations[product_id]
        if destination is None:
            destination = _clone_product(source, to_shop)
            destinations[product_id] = destination

        source_previous = source.stock_quantity
        destination_previous = destination.stock_quantity
        source.stock_quantity = source_previous - quantity
        destination.stock_quantity = destination_previous + quantity
        source.stock_tracking_enabled = True
        destination.stock_tracking_enabled = True
        source.save(update_fields=['stock_quantity', 'stock_tracking_enabled', 'updated_at'])
        destination.save(update_fields=['stock_quantity', 'stock_tracking_enabled', 'updated_at'])

        InventoryAdjustment.objects.create(
            product=source, shop=from_shop, actor=actor,
            previous_quantity=source_previous, quantity=source.stock_quantity,
            delta=-quantity, reason=f'Transfer {transfer.id} to {to_shop.handle}'[:200],
        )
        InventoryAdjustment.objects.create(
            product=destination, shop=to_shop, actor=actor,
            previous_quantity=destination_previous, quantity=destination.stock_quantity,
            delta=quantity, reason=f'Transfer {transfer.id} from {from_shop.handle}'[:200],
        )
        StockTransferItem.objects.create(
            transfer=transfer,
            source_product=source,
            destination_product=destination,
            quantity=quantity,
            source_previous=source_previous,
            source_resulting=source.stock_quantity,
            destination_previous=destination_previous,
            destination_resulting=destination.stock_quantity,
        )

    return transfer
