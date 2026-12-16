# 5. Redesign: from one shipper to a product for 25

## 5.1 Where we start
The platform (ADR 001) serves one launch customer. A test on 11 December showed that its live path would not write today: BigQuery subscriptions fail with "Streaming insert is not allowed in free tier" because my billing account is delinquent, and nothing would alert, because failed messages go to the dead-letter topic instead of building a backlog. The views work: of SHP05's five trade lanes, 2 meet their on-time target and 3 miss (air Middle East-Europe 93.3%, ocean Asia-North Europe 51.0%, ocean Transatlantic 64.0%). The redesign must be safe to scale and must notice when it breaks.

## 5.2 Design
Full diagram: `docs/platform-v2.md`. A single set of regional, serverless services replaces the zonal cluster. Isolation is by per-shipper authorized-view datasets over shared tables (ADR 002). Data is organised by shipper so deletion is one pipeline (ADR 003). Three projects, a pipeline and remote Terraform state replace manual changes (ADR 005).

## 5.3 How each requirement is met
| Requirement | Answer | ADR |
|---|---|---|
| Shippers see only their own data | authorized views, CI isolation test | 002 |
| Delete a leaver in 30 days | archive by shipper, erase pipeline, retention caps (about 21 days worst case) | 003 |
| 25th shipper without redesign | one Terraform entry, about 1 hour, to be measured | 002 |
| Cost per shipper | about USD 5.4 vs USD 25 allowed; the 26th adds about USD 0.8 (unverified prices) | cost-estimate-v2 |
| 99.5% monthly | regional services, freshness probe and alerts; composite SLA about 99.9% (assumed) | 004 |
| Zone loss / region loss | no zonal parts / 30-minute cross-region copy, RTO 2 h target, drill needed | 004 |
| Team, environments, on-call | dev/staging/prod, PR + pipeline, runbooks | 005 |
| Shipper API, fair use | API Gateway, key and quota per shipper | 006 |
| Market benchmark | suppress under 5 shippers, 30 shipments, or 50% dominance | 007 |
| Vertex at-risk list and ERP file | joined daily table; versioned export job | 008 |

## 5.4 Priorities and push-back
First: isolation, environments, deletion, monitoring, Vertex. Later: API, region drill, benchmark display. Push back: region-loss RTO against the 99.5% allowance, small-lane benchmarks, deletion of anonymous aggregates, and the cost-split rule (ADR 009).

## 5.5 Migration and proof of concept
Migration (`docs/migration-plan.md`) copies, verifies, switches, waits and only then deletes, with SHP05's on-time rates as the parity check. Proof of concept: `sql/poc_benchmark.sql` runs the benchmark suppression rule on today's bookings. Of 42 lane-and-carrier rows, 2 are shown (Transatlantic, carriers NWL and ORS) and 40 are suppressed, each for a stated reason: fewer than 5 shippers, fewer than 30 shipments, or one shipper above 50% of the shipments.

## 5.6 Limits of this section
Prices and SLAs are unverified estimates. The failover time is a target, not a measurement. Nothing in the redesign is built apart from the proof of concept.
