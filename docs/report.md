# Project report (max 4 pages)

**Launch customer:** SHP05 Vertex Auto Parts. **Targets:** freshness 2 minutes; on-time rate 65% on every ocean lane and 95% on every air lane; budget $50 a month.

## 1. Architecture and why

Vertex supplies car factories that run just in time, so my platform has to answer two different questions:

1. **Live:** is a shipment late right now, so someone can act before a production line stops? This needs the 2-minute freshness.
2. **Historical:** which carriers keep missing the target over weeks, so procurement can renegotiate? This needs months of data, and a daily refresh is enough.

Because the questions differ, I chose a lightweight Lambda design (ADR 001, 23 November; diagram in `docs/architecture/platform.md`):

- **Speed layer:** shipment events go to Pub/Sub, a BigQuery subscription writes them into a live table, and the Ops view reads that table directly. Failed messages go to a dead-letter topic, and an alert tells procurement about air delays.
- **Batch layer:** rate files go to a Cloud Storage bucket, scheduled BigQuery SQL builds curated tables, and the Exec view shows delay per lane and savings.
- **Crossed out:** Kafka, the Dataflow streaming job and the Dataproc cluster. Each is an always-on cost that $50 a month cannot carry.

In the workshops I built the fuller reference stack so I could measure it: ocean events on Kafka (GKE), air events through Pub/Sub (an App Engine webhook that rejects ocean events with a 400), a Dataflow pipeline that merges both into BigQuery and archives raw messages, a Spark job on Dataproc, and a Databricks lakehouse. Monitoring, the alert and the budget are in Terraform. My measurements in sections 3 and 4 come from this stack. The design I would actually run is the lightweight one, and section 4 shows why.

## 2. Service choices and tradeoffs

| Choice | Rejected | Why | What it costs me |
|---|---|---|---|
| Pub/Sub for air events | Kafka | Air volume is modest, pay-per-message beats a cluster, and it is managed. The shipment ID is the ordering key. | Duplicates: 401 messages held 372 distinct events (about 7% were retried publishes), so I deduplicate on `event_id`. Replay is limited to 31 days. |
| Lightweight Lambda | Kappa | Freshness applies to alerts, and history is cheap in a daily batch. Kappa needs a long-lived log, meaning Kafka or an always-on stream job. | Two paths to maintain. The "on time" rule (arrival at most 24 hours after plan) is defined once, in a shared view. |
| BigQuery subscription (live) | Dataflow streaming | It writes straight to BigQuery with no worker billing by the hour. | Deduplication and bad-message handling move into SQL and the dead-letter topic. |
| Scheduled BigQuery SQL (batch) | Dataproc | The history is small, and my comparison showed the same SQL gives the same answer on Spark and BigQuery. | No Spark path for a very large backfill. |
| Databricks lakehouse (experiment only) | Running it for the customer | Traceable, re-runnable tables, time travel and ML on one copy of the data. | Only as fresh as its archive (section 3), so it cannot serve a 2-minute target. |

## 3. What I tried, what failed, what I changed

