# Activity Card Metrics Fix + Marketplace End-to-End Audit Plan

## Part 1: Activity Card for Social & Internal Posts

### Problem
The activity share card (Flutter `PostShareCardRenderer`) renders metrics in a grid. Currently:
- Social posts and internal posts each have one metric missing
- The layout should be 2 rows × 3 columns (6 metrics max)
- For social cards, the author name/username is hardcoded to "buddy member" instead of being fetched from the post's author data

### Files Involved
- `buddy_up_flutter/lib/shared/widgets/post_share_card.dart` — `PostShareCardRenderer.renderShareCard()` — metrics grid rendering
- `buddy_up_flutter/lib/features/analytics/utils/activity_share_card.dart` — `ActivityShareCardRenderer.render()` — delegates to PostShareCardRenderer with activity payload
- `buddy_up_flutter/lib/features/feed/widgets/workout_metrics.dart` — `parseWorkoutMetricsResult()` — parses metrics from workout data
- `buddy_up_flutter/lib/data/models/post.dart` — `Post` model with `authorData`

### Root Cause Analysis
1. **Missing metric**: In `_parseActivitySummary()` (workout_metrics.dart), the metrics list is built conditionally. One metric (likely `calories` or `steps`) is dropped when the list exceeds 5 via `.take(5)`. The target is 6 metrics (2×3 grid).
2. **Social card author**: `ActivityShareCardRenderer.render()` accepts `authorName` and `username` parameters but callers may pass empty strings, falling back to "buddy member". Need to fetch from `Post.authorData` (displayName, username).
3. **Internal post card**: Similar missing metric issue in `_parseWorkoutMetrics()` or `_parseActivitySummary()`.

### Fix Plan
1. Change `.take(5)` to `.take(6)` in `_parseActivitySummary()` (line 207)
2. Ensure all 6 metric slots are populated (Distance, Time, Pace/Speed, Steps, Calories, + one more)
3. In `PostShareCardRenderer.render()` (line 132-145), fetch author from `post.authorData` instead of relying on passed params
4. Add `authorName`/`username` fallback to `post.authorData.displayName` / `post.authorData.username`
5. Update metrics grid layout from 5 to 6 slots (2 rows × 3 cols)

### Validation
- Unit test: `parseWorkoutMetricsResult()` returns up to 6 metrics
- Visual test: share card renders 2×3 grid
- Integration test: social post card shows real author name

---

## Part 2: Marketplace End-to-End Audit

### Scope
Every marketplace service, page, event, programme, and flow must be verified end-to-end. This includes:

### Services to Audit
1. **Products** — CRUD, listing, search, detail, reviews, variants
2. **Programmes** — CRUD, enrollment, sessions, progress tracking
3. **Meal Plans** — CRUD, subscriptions, delivery
4. **Events** — CRUD, RSVP, tickets, check-in, QR
5. **Shops** — Profile, members, inventory, analytics
6. **Gyms** — Profile, memberships, capacity, wallet, donations
7. **Cart & Checkout** — Add/remove, discounts, multi-item, payment providers
8. **Orders** — Creation, provisioning, fulfillment, refunds
9. **Payments** — All providers (Flutterwave, Paystack, Stripe, Daraja, IntaSend)
10. **Reviews** — Product, gym, event reviews
11. **Coupons/Discounts** — Validation, application, expiry
12. **Courier/Delivery** — Assignment, tracking, commission

### Audit Checklist Per Service
- [ ] API endpoints exist and respond correctly
- [ ] Frontend screens render data
- [ ] CRUD operations work (create, read, update, delete)
- [ ] Payment flow completes end-to-end
- [ ] Error handling (insufficient funds, not found, etc.)
- [ ] Currency/location handling
- [ ] Platform cut applied correctly
- [ ] Webhook settlement works

### Known Gaps (from prior audit)
1. `marketplace/views.py` — 3 manual cut calculations (just fixed to use `platform_cut()`)
2. `gyms/views.py` — join fee and subscription fee now have platform cuts (just added)
3. `marketplace/order_provisioning.py` — uses `platform_cut()` ✅
4. `marketplace/order_refunds.py` — uses `platform_cut()` ✅
5. Events with gym: gym wallet credited via `credit_gym_wallet` ✅
6. Events without gym: creator credited minus platform cut ✅

### Services Needing Verification
- **Events**: RSVP flow, ticket purchase, check-in, refund on cancellation
- **Programmes**: Enrollment, session booking, progress tracking, completion
- **Meal Plans**: Subscription, delivery scheduling, cancellation
- **Shops**: Member management, product inventory, order fulfillment
- **Courier**: Order assignment, delivery tracking, commission calculation
- **Cart**: Multi-item checkout, discount codes, provider selection

### Validation Plan
1. For each service, trace the full flow: UI → API → DB → Payment → Webhook → Credit
2. Verify platform cuts are applied at the correct rate
3. Verify currency is resolved from user location
4. Verify error responses are handled in UI
5. Run existing tests for each service module

## Open Questions
1. Which specific metrics are missing from social vs internal posts? Need to inspect the actual card rendering code.
2. Are there integration tests for marketplace end-to-end flows?
3. Should the audit cover both web and Flutter, or just one?