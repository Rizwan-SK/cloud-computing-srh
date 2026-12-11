# Week 3: Lambda, Kappa and a lakehouse

## Both versions work
- **Lambda (batch):** Spark on Dataproc runs `reliability.sql` over the raw archive. The job takes about 3 minutes plus cluster start-up, and the cluster is deleted afterwards.
- **Kappa (replay):** the same pipeline replays the Kafka log, and BigQuery runs the same `reliability.sql` on the replayed events.
- **Lakehouse (new this week):** Databricks runs the same SQL on a Delta table, `gold_carrier_reliability`, built bronze, silver, gold from the same archive file.

## What the comparison showed, and what gold adds
- **2 December:** batch, stream and gold match exactly for all six carriers.
- **3 December:** gold equals batch. The stream has 11 more arrivals (ATL +3, BLC +2, HRZ +3, KST +1, ORS +2, NWL +0), about 1%.
- **4 December:** only the stream has rows (38 arrivals). Batch and gold have none.
- **Cause, now confirmed:** the newest event in silver is 2026-12-03 18:40 UTC. The archive ends there, while the Kafka log held later events. In the Lambda note I had not tested this; the check above does. It is a freshness gap, not a logic error.
- **What gold adds:** every step is a typed, traceable table. Bronze keeps all 8,883 raw messages. Silver keeps one row per `event_id` with proper types, and I checked it for nulls, blanks, bad timestamps and hidden duplicates: it dropped nothing (8,883 in, 8,883 out). Gold can be rebuilt from silver, and time travel can undo a mistake. Gold totals are 1,069 arrivals and 484 delayed, with no impossible rows.
- **Two limits of my gold table:** silver dropped `shipper_id`, so gold covers all ocean events, not only my launch customer's. It also counts a shipment as late if it reported a DELAYED event, not by the 24-hour rule in the targets, so I cannot compare it with the 65% on-time target.
- **Which table I would show:** gold for 2 and 3 December, labelled "data through 3 December 18:40 UTC". 3 December is slightly understated and 4 December is missing, so I would not present 4 December as a finished day.

## First model
- **Lane only** (trade lane, origin, destination): test accuracy 0.536, balanced accuracy 0.494. Always predicting "on time" scores 0.552. So it does no better than guessing, and I would not ship it.
- **With carrier:** test accuracy 0.710, balanced accuracy 0.706, against the same 0.552 baseline. Knowing the carrier lifts accuracy by about 16 points over always predicting "on time" and takes balanced accuracy from chance (0.494) to 0.706. So the carrier carries most of the signal, and lane alone carries almost none.
- **Who could use it:** a shipper choosing a carrier could score the same lane for each candidate carrier and compare. An ops team watching shipments already on the water also knows the carrier. It would not help anyone who learns the carrier only after the decision.
- **Caution:** with about two days of data, a carrier effect (ATL delayed 131 of 161 arrivals on 3 December, HRZ 3 of 140) could be one bad day. It does agree in direction with my October lane data, where Atlas was late on every shipment on the three failing ocean lanes and Horizon was never late.

## Where a lakehouse fits my launch customer, next to BigQuery
- **Fits:** traceable, re-runnable tables, time travel after a mistake, and SQL and ML on one copy of the data. It suits archive-based backfills.
- **Fits less:** my launch customer (SHP05) needs live data within 2 minutes on a $50 monthly budget. The lakehouse was only as fresh as its archive, and it would add a second platform to pay for and run. My design (ADR 001) already keeps history in BigQuery curated tables with scheduled SQL, which covers the same batch need.
- **Where I would still use it:** if the customer later wants ML on carrier delays or needs to restore an earlier version of the data. For the live path I would keep Pub/Sub into BigQuery.
