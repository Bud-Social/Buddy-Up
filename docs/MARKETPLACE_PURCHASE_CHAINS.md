# Marketplace purchase chains

Status of each chain: listing → detail → checkout → payment → entitlement →
refund/cancel → access revocation. Fixed items carry the test that pins them.

## Direct purchases (`POST .../purchase/`)

| Chain | Entitlement | State |
|---|---|---|
| Meal plan | `MealPlanPurchase` | Fixed: entitlement, debit and order commit in one transaction |
| Programme | `TrainingProgrammePurchase` | Fixed: same |
| Event ticket | `EventTicket` | Fixed: whole view is atomic and locks the event row |

### What was wrong

1. **Entitlement before payment.** The purchase row was created in its own
   transaction before the artifact debit. A buyer with insufficient artifacts
   kept the row and could never retry. Pinned by
   `test_purchase_chains.py::*::test_insufficient_artifacts_leaves_no_entitlement`.
2. **Unresolved `F()` expression.** `purchase_count = F(...) + 1` was serialized
   before being refreshed, so a successful purchase 500'd after the debit.
   Pinned by `test_the_buyer_can_retry_after_topping_up`.
3. **Oversell race.** Event capacity was checked, then the ticket was created,
   with no lock. The event row is now locked for the whole purchase. Pinned by
   `test_a_sold_out_event_is_refused`.
4. **Multi-artifact gym credit.** A flag set inside the loop meant the gym was
   credited for the first artifact type and the creator for the rest.

## Cart checkout (`POST /cart/checkout/`)

- Already atomic; products are locked; capacity is aggregated across rows.
- Fixed: event rows are now locked in id order before the capacity check, and
  the cart rows are pointed at the locked instances so the later
  `attendee_count` increment starts from the locked value.
- Idempotency: `idempotency_key` is cached for 300s. A failed checkout keeps
  the key, so a retry inside that window gets 409. Known limitation.

## Real-money order payments (`POST /orders/payment-intents/`)

- The intent is recorded and the order moves to `payment_status='pending'`.
- M-Pesa (Daraja) settlement exists in `apps/wallet/mpesa_settlement.py`: a
  matching CheckoutRequestID plus an amount check marks the intent succeeded
  and the order `payment_status='paid'`.
- **Known gap:** settlement stops at "paid". Nothing provisions the
  entitlements (meal-plan purchase, ticket, stock, creator credit) for a
  deferred-settlement order, for M-Pesa or for card. Closing this needs a
  `provision_order(order)` service extracted from `CheckoutCartView` and called
  from settlement, with an idempotency marker on the order.

## Courier payouts

- On a delivered transition, `courier_payouts.pay_courier_for_order` pays the
  courier's floored commission into their wallet.
- Exactly once: `CourierPayout.order` is a OneToOne and each credit carries a
  `courier_payout:<order>:<artifact>` idempotency key.
- The earnings endpoint keeps its estimate and adds `paid_artifacts`,
  `paid_usd` and `recent_payouts`.
- A payout is not reversed if the order is later refunded; refund revocation
  remains an open item.

## Session bookings (`POST /sessions/book/<username>/`)

- Fixed: the trainer row is locked before the overlap check (double-booking
  race).
- Fixed: a partial escrow-hold failure now rolls the booking back. The old
  cleanup deleted transaction rows by hand, leaving the debited balance and the
  escrow journal entry behind. Pinned by
  `test_a_partial_hold_failure_rolls_the_whole_booking_back`.

## Wallet withdrawal

- Fixed: the KYC allow-list now accepts every verified standing (coach,
  therapist, distributor, gym/shop owner, delivery partner were refused).
- Fixed: provider-failure paths release the escrow reservation through
  `_refund_failed_withdrawal` instead of posting a fresh credit, which left the
  escrow leg stranded.

## Open items

- Order provisioning after settlement (above).
- Refund/cancel revocation for direct purchases (meal plan, programme, ticket)
  is not implemented: there is no refund endpoint that also removes the
  entitlement. Courier payouts are not reversed either.
- Checkout's idempotency key lives for 300s even when the checkout failed, so a
  retry inside that window is a 409.
