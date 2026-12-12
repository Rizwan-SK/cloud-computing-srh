# Migration plan: today's platform to platform v2 (12 Dec 2026)

**Rule: nothing is deleted until its replacement is verified.** Every phase has a verification and a rollback.

## Starting point
One project (`cloud-computing-515115`), Pub/Sub + BigQuery subscriptions (writes fail while billing is delinquent; newest row 3 Dec), App Engine webhook, BigQuery tables and views, raw files in GCS partitioned by date, local Terraform state in Cloud Shell, GKE cluster in ERROR with no nodes.

## Phase 0: prerequisite (week 1)
Restore billing under a company account with two owners, then remove the 30-day sandbox expirations on `freight` tables and put `schedules_full` (created by hand) under Terraform. Without it nothing below can run. Deploy the ocean webhook already in the repo.
- Verify: `air_events_raw` and `ocean_events_raw` receive rows; replay the retained Pub/Sub backlog if still inside 7 days.
- Rollback: none needed.

## Phase 1: foundations (week 1-2)
Create `tooling`, `dev`, `staging`, `prod` projects. Create the state bucket; migrate state with `terraform init -migrate-state`. Set up the pipeline and branch protection.
- Verify: a PR plan runs; an apply to dev works.
- Rollback: old state files stay in the repo history and Cloud Shell until phase 6.

## Phase 2: copy before change (week 2)
Copy all BigQuery tables and all GCS objects to `prod` (or an archive bucket). Verify: row counts per table per day, `COUNT(DISTINCT event_id)`, object counts and checksums.
- Rollback: the source is untouched.

## Phase 3: restructure the archive (week 2-3)
Rewrite files from `date=` to `shipper=<id>/date=<d>/` by copy. Point readers at the new layout. Delete the old layout only after 14 days of clean runs.
- Verify: per-shipper row totals equal the old totals; `erase-shipper` run on a synthetic shipper in staging removes everything.
- Rollback: old layout still present.

## Phase 4: dual-run ingestion (week 3-4)
Deploy the new Cloud Run ingest to `prod` while App Engine keeps running. Mirror a share of carrier traffic; compare counts and `event_id` sets between old and new for 3 days. Then cut carriers over by URL change one by one, SHP05 first.
- Verify: no gaps by `event_id`; freshness probe under 2 minutes; dead-letter empty.
- Rollback: switch URL back; Pub/Sub retains 7 days for replay.

## Phase 5: curated layer and views (week 4)
Deploy views and scheduled queries from the repo. Compare against today's outputs: **SHP05 on-time rates must match** (air Asia-Europe 98.5%, Middle East-Europe 93.3%, ocean Asia-Mediterranean 72.2%, Asia-North Europe 51.0%, Transatlantic 64.0%) and `ops_events` counts.
- Rollback: old views remain until phase 6.

## Phase 6: retire (week 5)
After 14 days with no differences: destroy GKE `freight`, node pool, registry, `air-events-dataflow`, old Dataflow resources, the old App Engine version, and old-layout archive.
- Rollback: Terraform plus the phase 2 copy.

## Then: onboard shippers 2 to 25
Follow ADR 002 (one entry per shipper). Start with 2 to 3 shippers, check the isolation test and cost per shipper, then go in batches.

## Data-loss controls
Copy then verify then switch then wait then delete; Pub/Sub 7-day retention; BigQuery time travel; the dead-letter topic; the freshness probe. Deletion of a shipper's data (ADR 003) is the only intentional destruction.
