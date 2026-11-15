# Admin usability delivery

Date: 2026-11-15

`[IMPLEMENTED]` Overview puts failed jobs, unresolved reports and city review work
before statistics. Compact cards preserve honest count/source labels. Reports and online
places have direct dashboard entry points. Dashboard sources still load independently
and preserve identified stale data on refresh failures.

`[IMPLEMENTED]` Unresolved reports explicitly include OPEN and REVIEWING, matching the
dashboard count. Failed job shortcuts select failed jobs directly. Both filters remain
visible and editable. Report decisions remain separate from place changes and publication.

`[IMPLEMENTED]` Wide collection screens show compact columns. Users, trips, online places
and reports can open a detail pane while keeping the list visible. Narrow windows and
large text retain readable cards and pushed detail screens. Closing or returning from
details refreshes the existing query without clearing its search/filter state. Backend
destination filters select a city by name using the existing authorized destination API.

`[IMPLEMENTED]` User detail presents name/email, role/activity badges, backend trip count
and joined date. Technical identifiers are expandable. Account activity and role changes
require an operator reason and identify the affected account and exact role transition.
Reasons use the existing audit contract; self change guards remain unchanged. System Health
separates recorded service observations, background work, cooldowns and expandable raw data.
Provider configuration is not represented as verified connectivity.

## Validation

`[IMPLEMENTED]` Isolated backend admin/auth suite passes 46 checks, including equality
between unresolved report results and the dashboard count, single status compatibility,
and ordinary user denial. No production database or provider write was used.

`[IMPLEMENTED]` All 16 focused Flutter checks pass. Automated UI validation covers dashboard layouts at 320 pixels with 1.6
text scaling, 393 pixels and 1440 pixels, explicit queue filters, operator reason validation,
source failure/retry, identity isolation and existing navigation. Additional checks exercise
desktop detail preservation and name based destination selection. Phone and desktop
dashboard goldens are under `test/goldens/admin_dashboard_*.png`.

`[IMPLEMENTED]` Targeted static analysis and the normal Android debug build pass.
Three documentation consistency checks pass. The populated dashboard and report shortcut
were also inspected on the Android emulator using a temporary synthetic repository fixture.
This verifies native rendering/navigation, independently of the isolated backend tests;
it does not establish hosted account integration. No fixture entrypoint is part of app source.
Runtime captures: [dashboard](visual_checks/admin_usability_20261115/dashboard.png),
[filtered reports](visual_checks/admin_usability_20261115/reports.png).

`[PARTIAL]` Device motion, release performance, broader physical device and hosted deployment
acceptance are separate. No remote deploy, canonical release change or migration is included.
Saved views, assignment, bulk changes, retry mutations and planner replay still require their
own backend contracts. See the [original review](reviews/admin-usability-audit-2026-11-15.md).
