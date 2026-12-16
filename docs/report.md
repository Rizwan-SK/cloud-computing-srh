# Project report (max 4 pages)

**Launch customer:** SHP05 Vertex Auto Parts. **Targets:** freshness 2 minutes; on-time rate 65% on every ocean lane and 95% on every air lane; budget $50 a month.

## 1. Architecture and why

Vertex supplies car factories that run just in time, so my platform has to answer two different questions:

1. **Live:** is a shipment late right now, so someone can act before a production line stops? This needs the 2-minute freshness.
2. **Historical:** which carriers keep missing the target over weeks, so procurement can renegotiate? This needs months of data, and a daily refresh is enough.

Because the questions differ, I chose a lightweight Lambda design (ADR 001, 23 November; diagram in `docs/architecture/platform.md`):

- **Speed layer:** shipment events go to Pub/Sub, a BigQuery subscription writes them into a live table, and the Ops view reads that table directly. Failed messages go to a dead-letter topic, a backlog alert watches the subscription, and a view lists delayed air shipments for procurement (sending a notification from it is not built).
- **Batch layer:** rate files go to a Cloud Storage bucket, scheduled BigQuery SQL builds curated tables, and the Exec view shows delay per lane and savings.
- **Crossed out:** Kafka, the Dataflow streaming job and the Dataproc cluster. Each is an always-on cost that $50 a month cannot carry.

In the workshops I built the fuller reference stack so I could measure it: ocean events on Kafka (GKE), air events through Pub/Sub (an App Engine webhook that rejects ocean events with a 400), a Dataflow pipeline that merges both into BigQuery and archives raw messages, a Spark job on Dataproc, and a Databricks lakehouse. Monitoring, the alert and the budget are in Terraform. My measurements in sections 3 and 4 come from this stack. The design I would actually run is the lightweight one, and section 4 shows why.

**What is built (12 December).** Built and checked: Pub/Sub topics for air and ocean with BigQuery subscriptions and dead-letter policies; the Ops view (`freight.ops_events`, 214 SHP05 air events after deduplicating 221); the 24-hour on-time view and the Exec view per lane; the procurement list; the corrected backlog alert. Not working or not built: BigQuery writes (blocked, section 3), the ocean path in the deployed webhook (code ready, deploy blocked), scheduled SQL (run by hand), the procurement notification, and removal of the GKE cluster, node pool and registry (blocked). The full table is in the status section of ADR 001.

## 2. Service choices and tradeoffs

| Choice | Rejected | Why | What it costs me |
|---|---|---|---|
| Pub/Sub for air events | Kafka | Air volume is modest, pay-per-message beats a cluster, and it is managed. The shipment ID is the ordering key. | Duplicates: 401 messages held 372 distinct events (about 7% were retried publishes), so I deduplicate on `event_id`. Replay is limited to the topic's retention: 7 days as I configured it (31 days at most). |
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
- **Billing and sandbox (11 to 12 December).** The Mastercard on file was declined for a EUR 36.20 balance, so the billing account is delinquent. Terraform still applied Pub/Sub and BigQuery changes, but BigQuery now follows sandbox rules (30-day expirations, no DML), and `gcloud app deploy`, GKE calls and Cloud Storage writes return 403. I published a test event to each topic on 11 December: nothing reached BigQuery, and the air message arrived in the dead-letter topic after 5 attempts with the error "Streaming insert is not allowed in free tier". The newest air row is from 3 December, when I last ran the generator, so I do not think real events were lost, but I cannot prove it. The dead-letter policy worked as designed; the backlog alert would not have fired, because dead-lettered messages do not build a backlog.
- **Schedules gap (12 December).** 22 of 190 SHP05 bookings (3 air, 19 ocean) pointed at schedules that did not exist: `schedules` ended on 31 October, and bookings placed late in October depart in November. I regenerated November schedules with the course generator (default seed, 45 days; October reproduced exactly, 1,261 rows) and loaded October and November into `schedules_full`. Appending to the original table failed under sandbox rules, and a partition-expiration setting I applied to it deleted its older partitions, so the views now read `schedules_full`. Lesson: try sandbox workarounds on a copy, not on the original table.

