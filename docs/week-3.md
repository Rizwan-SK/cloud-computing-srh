# Week 3: Lambda, Kappa and a lakehouse

## Both versions work
- **Lambda (batch):** Spark on Dataproc runs `reliability.sql` over the raw archive. About 3 min of job time plus cluster start-up.
- **Kappa (replay):** the same pipeline replays the Kafka log, and BigQuery runs the same `reliability.sql` on the replayed events.
- **Lakehouse (new this week):** Databricks runs the same SQL on a Delta `gold_carrier_reliability` table, built bronze -> silver -> gold from the same archive file.

## What the comparison showed, and what gold adds
- **2 Dec:** batch, stream and gold match exactly for all six carriers.
- **3 Dec:** gold equals batch. The stream has 11 more arrivals (ATL +3, BLC +2, HRZ +3, KST +1, ORS +2, NWL +0), about 1%.
- **4 Dec:** only the stream has rows (38 arrivals). Batch and gold have none.
- **Cause, now confirmed:** the newest event in silver is 2026-12-03 18:40 UTC. The archive stops there, while the Kafka log held later events. In the Lambda note I had not tested this; the check above does. It is a freshness gap, not a logic error.
- **What gold adds:** every step is a typed, traceable table. Bronze holds the raw 8,883 messages. Silver keeps one row per `event_id` with proper types and the five required fields. I checked it for hidden duplicates, blank values and bad timestamps, and it dropped nothing (8,883 in, 8,883 out). Gold can be rebuilt from silver, and time travel can undo a mistake. Gold totals are 1,069 arrivals and 484 delayed, with no impossible rows.
- **Which table I would show:** gold for 2 and 3 Dec, labelled "data through 3 Dec 18:40 UTC". 3 Dec is slightly understated and 4 Dec is missing, so I would not present 4 Dec as a finished day.

## First model
- **Lane only** (trade lane, origin, destination): test accuracy 0.536, balanced accuracy 0.494, always-on-time baseline 0.552. It is no better than guessing "on time", so I would not ship it.
- **With carrier:** test accuracy ___, balanced accuracy ___ (fill in from Experiments, compared against the 0.552 baseline).
- **Who could use it:** a shipper choosing a carrier could score the same lane for each candidate carrier. An ops team watching shipments already on the water also knows the carrier. It would not help anyone who only learns the carrier after the decision.
- **Caution:** with about two days of data, a carrier effect (for example ATL delayed 131 of 161 on 3 Dec, HRZ 3 of 140) could be one bad day.

## Where a lakehouse fits my launch customer, next to BigQuery
- **Fits:** a traceable, re-runnable history (bronze keeps everything), time travel after a mistake, and SQL and ML on one copy of the data. It also suits archive-based backfills, like the Spark rebuild I would keep as a backup.
- **Fits less:** the customer needs live data within 2 minutes. This week's table was only as fresh as its archive and missed 4 Dec entirely. The Kafka and Dataflow path already covers freshness, so I would keep Kappa for live numbers and use the lakehouse as the checked, historical layer and for model work.
