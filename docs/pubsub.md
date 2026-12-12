# Session 6: air events through Pub/Sub

## Webhook URL
https://cloud-computing-515115.ey.r.appspot.com

## Response to the bad (OCEAN) request
```
HTTP/2 400 
content-type: application/json
x-cloud-trace-context: f8d8337e5d6007a9315923ef7f5cc85b;o=1
date: Thu, 03 Dec 2026 17:19:50 GMT
server: Google Frontend
content-length: 102

{"error":"unsupported mode 'OCEAN': only AIR events are accepted here; ocean events belong on Kafka"}
```

## Duplicates query (step 6)
```
messages  pubsub_message_ids  distinct_events
401       401                 372
```
401 messages were stored, each with a unique Pub/Sub message ID, but only
372 distinct event_ids, so 29 events were published more than once. Because
the message IDs are all different, these are retried publishes (a new message
each time), not Pub/Sub redeliveries, so deduplication must use event_id.

## Pub/Sub or Kafka for the launch customer's air events?
I would keep Pub/Sub for the launch customer's air events. Air volumes are modest, so pay-per-message pricing is cheaper than running a Kafka cluster, and as a fully managed service it needs very little operational effort. Ordering is handled by using the shipment ID as the ordering key, so each shipment's events arrive in sequence. The trade-off is duplicates: my query found 401 messages but only 372 distinct events, so consumers must deduplicate on event_id, because message IDs differ between retried publishes. Replay is also limited to the retention window (up to 31 days), whereas Kafka can retain the log indefinitely, so if the customer needs long-term reprocessing, or volumes grow a lot, I would move air events to Kafka alongside ocean.

## Update 12 Dec 2026
Kafka is no longer part of the design (ADR 001): Pub/Sub is the only ingestion path. `air-events-to-bigquery` now has a dead-letter policy, and an `ocean-events` topic, `ocean_events_raw` table and `ocean-events-to-bigquery` subscription were added. The webhook in `app/main.py` now routes AIR and OCEAN to their own topics, but that version is not deployed (billing delinquent), so the deployed webhook still rejects OCEAN. BigQuery writes fail ("Streaming insert is not allowed in free tier"); failed messages are dead-lettered. Topic retention is 7 days, which is the replay window.
