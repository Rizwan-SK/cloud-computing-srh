# SHP05 Vertex Auto Parts: freight analytics platform (my project)

Launch customer SHP05. Targets: freshness 2 minutes; on time (at most 24 h late) 65% per ocean lane and 95% per air lane; budget $50 a month. Design: lightweight Lambda, see [ADR 001](docs/adr/001-processing-pattern.md) and the [diagram](docs/architecture/platform.md). Report: [docs/report.md](docs/report.md).
Redesign for 25 shippers: ADRs 002 to 009 in [docs/adr](docs/adr), [platform v2](docs/platform-v2.md), [cost estimate](docs/cost-estimate-v2.md), [migration plan](docs/migration-plan.md).

## Status (12 Dec 2026)
- **Works:** Pub/Sub topics for air and ocean, dead-letter policies, the Ops view, the 24-hour on-time view and Exec view, the procurement list, the backlog alert.
- **Result:** 2 of 5 SHP05 trade lanes meet target; ocean Asia-North Europe, ocean Transatlantic and air Middle East-Europe miss.
- **Blocked by billing (account delinquent):** BigQuery subscription writes, deploying the ocean webhook, scheduled SQL, removing the GKE cluster. The 2-minute freshness target is therefore not demonstrated.

## Where things are
- Pub/Sub, BigQuery raw tables, webhook: `sessions/06-pub-sub-and-app-engine/starter/` (`main.tf`, `ocean.tf`, `app/main.py`)
- Monitoring and SQL views: `sessions/10-production-readiness-and-project-lab/starter/` (`main.tf`, `sql/`)
- Event generator: `event-generator/`

## How to run
```bash
cd sessions/06-pub-sub-and-app-engine/starter && terraform init && terraform apply
cd app && gcloud app deploy
cd ../../../10-production-readiness-and-project-lab/starter && terraform apply
# views, in order: sql/ops_events.sql, sql/on_time.sql, sql/exec_on_time_by_lane.sql, sql/procurement.sql
cd ~/cloud-computing-srh/event-generator
python3 -m generator stream --mode both --sink http --http-url https://cloud-computing-515115.ey.r.appspot.com/events --rate 2 --count 200
```
Each Terraform folder needs a `terraform.tfvars` with your project ID (copy the example). `schedules_full` was created by hand from generated files (`python3 -m generator batch --start 2026-10-01 --days 45`) and is not in Terraform.

## Known limits
See the status section of ADR 001 and section 3 of the report.

---

# Cloud Computing and Data Architectures — SRH Hamburg, Winter 2026

Over five weeks you build a freight-analytics data platform on Google Cloud, layer by layer, then redesign it and defend it at an architecture board.

Sessions run 16:30–19:00 in seminar room 1.4.

## Start here
1. Read the [course overview](COURSE_OVERVIEW.md)
2. [Set up Google Cloud](setup/gcp.md)
3. [Set up Databricks Free Edition](setup/databricks.md)
4. Fork this repo in session 3: your fork holds your own project, and it's what you hand in.

## Schedule
| # | Date | Session |
|---|---|---|
| 01 | 2026-11-16 | [Cloud architecture and GCP fundamentals](sessions/01-cloud-architecture-and-gcp-fundamentals) |
| 02 | 2026-11-18 | [Storing data in the cloud](sessions/02-storing-data-in-the-cloud) |
| 03 | 2026-11-20 | [Batch, streams and architecture patterns](sessions/03-batch-streams-and-architecture-patterns) |
| 04 | 2026-11-23 | [Docker and Kubernetes on GKE](sessions/04-docker-and-kubernetes-on-gke) |
| 05 | 2026-11-25 | [Kafka on GKE](sessions/05-kafka-on-gke) |
| 06 | 2026-11-30 | [Pub/Sub and App Engine](sessions/06-pub-sub-and-app-engine) |
| 07 | 2026-12-02 | [Dataflow](sessions/07-dataflow) |
| 08 | 2026-12-03 | [Spark on Dataproc](sessions/08-spark-on-dataproc) |
| 09 | 2026-12-04 | [Databricks](sessions/09-databricks) |
| 10 | 2026-12-09 | [Production readiness and project lab](sessions/10-production-readiness-and-project-lab) |
| 11 | 2026-12-10 | [Evolution brief](sessions/11-evolution-brief) |
| 12 | 2026-12-11 | [Redesign lab](sessions/12-redesign-lab) |
| 13 | 2026-12-14 | [Architecture board: shippers 1-3](sessions/13-architecture-board-shippers-1-3) |
| 14 | 2026-12-16 | [Architecture board: shippers 4-6](sessions/14-architecture-board-shippers-4-6) |
| 15 | 2026-12-18 | [Architecture board: shipper 7, then recap and AI foundations](sessions/15-recap-and-ai-foundations) |

## Repo layout
- `setup/` — account setup guides
- `sessions/` — one folder per session: slides, workshop, starter code, notes
- `project/` — brief, report template, marking criteria
- `architecture/` — reference architecture
- `event-generator/` — the shipment event generator used from session 2
