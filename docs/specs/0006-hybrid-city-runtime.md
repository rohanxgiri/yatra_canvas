# Phase 8 hybrid city runtime

Status: In Progress

- `[IMPLEMENTED]` CityPack identifiers drive local storage and trip planning. The backend uses its own city and place identifiers. Preserve the pack identifiers and use the backend city UUID only at the network boundary.
- `[IMPLEMENTED]` Render immutable pack and retained runtime data first. Refresh the active recommendation profile with existing backend APIs in the background. A successful merge publishes a city change event. Search displays local matches before any network results.
- `[IMPLEMENTED]` Match provider identifiers when present. Otherwise require an exact normalized name or alias, compatible category, short coordinate distance and an unambiguous candidate. Keep separate SQLite rows for online additions and provenance. Preserve existing trip place snapshots and assistant evidence.
- `[PARTIAL]` Versioned, bounded geographic packages render in the existing Flutter map. Public OSM tiles cover interactive viewports. Markers and schematic connections remain available when street detail is unavailable. Hosted delivery of map updates and new route geometry needs rollout acceptance.
- `[IMPLEMENTED]` Keep the approved four tab bar. Place the Assistant entry in the main shell header and add contextual entries where a destination, attraction or itinerary is already known. Persist bounded conversation history on the device. Retain the existing replan preview token and explicit confirmation.

Acceptance covers local first render, tracked retries, identity stability, offline restart, map and route source labels, and an installable release with its existing development certificate. Hosted and physical Android acceptance require observed runtime evidence.
