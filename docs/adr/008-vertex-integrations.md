# ADR 008: Vertex (SHP05) at-risk list and nightly ERP file
Status: Proposed (12 Dec 2026)

## Context
Vertex wants a daily list of ocean shipments at risk of arriving late, each with air lanes that could replace it, and a nightly file of every open shipment's status in its ERP format, delivered by SFTP. Vertex gives one month's notice before a format change. Ocean and air data are in separate parts today.

## Decision
- **At-risk list:** a daily scheduled query on curated tables, which hold both modes in one dataset (ocean raw, air raw, bookings, schedules, rates). An ocean shipment is at risk if it is open and (a) its latest event is delayed or its departure slipped, or (b) the carrier's on-time rate on its lane is below target and the planned arrival is within 5 days. For each, list air alternatives from a maintained `lane_alternatives` table (port to nearby airports) with next departure and rate. Published as a table, as `GET /v1/at-risk`, and on Vertex's dashboard. The week 3 carrier model (0.710 accuracy) can replace the rule later.
- **ERP file:** Cloud Scheduler starts a Cloud Run job nightly. A format template per version lives in the repo (`erp/v1`, `erp/v2`). The job reads Vertex's authorized view, renders the file, uploads by SFTP with a key in Secret Manager, and writes a delivery record. Retry 3 times; alert if no delivery is recorded by 06:00.
- **Format change:** with a month's notice, add `erp/v2`, test in staging against Vertex's sample, then switch by a config flag on the agreed date. Both versions stay available for rollback.
- **Network:** ask Vertex if it allow-lists IPs. If yes, use Cloud NAT with a static egress IP (small cost, in the estimate).

## Consequences
- Delivery depends on Vertex's SFTP; failures are visible and retried, not silent.
- The `lane_alternatives` table needs an owner and review.

## Alternatives rejected
- Pushing the file from a developer's laptop or cron: not auditable and a single point of failure.
- Separate ocean and air stores joined at query time across tools: the shared curated dataset removes the problem.
