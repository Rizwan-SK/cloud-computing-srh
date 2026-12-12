CREATE OR REPLACE VIEW freight.exec_on_time_by_lane AS
SELECT
  shipper_id, mode, trade_lane,
  COUNT(*) AS bookings,
  COUNTIF(on_time IS NOT NULL) AS scored,
  COUNTIF(on_time IS NULL) AS unscored,
  COUNTIF(on_time) AS on_time_n,
  ROUND(SAFE_DIVIDE(COUNTIF(on_time), COUNTIF(on_time IS NOT NULL)), 3) AS on_time_rate,
  ROUND(SAFE_DIVIDE(COUNTIF(on_time), COUNT(*)), 3) AS worst_case_rate,
  ROUND(SAFE_DIVIDE(COUNTIF(on_time) + COUNTIF(on_time IS NULL), COUNT(*)), 3) AS best_case_rate,
  IF(mode = 'AIR', 0.95, 0.65) AS target,
  CASE
    WHEN SAFE_DIVIDE(COUNTIF(on_time), COUNT(*)) >= IF(mode = 'AIR', 0.95, 0.65) THEN 'MET'
    WHEN SAFE_DIVIDE(COUNTIF(on_time) + COUNTIF(on_time IS NULL), COUNT(*)) < IF(mode = 'AIR', 0.95, 0.65) THEN 'MISSED'
    ELSE 'UNDETERMINED'
  END AS target_status
FROM freight.shipment_on_time
WHERE shipper_id = 'SHP05'
GROUP BY shipper_id, mode, trade_lane;
