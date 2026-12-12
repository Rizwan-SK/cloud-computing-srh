# Session 7: speed layer on Dataflow

## What the pipeline does, box by box
1. **Read**: the live job reads ocean events from the Kafka topic
   `ocean-events` (through the VPC listener on the node's internal IP) and air
   events from the Pub/Sub subscription `air-events-dataflow`, then merges
   them into one stream.
2. **Archive**: every raw message, exactly as it arrived, is also written to
   Cloud Storage in 5-minute files. This keeps the original data even if
   later boxes drop or change it.
3. **Parse and drop bad messages** (`parse_event`): each message is decoded as
   JSON. Invalid JSON, non-objects, missing or empty required fields and
   unknown event types become `None` and are filtered out, so one bad message
   cannot make the pipeline retry forever.
4. **Deduplicate** (`dedupe_key`): events are keyed on `event_id`, and
   `DeduplicatePerKey` keeps the first copy and drops resends seen within
   10 minutes.
5. **Event time** (`event_timestamp`): each event is stamped with its own
   `event_time`, so windows follow when the event happened, not when it
   arrived.
6. **Write live events**: each clean event becomes a row in the BigQuery table
   `freight.live_events` as soon as it is processed.
7. **Departures per port**: DEPARTED events are grouped into 5-minute fixed
   windows, counted per port, and written to `freight.departures_by_port`.

## Freshness target and measurement
My launch customer's target is 2 minutes (120 seconds): the ADR requires it so
that someone can act on a late shipment before a line stops. I measured
`seconds_behind` on `freight.live_events` four times, about a minute apart,
once the job had reached steady state, and got 3, 7, 2 and 4 seconds. The
newest event in the table is therefore usually only a few seconds old, so the
target is met with a wide margin. The table held 8197 rows and 8197 distinct
event_ids, so no duplicate got through: the dedupe on `event_id` is working.

## One thing I would change
The `departures_by_port` table uses 5-minute windows, and a window only
produces its result once it closes. So that table can be up to 5 minutes
stale, more than double the 2-minute target, even though `live_events` is
only seconds behind. I would shrink the window to 1 minute, or add early
triggers so partial counts are emitted every 30 to 60 seconds. For my launch
customer, a late departure count is exactly what someone needs to see before
a line stops.

## Update 12 Dec 2026
Dataflow streaming was dropped in ADR 001. A BigQuery subscription does the raw load without pipeline code. The `freight-live` and `freight-replay` jobs are drained. The subscription `air-events-dataflow` still exists and is to be destroyed (alert and dashboard now watch `air-events-to-bigquery`).
