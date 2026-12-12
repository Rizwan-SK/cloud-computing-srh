-- Proof of concept for ADR 007: benchmark with a suppression rule.
-- Reads the existing shipment_on_time view (all shippers). Run in BigQuery; views work in sandbox.
CREATE OR REPLACE VIEW freight.benchmark_internal AS
WITH per_shipper AS (
  SELECT trade_lane, carrier_code, shipper_id,
         COUNTIF(on_time IS NOT NULL) AS scored,
         COUNTIF(on_time) AS on_time_n
  FROM freight.shipment_on_time
  GROUP BY 1, 2, 3
),
agg AS (
  SELECT trade_lane, carrier_code,
         COUNT(DISTINCT shipper_id) AS shippers,
         SUM(scored) AS scored,
         SUM(on_time_n) AS on_time_n,
         SAFE_DIVIDE(MAX(scored), SUM(scored)) AS top_share
  FROM per_shipper
  WHERE scored > 0
  GROUP BY 1, 2
)
SELECT trade_lane, carrier_code, shippers, scored, on_time_n, top_share,
       (shippers >= 5 AND scored >= 30 AND top_share <= 0.5) AS safe_to_show
FROM agg;

-- Public face: no shipper_id, no counts when suppressed.
CREATE OR REPLACE VIEW freight.benchmark_public AS
SELECT trade_lane, carrier_code,
       IF(safe_to_show, 'SHOWN', 'SUPPRESSED') AS status,
       IF(safe_to_show, ROUND(SAFE_DIVIDE(on_time_n, scored), 3), NULL) AS market_on_time_rate,
       IF(safe_to_show, scored, NULL) AS shipments
FROM freight.benchmark_internal;
