# ADR 002: Tenant isolation and shipper onboarding
Status: Proposed (12 Dec 2026)

## Context
25 shippers share one platform. No shipper may see another's shipments, rates or results, including in shared tables or dashboards. Adding shipper 25 must not need a redesign. Today every table mixes shippers (4 in the data) and the `ops_events` view hard-codes `SHP05`.

## Decision
- One shared set of raw and curated tables, each with `shipper_id` (clustered by it). Shippers get **no access** to them.
- One dataset per shipper, `shipper_<id>`, holding **authorized views** generated from one Terraform module with the shipper filter hard-coded. The shipper's Google group gets Data Viewer on that dataset only.
- Dashboards use viewer credentials on that dataset. No shared dashboard with a filter control (a filter is not a security boundary).
- The API (ADR 006) reads only the caller's dataset.
- A CI test queries each shipper's views as a test identity and fails if any row has another `shipper_id`.
- Onboarding = add one entry to `shippers.tfvars` (id, name, group). A PR runs `plan`, merge applies to staging, then prod after approval. It creates the dataset, views, IAM, API key and quota, and archive prefix. Estimated about 1 hour of work plus review; to be measured in staging. Carrier-side setup (sending `shipper_id`) is separate.

## Consequences
- Cost per shipper stays low: no per-shipper pipelines or table copies.
- One mistaken view template would affect everyone, so the CI isolation test and review are mandatory.
- BigQuery authorized views need the view dataset and source dataset in the same region.

## Alternatives rejected
- Copy tables per shipper: 25 pipelines and 25x storage, no real isolation gain.
- Row-level access policies only: workable, but a policy mistake sits on the shared table. Keep as a possible second layer later.
- One project per shipper: strongest isolation, far too much overhead and cost at this size.
