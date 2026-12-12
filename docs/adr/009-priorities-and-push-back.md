# ADR 009: What comes first, what comes later, what we push back on
Status: Proposed (12 Dec 2026)

## Context
Not everything in the brief can be done equally well within budget (about USD 25 per shipper per month on average, USD 625 for 25 shippers).

## Decision
**First (before shipper 2 goes live):**
1. Tenant isolation and the CI isolation test (ADR 002). A leak ends the business.
2. Environments, remote state and the pipeline (ADR 005). Every later change depends on it.
3. Deletion path and archive restructure (ADR 003). A legal promise.
4. Monitoring and the freshness probe, plus a funded second billing owner (ADR 004). The 11 December test showed the gap.
5. Vertex deliverables (ADR 008): the launch customer, its targets unchanged.

**Later:** shipper API (ADR 006) once the serving datasets exist; region failover drill and replica (ADR 004) before the contract term starts; benchmark pipeline built early but shown only when lanes meet the thresholds (ADR 007).

**Push back:**
- **Region-loss recovery time.** One hour of data is achievable. A recovery time inside the 99.5% allowance (3.6 h/month) is not guaranteed until rehearsed. Ask to exclude declared regional disasters from the monthly figure, or accept the RTO measured in the drill.
- **Benchmark on small lanes.** It cannot be safe with fewer than 5 shippers; we show "insufficient data" rather than a number.
- **Deletion of derived aggregates.** Anonymous aggregates over 5 or more shippers are not shipper data, and are recomputed daily, so they are not individually deleted.
- **Cost split.** Shared parts split equally across shippers; variable parts by measured use (BigQuery bytes, API calls). Needs a decision from the company before pricing.
- **Vertex format changes without notice** are out of scope; the month's notice is a dependency.
