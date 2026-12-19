# Marketplace surface audit

Scope: the tabs, actions and services reachable from the marketplace, orders
and tracking surfaces (Workstream E). This is a record of what was checked, what
was fixed, and what is still open.

## Checks run

1. **Navigation targets resolve.** Every `context.push/go/replace` literal in
   `buddy_up_flutter/lib/features/marketplace/**` was matched against the
   declared routes in `router.dart`: 29 distinct targets, all declared.
2. **Repository ↔ backend URL drift.** The 71 endpoints in
   `marketplace_repository.dart` were matched segment-by-segment against
   `backend/apps/marketplace/urls.py` and `apps/gyms/urls.py`.
3. **Silent-failure scan.** Empty `catch` blocks, TODOs and unimplemented
   throws in the marketplace screens.

## Fixed

| Finding | Fix |
|---|---|
| `submitShopVerification` called `/marketplace/shops/{handle}/verify/`, which no backend route serves (dead on arrival) | repointed to the real `/certification/` endpoint |
| Meal-plan editor swallowed a failed load, showing an empty form that would overwrite the plan on save | error snackbar instead |
| Programme editor had the same silent load failure | error snackbar instead |
| Ticket share swallowed every failure | snackbar; share method now takes the caller's context |
| Buyer order tracking showed only the courier's id | order payload includes a minimal courier summary (name, avatar, vehicle, rating) and the tracking card renders it |

## Pickup-station registration

- The station application wizard never sent `latitude`/`longitude`, although the
  model, serializer and public station list all support them. Both the
  application wizard and the station editor now open the existing OSM
  `LocationPickerScreen`, and the pin is part of the payload.
- A submitted or under-review application could be duplicated by submitting
  again; the endpoint now returns 409 with the live application. A
  `more_info_needed` application is edited and resubmitted in place.
- `GET /station-applications/` returns the caller's own applications (the
  screen had no way to read its current state).
- Submitting without a station name is refused: approval uses that name for
  the created `PickupStation`.
- Coordinates must be sent as a pair and in range, and opening hours must be
  `HH:MM`; previously all of this was stored unvalidated.
- A second primary station is refused with a clear message (the partial unique
  index remains the concurrent-write backstop).

## Deliberately not exposed

The courier summary omits phone, service zones and location. The buyer needs to
recognise who is at the door, not to profile the courier.

## Still open

- Per-tab widget tests for the marketplace screens (the audit above is static,
  not interactive).
- Seller order queue and courier queue UI review.
- Event detail / ticket booking chain review against the backend chain tests.
- Session booking UI review.
- Scanner use on the courier and door-check-in paths (the scanner itself ships
  in the product form and inventory search).
