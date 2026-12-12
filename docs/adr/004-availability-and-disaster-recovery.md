# ADR 004: Availability and disaster recovery
Status: Proposed (12 Dec 2026)

## Context
The ops view must be available 99.5% of each month: 0.5% of 30 days = 216 minutes (3.6 hours) in total. One zone failing must not stop the platform. Losing a region costs at most 1 hour of data. Today's cluster is single-zone. On 11 December a test showed that BigQuery writes fail while the billing account is delinquent, and that nothing alerts, because failed messages are dead-lettered instead of backing up.

## Decision
- **Zone failure:** only regional, multi-zone managed services (Cloud Run, Pub/Sub, BigQuery, GCS). No zonal compute; GKE stays removed.
- **Region failure:** primary europe-west3, standby europe-west1 (both EU). BigQuery tables copied every 30 minutes (RPO <= 30 min plus copy time, within the 1-hour limit). Archive in a dual-region bucket. Everything else is rebuilt from Terraform and the repo.
- **Failover:** run the same pipeline against the standby region with a different variable file. Target RTO: 2 hours, **not yet rehearsed**. The first failover drill is a requirement before go-live.
- **Detection (fixes the gap found on 11 December):**
  - Probe every 5 minutes: `max(publish_time)` lag as a custom metric; alert over 10 minutes.
  - Alert on dead-letter publish volume above 0.
  - Alert on `oldest_unacked_message_age`.
  - Budget alert plus a second billing-account owner. A failed card must never silently stop ingestion.
- Ops view availability estimate: composite of published SLAs (assumed, to verify): BigQuery 99.99%, Cloud Run 99.95%, Pub/Sub 99.95% -> about 99.9%, above 99.5%.

## Consequences
- A real region failover (2 h) would use more than half of the monthly 3.6-hour allowance. See ADR 009: push back and ask to exclude region disasters from the 99.5% figure or accept an RTO measured in a drill.
- Managed BigQuery cross-region disaster recovery needs a higher edition and was rejected on cost; the scheduled copy is cheaper but is not transactional.

## Alternatives rejected
- Active-active in two regions: doubles complexity for a risk the contract does not need.
- Regional GKE: more operations work than the team can carry.