- **Pub/Sub (session 6).** I sent an OCEAN event to the air webhook and got the intended 400. The duplicates query found 29 repeated events in 401 messages. The message IDs were all different, so these were retried publishes, and deduplication must use `event_id`.
- **Dataflow (session 7).** The pipeline parses, deduplicates on `event_id`, stamps event time and writes to `freight.live_events`: 8,197 rows and 8,197 distinct events, so no duplicate got through. In CI, 10 of 13 tests failed because my fixes to `transforms.py` existed only in Cloud Shell. After I committed them, all 13 passed. I would still shorten the 5-minute windows of `departures_by_port`, which only emit when a window closes.
- **Lambda vs Kappa (session 8).** Both paths run the same `reliability.sql`. The tables matched exactly on 2 December. On 3 December the stream had 11 more arrivals (about 1%), and on 4 December only the stream had rows (38 arrivals). I first guessed duplicates, but the query uses `COUNT(DISTINCT shipment_id)`, so duplicates cannot inflate it. In session 9 I confirmed the real cause: the archive's newest event is 2026-12-03 18:40 UTC, so it simply ends there while the Kafka log held later events. That is a freshness gap, not a logic error.
- **Changing my mind.** After session 8 I preferred Kappa for code reuse. ADR 001, written earlier, chose lightweight Lambda on cost. The session 10 bill supports the ADR (section 4), so I keep it.
- **Lakehouse (session 9).** Silver kept all 8,883 bronze rows, with no nulls, blanks, bad timestamps or hidden duplicates. A lane-only delay model scored 0.536 accuracy and 0.494 balanced accuracy, below the 0.552 of always predicting "on time", so it is not worth shipping. I also found two flaws in my gold table: silver dropped `shipper_id`, so gold covers all ocean events and not only SHP05, and gold counts a shipment as late if it reported a DELAYED event, not by the 24-hour rule. So I cannot compare it with the 65% target.
- **Alert drill (session 10).** My first drill produced no email, and I did not confirm why. On the second attempt I checked that no Dataflow job was reading the subscription, confirmed the email channel, did not clear the backlog early, and waited. The incident opened and the email arrived. Clearing the backlog early closes the incident before the email goes out.
- **CI and Terraform (session 10).** CI failed on Terraform formatting and on the uncommitted `transforms.py`. My first `terraform apply` also failed because `terraform.tfvars` still held the example values, and the validation rule (at least 1 minute, because Pub/Sub reports once a minute) caught it. After I fixed these, the last commit I checked passed CI.

## 4. Meeting the targets: freshness, reliability, budget

**Freshness (2 minutes).**
- The Dataflow path met it comfortably. `seconds_behind` on `freight.live_events` was 3, 7, 2 and 4 seconds in four measurements a minute apart.
- `departures_by_port` can lag up to 5 minutes, so that one table misses the target until I shorten its windows.
- I expect the BigQuery subscription of the lightweight design to be as fast, but I have not measured it.
- The backlog alert fires when the oldest unread air event is older than 1 minute. I tested it on 10 December: one test event at 19:59 UTC with nothing reading the subscription opened an incident and sent the email. The alert watches only the air subscription, so ocean freshness has no alert yet.

**Reliability (65% ocean, 95% air).** Mostly a carrier problem. From `docs/metrics.md` (October 2026, on time means at most 24 hours late):

| Lane | Mode | On time | Target | Result |
|---|---|---|---|---|
| SGSIN → BEANR | Ocean | 44.4% | 65% | Misses |
| NLRTM → USHOU | Ocean | 50.0% | 65% | Misses |
| CNNGB → DEHAM | Ocean | 60.0% | 65% | Misses |
| CNSHA → ITGOA | Ocean | meets | 65% | Meets |
| DXB → FRA | Air | 93.3% | 95% | Misses by two late shipments |
| ICN → FRA, HKG → AMS | Air | meet | 95% | Meet |

- On the three failing ocean lanes, Atlas was late on 6 of 6 shipments and Horizon was on time on 7 of 7. Several cells have only 1 to 4 shipments, so this is evidence for negotiation, not proof.
- My lakehouse data agrees in direction (Atlas 18.6%, Horizon 97.9% on 3 December), but it uses a different definition of late, so I use it only as a consistency check.
- The platform shows on-time rate per lane and per carrier and alerts on air delays. It cannot make carriers punctual.

**Budget ($50 a month).**

| | Cost |
|---|---|
| Building and testing the full stack, 16 Nov to 10 Dec | EUR 69.46 before savings (30.31 after), treated as dollars |
| Full stack running every hour of a month (my estimate) | about $235: Kafka on GKE about $150, Dataflow about $80, monitoring about $3 |
| Lightweight design in ADR 001 (estimate, to check in the pricing calculator) | about $1 to $3 |

- The full stack would be about $185 over budget, and Kafka plus the Dataflow worker are about 98% of it. That is why I crossed them out.
- The lightweight design's main risk is dashboard queries: about $30 a month if a dashboard rescans an unpartitioned table, so the live table is partitioned by event time and the Ops view reads a small summary.
- A Terraform budget emails me at 50% and 90% of $50 and warns when I am on track to exceed it. It does not stop anything.

## 5. The redesign

[To write after the session 11 evolution brief: updated diagram, an ADR per major change, a cost estimate against $50, a migration plan that loses no data, and this section.]
