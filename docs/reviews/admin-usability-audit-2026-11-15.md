# Admin usability review

Date: 2026-11-15

Implementation followup: [admin usability delivery](../ADMIN_USABILITY_UPDATE.md)
records the subsequently implemented slice and validation. The findings below retain
their original review context.

## Basis

`[IMPLEMENTED]` Reviewed the Flutter Admin Studio screens, collection/detail widgets,
admin API handlers and the Android dashboard capture from 2026-11-14. This is a source
and captured UI review, not a new runtime acceptance pass. No application code changed.

## What is already useful

`[IMPLEMENTED]` Search, filtering, paginated lists, report decisions, online place
moderation, account role/activity changes, read only trip inspection, recorded job
diagnostics and audit history exist. Dashboard sources load independently and retain
clearly identified stale results after failures. Admin checks use live server roles.

`[PARTIAL]` Canonical validation/build adapters depend on configured DataFactory and
City Lab evidence. Remote publication, planner replay and complete historical planner
explanations are not available. These should not appear as working controls.

## Recommended first delivery

All recommendations below are `[PLANNED]`, not implemented by this review.

### 1. Put work before statistics

The mobile dashboard currently stacks large metric cards before Requires attention.
Use a compact header and summary, then unresolved reports, failed refresh jobs and city
review items. Put secondary totals below those queues. Keep readable text and tap areas
when large text requires a single column. Desktop can show queues and diagnostics side
by side.

Evidence: `lib/admin/screens/admin_dashboard_screen.dart`,
`lib/admin/widgets/admin_components.dart`.

Acceptance: an admin can reach urgent work without scrolling through every count;
zero, unavailable, stale and loading states remain distinct.

### 2. Preserve the intent of every shortcut

Open reports currently opens the general report list without a status query.
Failed jobs opens System Health, where another action opens the unfiltered jobs list.
Add direct filtered destinations for these actions and visible applied filters.
The report shortcut should select OPEN and REVIEWING, matching its displayed count.
Supporting that combined report filter needs a small explicit API/client contract
extension; do not use only OPEN and silently omit REVIEWING records.

Evidence: `admin_dashboard_screen.dart`, `catalog_screens.dart`,
`operational_screens.dart`, `backend/app/routers/admin.py` and `admin_operations.py`.

Acceptance: destination contents match the clicked count or scope; filters survive
opening a detail screen and returning; new records appear after a completed decision.

### 3. Make review lists efficient on desktop and phone

The collection widget currently uses the same card list on every width. Add desktop
columns for name, city, status and relevant dates, with a selected detail pane where
space permits. Retain concise cards and pushed detail pages on phones. Replace raw
Backend city ID inputs with searchable backend destination choices. Keep canonical
city selection separate because it has a different identity namespace.

Evidence: `admin_collection_screen.dart`, `catalog_screens.dart`,
`backend/app/routers/admin.py` destination endpoints.

Acceptance: filters use named destinations, IDs remain available as secondary copyable
details, and keyboard selection/focus work without losing scroll or filters.

### 4. Present decisions instead of raw records

User and health detail screens rely heavily on RecordSection; nested values become
formatted JSON. Show a user identity header, role/activity badges, linked trips and
explicit account actions. Show health summaries for recorded job states, stale cache
rows and provider cooldowns. Keep raw records in an expandable diagnostics section.
Retain the distinction between configuration, recorded observations and live availability.

Role changes already have confirmation and audit. Improve them with the user's identity,
the exact old/new role, and an operator entered reason rather than only the action title.

Evidence: `people_trip_screens.dart`, `operational_screens.dart`,
`admin_components.dart`, `backend/app/routers/admin.py` user update handler.

Acceptance: an admin can identify the affected account and consequence before confirming;
audit evidence remains accessible; unavailable data never becomes a fabricated activity metric.

### 5. Surface moderation and unify review flow

Place Reports and Online Place Manager are currently under Operations. Give daily review
tasks a prominent navigation group on desktop and a direct dashboard entry on phones.
Keep operations/settings separate from content review. Report detail already links to the
affected place; retain that link and add a clear return to the originating filtered queue.

City review should show existing quality issues, place evidence and review actions together,
with the source release/version visible. Keep review, patch export, canonical application,
pack build and publication as distinct steps with actual capability explanations.

Acceptance: reviewing one issue does not require repeatedly reopening its city and queue;
a completed report decision is never described as a published place correction.

## Later backend work

`[PLANNED]` Saved filter views, assignment/ownership of review tasks, bulk review with
per item outcomes, safe job retry operations and reproducible planner replay would add
utility. They need their own behavior, persistence, authorization and test decisions.
Do not add controls ahead of working backend contracts. Job diagnostics currently has
no admin retry endpoint. Historical planner exclusion reasons are not persisted.

## Suggested order

`[PLANNED]` First ship dashboard hierarchy and correctly filtered shortcuts. Then improve
review lists and user details. Follow with city review workflow and richer operational
diagnostics. Preserve current account work and existing data ownership boundaries.

## Design reference

Flutter's official [adaptive design guidance](https://docs.flutter.dev/ui/adaptive-responsive/best-practices)
and [adaptive layout example](https://docs.flutter.dev/learn/pathway/tutorial/adaptive-layout)
support layouts that adapt to available space while preserving state and keyboard usability.
Verified 2026-11-15. These are layout references, not evidence that proposed app behavior exists.
