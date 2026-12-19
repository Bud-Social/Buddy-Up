# Refund and entitlement revocation

Status: **design**. No refund endpoint exists today; `Order.payment_status`
already has a `refunded` value and ticket statuses already include `refunded`,
so the vocabulary exists but nothing writes it.

## Two different refunds

| Rail | Money movement | What this service must do |
|---|---|---|
| Real money (M-Pesa / card) | The provider refunds the charge (Flutterwave refund API or manual settlement). | Revoke entitlements and record the refund; never credit the buyer's wallet. |
| Artifacts | Nothing external moved; the buyer's wallet was debited at checkout. | Revoke entitlements **and** move artifacts back, with an explicit decision about who funds it. |

## Entitlement revocation

Driven from the persisted order, mirroring `order_provisioning`:

- `MealPlanPurchase` / `TrainingProgrammePurchase`: delete the row (unique per
  buyer+item) so the buyer may purchase again; the `Refund` row keeps history.
  Decrement the plan/programme `purchase_count`.
- `EventTicket`: set `status='refunded'` (never delete; the door list and the
  ticket wallet must still show what happened) and decrement
  `MarketplaceEvent.attendee_count`.
- `Product`: restore `stock_quantity` and mark the `InventoryReservation`
  released only when the order has not been delivered/completed. A delivered
  product is not restocked automatically.
- Creator credits are **not** silently reversed by deleting ledger entries.

## Who funds an artifact refund

The creator was credited at purchase and the platform kept its cut. Three
sources, recorded separately so nothing is implicit:

1. `creator_clawback`: debit the creator's `creator_balance`, capped at what
   the balance actually holds (never below zero).
2. `platform_absorbed`: the remainder, debited from the platform ledger
   account.
3. The buyer is credited the full refunded amount.

Ledger shape for a full artifact refund:

```
buyer    credit  R
creator  debit   min(R_creator_share, creator_balance)   (seller account)
platform debit   R - clawback                            (platform account)
```

For a real-money refund the buyer leg is omitted (the provider pays them), and
the creator/platform decision is a separate `clawback` policy field.

## Authority and state machine

- Buyer requests through the existing `OrderCase` (`case_type='refund'`).
- Only staff resolve it. `POST /marketplace/orders/<id>/refund/` is staff-only
  and requires a reason plus the refund rail (`provider` or `artifacts`).
- Preconditions: `payment_status == 'paid'`, no existing completed refund.
- Effects are one transaction: `OrderRefund` row (OneToOne order), entitlement
  revocation, artifact movement, `order.payment_status='refunded'`, order
  `cancelled`, and a timeline entry.
- Idempotency: the OneToOne refund row and `payment_status` check; a replay is
  409, not a second credit.
- Courier payout: a delivered order already paid the courier. A refund after
  delivery does not reverse it automatically; the `OrderRefund` records
  `courier_payout_reversed = false` and staff decide.

## Deliberately out of scope for the first implementation

- Calling the provider's refund API (record the provider reference instead).
- Automatic reversal of creator earnings beyond the capped clawback.
- Partial refunds (the schema should allow a `amount_artifacts` field even if
  the first endpoint always refunds in full).
