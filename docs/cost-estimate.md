# Cost estimate

Launch customer: SHP05 Vertex Auto Parts (budget $50 per month)

**Status, 12 December:** this file costs the reference stack I built in the workshops, not the design in ADR 001 (no Kafka, no Dataflow). The billing account is now delinquent: the console shows EUR 32.78 for November and EUR 36.20 for 1 to 11 December, unpaid (card declined). The cost for 25 shippers is in `cost-estimate-v2.md`. The three-node Kafka assumption below is not verified.

## What you've spent so far

From Billing -> Reports: project cloud-computing-515115, 16 Nov to 10 Dec 2026, grouped by Service, usage cost before savings (the real cost, not what free credits covered). Figures are in EUR; I treat them as dollars, as the workshop says.

| Service | Spent so far (EUR) | What it was |
|---|---|---|
| Compute Engine | 25.59 | VM time: Kafka and generator nodes, Dataproc VMs |
| Kubernetes Engine | 35.02 | GKE cluster charge (the report offsets all of it with other savings) |
| Dataflow | 0.20 | The session 7 streaming pipeline and its replay run |
| Dataproc | 0.01 | The session 8 Spark job; the cluster was deleted afterwards |
| BigQuery | 0.00 | Small tables and a few queries |
| Cloud Storage | 0.01 | Raw archive and pipeline files |
| Pub/Sub | 0.00 | Test and workshop events |
| App Engine | 0.00 | Not in the report, so no charge |
| Other (Persistent Disk 2.32, Private Service Connect 3.66, Cloud Monitoring 2.18, network tools 0.47) | 8.63 | Disks, private networking, dashboards and alerts |
| **Total** | **69.46** | After savings the report shows 30.31 |

## What it would cost for a month in production

The workshops switch things off at the end of each session. This platform would run every hour of a 30-day month (730 hours). These are my estimates from list prices in a European region, so check them in the pricing calculator before relying on them.

| Part of your platform | What runs | Per month (USD, estimate) |
|---|---|---|
| Kafka on GKE | 3 e2-standard-2 nodes, 730 h each | about 150 |
| Dataflow streaming | 1 small worker running all month | about 80 |
| Pub/Sub, BigQuery, Cloud Storage | A few thousand events a day, small tables | under 1 |
| Monitoring, dashboard, alerts | One alert policy and one dashboard | about 3 |
| **Total** | | **about 235** |

## Against the budget

- Total per month against the budget: over, by about $185 (roughly 4.7 times the $50 budget).
- Where it comes from: the always-on Kafka nodes and the Dataflow worker are about 98% of the total. The managed services (Pub/Sub, BigQuery, Cloud Storage) are almost free at this volume.
- What brings it under: ADR 001 drops Kafka, the Dataflow worker and Dataproc, and reads events straight from Pub/Sub into BigQuery. Its estimate is about $1 to $3 a month (not yet measured, because BigQuery writes are blocked by billing).
