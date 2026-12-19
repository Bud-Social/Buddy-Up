# Marketplace creator gating, applications and portals

Source of truth: `backend/apps/marketplace/creator_gates.py`.
Client mirror (convenience only, never security):
`buddy_up_flutter/lib/features/marketplace/utils/commerce_permissions.dart`.

## Who may create what

| Create | Allowed when | Refusal code |
|---|---|---|
| Meal plan | `Profile.role='practitioner'` **and** the matching verification; or a **verified** gym with an active verified practitioner on its roster | `practitioner_verification_required`, `gym_not_verified`, `gym_needs_practitioner` |
| Programme | verified trainer / coach / practitioner / therapist; or owner/co-owner of a **verified** gym | `professional_verification_required`, `gym_not_verified` |
| Event | an **approved** `EventOrganiserApplication` | `organiser_application_required` |
| Product | owner/manager of a shop that `_resolve_creator_shop` accepts (verified shop or approved application, payout ready) | `shop_required` + the shop-resolution message |
| Session slot | verified professional (existing rule) | — |

Refusals use the house envelope plus two additive fields:

```json
{
  "success": false,
  "data": null,
  "message": "…",
  "errors": null,
  "pagination": null,
  "code": "gym_needs_practitioner",
  "cta": {"label": "Invite a practitioner", "route": "/my-gyms"}
}
```

Older clients ignore `code`/`cta` and still read `message`.

## Applications hub

`GET /marketplace/my-applications/` returns only the caller's rows, newest
first, aggregated over:

- `ShopVerificationApplication`
- `DeliveryPersonnelApplication`
- `StationApplication`
- `EventOrganiserApplication`
- `VerificationSubmission` (professional verification)

Each row: `kind`, `id`, `title`, `status`, `status_label`, `submitted_at`,
`decided_at`, `rejection_reason`, `next_step`, `portal_route`,
`portal_available`, `resubmit_allowed`, `resource`.

`portal_available` is true only for `approved`, so the sidebar can show a
management portal only when the server would actually accept the user there.

## Event organiser application

`POST /marketplace/event-organiser-applications/` (draft, `submit=true` to
submit), `GET` for the caller's history, and
`PATCH /marketplace/event-organiser-applications/<id>/review/` for staff.

- One live application at a time: a draft or `more_info_needed` row is reused;
  a rejected one stays in history and the next POST starts a fresh draft.
- Review fields are read-only to the applicant.
- Staff review runs both on the marketplace review endpoint and in the admin
  portal queue (`/portal/event-organiser-applications/`, scopes
  `events.applications.read` / `events.applications.write`).
- Existing event creators are grandfathered by migration
  `0031_grandfather_event_organisers`.

## Inventory import

`POST /marketplace/shops/<handle>/inventory/import/` (owner/manager only)
parses a stock sheet into a **stored preview**; it never changes stock.
`POST .../import/<batch_id>/` applies that exact reviewed batch, and
`DELETE .../import/<batch_id>/` cancels it.

- Formats: CSV, XLSX and text-layer PDF (`pdfplumber`, installed in the backend
  image). PDF columns are rebuilt from word positions against the header row.
  Scanned pages need OCR (tesseract), which is not installed; they get a clear
  message to export the sheet as CSV instead.
- Matching: barcode (authoritative when present) → exact product name.
  Unknown or ambiguous rows are errors, never guesses.
- Modes: `absolute` (set stock) or `delta` (adjust). Delta rows are re-based on
  locked stock at apply time; absolute rows apply the previewed count.
- Every applied row writes an `InventoryAdjustment`; an applied batch is
  terminal (re-confirm is 409).
- Errors block confirm unless `allow_partial=true`, which applies only valid
  rows and reports the skipped count.
- App surface: Shop console → Inventory → "Import stock sheet"
  (`/marketplace/shops/:handle/inventory/import`): file picker, mode choice,
  per-row preview with errors, then apply or cancel.

## Stock transfers

`POST /marketplace/shops/<handle>/inventory/transfers/` moves stock to another
shop; `GET` lists transfers in either direction and
`GET .../transfers/<id>/` reads one. The caller must manage **both** shops
(multi-branch operator). Each line matches the destination by explicit id,
barcode, exact name, or creates a clone, and writes paired
`InventoryAdjustment` rows on both sides referencing the transfer. Gyms and
stations are not targets: they hold no product inventory.

## Barcode scanning

- `GET /marketplace/barcode-lookup/?barcode=<6-14 digits>` proxies Open Food
  Facts (free, no API key, identifying User-Agent) and caches hits and misses
  for 24 hours. A provider outage is a 502 with a "enter it manually" message,
  never a 500. Only food products are covered; a 404 is a normal miss.
- App: `/marketplace/scan` (mobile_scanner) pops the first scanned value, with
  manual entry for a refused camera or a worn label. It feeds the product form
  (prefilling empty name/brand/image) and the shop inventory search.

## Sidebar

- **Applications** is always present under "Your business", with a badge for
  in-flight applications.
- Role portals (Shop, Events, Gyms, Stations, Courier, Insights) appear from
  ownership probes. The Events portal also appears as soon as the organiser
  application is approved, even with zero events.
