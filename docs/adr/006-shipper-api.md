# ADR 006: Shipper API
Status: Proposed (12 Dec 2026)

## Context
Larger shippers want shipment status and carrier reliability in their own systems. Each may only ever see its own data, and one shipper's heavy use must not slow others.

## Decision
- API Gateway in front of a Cloud Run service. One API key per shipper, mapped to the shipper's id server-side (the caller never sends its own id).
- The service queries only that shipper's authorized-view dataset (ADR 002), using a service account with no access to raw or curated tables.
- Endpoints: `GET /v1/shipments?status=`, `GET /v1/shipments/{id}`, `GET /v1/carrier-reliability`, `GET /v1/at-risk`.
- **Fairness:** a quota and rate limit per key at the gateway, a response cache for the reliability endpoint (it changes daily), and a max-instances cap on the service. Reads come from small pre-aggregated serving tables, not raw scans.
- Versioned paths (`/v1`) so format changes do not break shippers.

## Consequences
- Built second (after isolation, deletion and environments), because it depends on the serving datasets.
- A noisy shipper is slowed by its own quota, not by others.

## Alternatives rejected
- Giving shippers direct BigQuery access: simplest, but exposes the warehouse and cost to them.
- Cloud SQL as an API store: another database to run and back up; not needed at this volume.
