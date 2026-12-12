# Lambda vs Kappa: carrier reliability per day

Of the ocean shipments that arrived, how many reported a delay. The same SQL
file (`reliability.sql`) builds the table both ways, so any difference comes
from the path the data took, not from the query.

| | Lambda: batch job | Kappa: replay |
|---|---|---|
| How long to rebuild the table? | About 3 min for the Spark job (17:09:42 to 17:12:42), plus about 2 min of cluster start-up (estimate). The cluster is created for the job and deleted afterwards. | At most about 20 min: the replay started at 17:19 UTC and the row count had levelled off at 9019 by 17:40. Then one BigQuery query of a few seconds. |
| What does it cost to run? | A few cents (estimate): about 5 min of a small temporary Dataproc cluster, which is deleted afterwards. | More than Lambda (estimate): a streaming job that ran for about 20 min and kept billing while idle until I drained it. |
| How much code to maintain? | `reliability.sql`, plus a separate Spark job, the cluster setup and teardown, and the archive step that must keep the raw files. | `reliability.sql`, plus the `--replay` option of the same pipeline (`transforms.py`) that already runs the live path. No second codebase. |
| Do the tables match? | Partly, see below. | Partly, see below. |

Cost note: the billing report for the whole project (all services) was
EUR 0.85 for 2 to 4 December. I could not split it by service, so the per-path
costs above are estimates, not measurements.

## Did the tables match?
Partly.

- **2 December:** exact match for every carrier, in arrivals and on-time share.
  The same SQL gives the same answer on Spark and BigQuery.
- **3 December:** the stream has 11 more arrivals (ATL +3, BLC +2, HRZ +3,
  KST +1, ORS +2, NWL +0), about 1%. The on-time share differs in the third
  decimal for ATL, BLC and KST.
- **4 December:** the batch table has no rows, while the stream has 38 arrivals.

The query is identical, so the difference is in the input. The archive only
holds what `freight-live` read before I drained it. The Kafka log held events
the live job never read (the 38 arrivals on 4 December and, most likely, a few
at the end of 3 December), and the replay reads the whole log. I did not
confirm the 3 December cause with a test on the archive's last `event_time`.
The 2 December match shows the logic itself agrees on both engines.

## Which one I would keep for my launch customer
I would keep **Kappa**. The customer needs live data within 2 minutes, so the
Dataflow pipeline already runs, and a replay reuses that same code. That means
one pipeline to test and fix, instead of a second Spark job that has to stay
consistent with it. The replay also includes the newest events, where the
batch table was missing a whole day. The costs are that replay depends on how
long Kafka keeps its log, and that a replay job does not stop by itself, so it
must be drained when it levels off. For that reason I would keep the raw
archive in Cloud Storage as a backup and re-run the SQL on it with Spark only
if the log no longer holds the history I need.

## Update 12 Dec 2026
I now keep ADR 001 (lightweight Lambda), not Kappa. Kappa's replayable log needs Kafka or an always-on stream job, which the $50 budget cannot carry. The archive's newest event is 2026-12-03 18:40 UTC (confirmed in session 9), which explains the 3 to 4 December gap between the two paths. The newest row in `air_events_raw` is 2026-12-03 18:08:53 UTC; these are two different sources, not a conflict.
