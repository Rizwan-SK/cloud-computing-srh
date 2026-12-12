# ADR 005: Environments, pipeline and on-call
Status: Proposed (12 Dec 2026)

## Context
Five engineers join. Nothing in production may change by hand; every change goes through a pull request and a pipeline, including Terraform. State currently lives in files in one person's Cloud Shell. Anyone must be able to handle a 3 a.m. alert.

## Decision
- **Three projects:** `dev`, `staging`, `prod` (same Terraform modules, different variable files), plus a small `tooling` project holding the state bucket and CI identity. Staging gets synthetic data only.
- **Remote state:** a GCS bucket in `tooling`, versioned, one state per environment. The GCS backend provides locking. Existing local state is migrated with `terraform init -migrate-state`.
- **Pipeline (GitHub Actions + Workload Identity Federation, no long-lived keys):** PR runs fmt, validate, plan and the isolation test. Merge applies to staging automatically; prod needs a manual approval. Branch protection requires one review.
- **No manual change:** engineers have read-only roles on prod. A break-glass role exists, is logged and alerts the team when used.
- **On-call:** every alert policy carries a runbook link in its documentation field. Runbooks live in `docs/runbooks/` (what to check, how to roll back, who to wake). A weekly rota; alerts go to the rota channel.
- **SQL and views:** in the repo, deployed by the same pipeline.

## Consequences
- Slower first change (a PR) but reviewable and repeatable.
- Staging and dev are pay-per-use, so they add little cost (see cost estimate).

## Alternatives rejected
- One project with separate datasets: a mistake in test can reach production.
- Terraform Cloud: fine, but adds a vendor for a job GCS state already does.