## 4. Meeting the targets: freshness, reliability, budget

**Freshness (2 minutes).**
- The Dataflow path on the reference stack met it comfortably. `seconds_behind` on `freight.live_events` was 3, 7, 2 and 4 seconds in four measurements a minute apart.
- `departures_by_port` can lag up to 5 minutes, so that one table misses the target until I shorten its windows.
- I could not measure the BigQuery subscription of the lightweight design: its writes fail while billing is delinquent, so **the 2-minute target is not demonstrated on that path**. The only measured evidence is the reference stack above.
- The backlog alert fires when the oldest unread air event is older than 1 minute. I tested it on 10 December, on the Dataflow-era subscription `air-events-dataflow`: one test event at 19:59 UTC with nothing reading the subscription opened an incident and sent the email. On 12 December I repointed the alert and dashboard to `air-events-to-bigquery`. I have not re-run the drill: a BigQuery subscription acknowledges at once, so a drill needs a failed write. A failed write is dead-lettered and does not back up, so this alert will not catch it; a dead-letter volume alert is still missing. Ocean has no alert.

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
- The platform shows on-time rate per lane (Exec view, below) and can be cut by carrier from the shared view. It lists delayed air shipments for procurement but does not yet send an alert. It cannot make carriers punctual.

**Update, 12 December: the Exec view.** The platform now measures SHP05 itself, per trade lane, from `freight.exec_on_time_by_lane` (24-hour rule, all 190 bookings scored after the schedules reload):

| Trade lane | Mode | Bookings | On time | Target | Result |
|---|---|---|---|---|---|
| Asia-Europe | Air | 66 | 98.5% | 95% | Meets |
| Middle East-Europe | Air | 30 | 93.3% | 95% | Misses (one more on-time shipment would meet) |
| Asia-Mediterranean | Ocean | 18 | 72.2% | 65% | Meets |
| Asia-North Europe | Ocean | 51 | 51.0% | 65% | Misses |
| Transatlantic | Ocean | 25 | 64.0% | 65% | Misses (one more on-time booking would meet) |

The route table above is the October analysis. This one groups routes into trade lanes and covers all bookings, including those whose schedules were missing before the reload, so the percentages are not comparable row by row. The conclusion is the same: the same three areas miss. The November schedule rows come from the course generator, like the rest of the data.

**Budget ($50 a month).**

| | Cost |
|---|---|
| Building and testing the full stack, 16 Nov to 10 Dec | EUR 69.46 before savings (30.31 after), treated as dollars |
| Full stack running every hour of a month (my estimate) | about $235: Kafka on GKE about $150, Dataflow about $80, monitoring about $3 |
| Billing console, 12 December | EUR 32.78 for November; EUR 36.20 for 1 to 11 December, unpaid: card declined, account delinquent |
| Lightweight design in ADR 001 (estimate, to check in the pricing calculator; not measured, billing blocked) | about $1 to $3 |

- The full stack would be about $185 over budget, and Kafka plus the Dataflow worker are about 98% of it. That is why I crossed them out.
- The lightweight design's main risk is dashboard queries: about $30 a month if a dashboard rescans an unpartitioned table, so the live table is partitioned by event time and the Ops view reads a small summary.
- A Terraform budget emails me at 50% and 90% of $50 and warns when I am on track to exceed it. It does not stop anything.
- Cost sources I could not remove: the GKE cluster `freight`, its node pool and the registry (every call returns a billing 403). I deleted 3 orphaned disks and the Kafka firewall rule, and no compute instances are running.
- Tables and views created in `freight` since 11 December carry a 30-day sandbox expiration (confirmed: `schedules_full`, `shipment_on_time`, `ops_events`, `exec_on_time_by_lane`, `procurement_air_delays`), so they disappear on about 5 February 2027 (extended on 12 December with `bq update --expiration`; sandbox allows under 60 days) unless billing is restored.

## 5. The redesign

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
