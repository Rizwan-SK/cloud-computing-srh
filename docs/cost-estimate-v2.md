# Cost estimate v2: 25 shippers (12 Dec 2026)

**Status: estimate, not verified.** Unit prices are approximate list prices from memory, not checked against the pricing calculator, and europe-west3 can be 10 to 20% above US prices. Before the board, re-price each line at https://cloud.google.com/products/calculator and update the Amount column. The structure and formulas stay the same. This replaces the earlier USD 235 estimate, which assumed Kafka and a GKE cluster (both removed by ADR 001).

## Budget
Launch budget USD 50 per month. Platform average per shipper = half = **USD 25**. For 25 shippers: **USD 625 per month** in total.

## Monthly cost at 25 shippers (USD)
| Line | Type | Amount | Basis |
|---|---|---|---|
| Cloud Run: ingest, API, ERP job (prod) | Fixed | 20 | 2 services, 1 idle instance each |
| API Gateway | Fixed + use | 6 | about 2M calls at roughly USD 3/M |
| Cloud NAT + static IP (SFTP allow-list) | Fixed | 10 | one gateway, one address |
| Secret Manager, Scheduler, Artifact Registry | Fixed | 5 | |
| Monitoring, logging, probes | Fixed | 15 | mostly within free tiers |
| GCS archive, dual-region (about 50 GB) | Fixed | 2 | |
| Terraform state bucket, CI | Fixed | 1 | |
| **Fixed subtotal (prod)** | | **59** | |
| Pub/Sub (4x today's events) | Variable | 2 | far below 1 TiB |
| BigQuery storage incl. replica (about 20 GB) | Variable | 1 | |
| BigQuery queries (about 3 TiB scanned, 1 TiB free) | Variable | 13 | at about USD 6.25/TiB |
| API and cross-region transfer | Variable | 3 | |
| **Variable subtotal** | | **19** | |
| Staging + dev (pay-per-use, scaled to zero) | Fixed | 25 | |
| **Subtotal** | | **103** | |
| Contingency 30% | | 31 | unverified prices |
| **Total** | | **about 134** | |

## Results
- **Per shipper at 25: about USD 5.4 per month** (134 / 25), against USD 25 allowed. That uses about 21% of the budget.
- **One more shipper (the 26th): about USD 0.8 per month** (variable 19 / 25 = 0.76). The fixed parts do not grow; the 26th adds storage, queries, API calls and Pub/Sub. Plus a small amount of engineer time for onboarding, which is not a cloud cost.
- Costs are low because volume is tiny (4 shippers produced about 1,000 raw events) and everything is serverless. The risk is volume, not the fixed items. If events and queries grow **10x**, variable cost rises by about USD 170 to about USD 300 total (about USD 12 per shipper), still inside USD 625.

## Allocation method (what to tell pricing)
- **Shared fixed costs:** split equally across active shippers.
- **Variable costs:** charged by measured use: BigQuery bytes per shipper (job labels), API calls per key, archive bytes per prefix.

## What is not included
Looker Studio (free), engineer time, on-call paging tool (USD 0 to 20 per user if the team picks a paid one), support plan, and any managed BigQuery disaster-recovery edition (rejected in ADR 004).

## Today for comparison
The billing console shows EUR 32.78 for November and EUR 36.20 for 1 to 11 December. The always-on GKE cluster was the likely main driver; it is removed in the new design. Check the daily cost report to confirm before quoting that.
