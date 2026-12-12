# Platform architecture for SHP05 Vertex Auto Parts

Orange = live path (2-minute freshness). Blue = batch (scheduled). Heavy border = built but not fully working or not built. Red dashed = crossed out. Status as of 12 Dec 2026.

```mermaid
flowchart LR
  subgraph Speed["Speed layer (LIVE, freshness 2 min)"]
    direction LR
    S1["Shipment events<br/>air: webhook deployed<br/>ocean: code ready, NOT deployed"]:::partial --> S2["Pub/Sub<br/>air-events, ocean-events<br/>BUILT"]:::live
    S2 -.->|failed messages| S2D["Dead-letter topic<br/>BUILT, verified"]:::live
    S2 --> S3["BigQuery subscriptions<br/>BUILT, WRITES BLOCKED<br/>(billing)"]:::partial
    S3 --> S4[("BigQuery raw<br/>air_events_raw 905 rows<br/>ocean_events_raw 0 rows")]:::partial
    S4 --> S5["Ops view ops_events<br/>BUILT (SHP05)"]:::live
    S5 --> S6["Procurement list<br/>view BUILT<br/>notification NOT BUILT"]:::partial
    S2 -.-> S7["Backlog alert + dashboard<br/>BUILT, on air-events-to-bigquery"]:::live
    SX1["Kafka<br/>CROSSED OUT<br/>GKE cluster still exists, 0 nodes"]:::crossed
    SX2["Dataflow streaming<br/>CROSSED OUT<br/>jobs drained"]:::crossed
  end

  subgraph Batch["Batch layer (daily)"]
    direction LR
    B1["Rate, schedule, booking files<br/>Oct in bucket; Nov generated,<br/>upload blocked"]:::partial --> B2["Cloud Storage<br/>raw bucket"]:::batch
    B2 --> B3["SQL<br/>NOT SCHEDULED, run by hand<br/>replaces Dataproc"]:::partial
    B3 --> B4[("BigQuery curated<br/>bookings, schedules_full,<br/>shipment_on_time")]:::batch
    B4 --> B5["Exec view<br/>BUILT: on-time per lane<br/>savings NOT BUILT"]:::batch
    BX1["Dataproc cluster<br/>CROSSED OUT, deleted"]:::crossed
  end

  classDef live fill:#e07b2e,stroke:#8a4a14,color:#000;
  classDef batch fill:#2f6fdb,stroke:#173f85,color:#fff;
  classDef partial fill:#f3d9b1,stroke:#8a4a14,stroke-width:3px,color:#000;
  classDef crossed fill:#fff,stroke:#c00,stroke-dasharray:5 5,color:#c00;
```

## Decisions
- **Live:** events, Pub/Sub, BigQuery subscription, raw tables, Ops view, alert. The 2-minute freshness target and a possible line stop justify it.
- **Batch:** rate and schedule files, Cloud Storage, SQL, curated tables, Exec view. They change daily and feed negotiations, not alarms.
- **Crossed out:** Kafka, the Dataflow streaming job and the Dataproc cluster. Each is an always-on cost the $50 budget can't carry at this data volume.
- **Added:** dead-letter policy on both subscriptions, a backlog alert on the BigQuery subscription, and the ocean topic and table.
- **Reliability:** the targets are 95% on air and 65% on ocean per lane. The Exec view measures them with the 24-hour rule; only air delays are listed for procurement. Ocean is reviewed in the Exec view.

## Implementation status (12 Dec 2026)
The full status table is in ADR 001. In short: the design is built except where billing blocks it (BigQuery writes, webhook deploy, scheduling, cluster removal). The 2-minute target is not demonstrated on the lightweight path, and the alert does not catch failed writes, which are dead-lettered.

The v2 design for 25 shippers is in `docs/platform-v2.md`.
