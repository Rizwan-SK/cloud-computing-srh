# Platform v2: target architecture (design only, 12 Dec 2026)

Builds on ADR 001 (lightweight Lambda). Everything is serverless and regional, so no single zone is a failure point (the single-zone GKE cluster is gone).

```mermaid
flowchart LR
  subgraph IN["Ingest (europe-west3)"]
    C["Carriers"] -->|"POST /events"| W["Cloud Run: ingest"]
    W --> PA["Pub/Sub air-events"]
    W --> PO["Pub/Sub ocean-events"]
    PA & PO -->|"BigQuery subscription"| RAW[("BQ raw: partitioned by day, clustered by shipper_id")]
    PA & PO -.->|"5 failed deliveries"| DLQ["dead-letter topic"]
    W -.-> ARC[("GCS archive: shipper=ID/date=D (dual-region)")]
  end
  subgraph BATCH["Batch and curated"]
    RF["Rate and schedule files (GCS)"] --> CUR[("BQ curated: bookings, schedules, rates, shipment_on_time")]
    RAW --> OPS["ops_events view"]
    CUR --> RISK["at-risk ocean + air alternatives (daily)"]
    OPS --> RISK
    CUR --> BI[("benchmark_internal (restricted)")]
    BI -->|"suppression rule k>=5"| BP[("benchmark_public (no shipper_id)")]
  end
  subgraph SERVE["Per-shipper serving"]
    SD[("dataset shipper_ID: authorized views, filter hard-coded")]
    CUR --> SD
    OPS --> SD
    BP --> SD
    SD --> DASH["Dashboard (viewer credentials)"]
    SD --> API["Cloud Run API behind API Gateway (key + quota per shipper)"]
    CUR --> EXP["Cloud Run job: ERP export"]
    EXP -->|"SFTP, static egress IP"| VX["Vertex SFTP"]
  end
  subgraph DR["Second region (europe-west1)"]
    RAW -->|"copy every 30 min"| RAW2[("BQ replica")]
    CUR -->|"copy every 30 min"| CUR2[("BQ replica")]
  end
  subgraph OPSX["Operate"]
    CI["GitHub Actions + Workload Identity"] --> TF["Terraform: remote state in GCS"]
    TF --> DEV["dev project"] --> STG["staging project"] --> PROD["prod project"]
    MON["Cloud Monitoring + runbooks"]
  end
```

## Brief item -> design -> ADR
| Brief item | Where it is solved | ADR |
|---|---|---|
| 25 shippers, isolation | shared curated tables, per-shipper authorized-view datasets, CI isolation test | 002 |
| Deletion within 30 days | archive and tables keyed by shipper; one erase pipeline; retention caps | 003 |
| Onboarding the 25th | Terraform shipper map, one PR | 002 |
| 99.5%, zone and region loss | regional serverless; 30-min cross-region copy; freshness probe | 004 |
| Team, environments, no manual change, on-call | 3 projects, PR + pipeline, remote state, runbooks | 005 |
| Shipper API | API Gateway + Cloud Run on serving views | 006 |
| Benchmark | internal aggregate, suppressed public table | 007 |
| Vertex at-risk list and nightly ERP file | daily joined table, export job with versioned format | 008 |
| What first, later, push back | | 009 |
