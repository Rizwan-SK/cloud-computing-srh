# ADR 007: Market benchmark and when it is safe to show
Status: Proposed (12 Dec 2026)

## Context
Each shipper may compare its carriers with the average across all shippers on the same lanes, but must learn nothing about any other shipper. A lane with one or two shippers can reveal them.

## Decision
- Compute daily in a restricted dataset (`benchmark_internal`) that no shipper can read, per (trade lane, carrier).
- Publish to `benchmark_public` (no `shipper_id` column) only when **all** hold:
  - at least **5 distinct shippers** on that lane and carrier;
  - at least **30 scored shipments**;
  - no single shipper contributes more than **50%** of the shipments.
  Otherwise the row shows `SUPPRESSED` with no number.
- Shippers see their own rate next to the public value through their authorized view.
- Proof of concept: `sql/poc_benchmark.sql`, run on today's bookings: of 42 lane-and-carrier rows, 2 are shown (Transatlantic NWL and ORS) and 40 are suppressed, by the shipper count, the 30-shipment minimum or the 50% dominance rule.

## Consequences
- With the shippers we have today, only 2 of 42 rows can be shown. The feature goes live as shippers onboard; early on many lanes will show "not enough data".
- Differencing risk: a published average that changes when one shipper joins or leaves could be traced. The 5-shipper and 50% rules reduce this; a future step is to hold the figure steady for 30 days after membership changes.

## Alternatives rejected
- Differential privacy: stronger guarantees, but heavy and unneeded for a first version.
- Showing small-lane benchmarks with a warning: the warning does not protect the other shipper.
