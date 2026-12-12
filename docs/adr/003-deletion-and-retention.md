# ADR 003: Shipper data deletion and retention
Status: Proposed (12 Dec 2026)

## Context
A leaving shipper can ask for deletion of all its data within 30 days, wherever it is. Today the raw archive is partitioned by date only and mixes shippers, so deleting one shipper means rewriting every file. The archive has never been changed or deleted.

## Decision
- **New archive layout:** `shipper=<id>/date=<d>/...`. Deleting a shipper from the lake = deleting one prefix.
- **Tables:** raw and curated tables are clustered by `shipper_id`; deletion is `DELETE ... WHERE shipper_id = X`.
- **One pipeline, `erase-shipper <id>`**, run through a reviewed PR/approval. It deletes the archive prefix, the BigQuery rows (raw, curated, replica), the shipper dataset, the API key and secrets, then writes an audit record (no personal payload). Target: executed within 7 days of the request.
- **Copies with their own retention**, all kept under the 30-day limit:
  - BigQuery time travel set to 2 days; fail-safe is fixed at 7 days.
  - GCS soft delete 7 days, object versioning off.
  - Pub/Sub topic and dead-letter retention 7 days.
  - The cross-region replica is overwritten every 30 minutes, so the delete propagates.
  - Application logs never contain event payloads; default log retention is 30 days.
  - Worst case after execution is about 14 days, so the request-to-gone path is at most 21 days.
- **Benchmark aggregates** (ADR 007) hold no shipper identity and are recomputed daily, so the leaver's contribution disappears within a day.

## Consequences
- Needs a one-time archive rewrite (migration plan phase 3).
- Backups cannot be kept longer than 30 days without breaking the promise.

## Alternatives rejected
- Per-shipper encryption keys with key destruction ("crypto-shredding"): elegant, but extra key management cost and complexity for this size.
- Rewrite date-partitioned files per request: expensive and slow, and hard to prove complete.
