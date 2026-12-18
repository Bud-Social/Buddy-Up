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
- **Known gap:** nothing settles an order payment. The Flutterwave webhook only
  resolves wallet top-ups, and checkout deliberately provisions nothing while
  settlement is deferred. A buyer who pays by M-Pesa/card gets a pending order
  and no entitlement. Closing this needs a webhook → intent → provisioning
  service extracted from `CheckoutCartView`.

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

- Order payment settlement (above).
- `ConfirmPurchaseView` marks a wallet top-up `failed` on any provider error,
  including transient ones.
- Refund/cancel revocation for direct purchases (meal plan, programme, ticket)
  is not implemented: there is no refund endpoint that also removes the
  entitlement.
