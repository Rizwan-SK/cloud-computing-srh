CREATE OR REPLACE VIEW freight.shipment_on_time AS
SELECT
  b.shipment_id, b.shipper_id, b.mode, b.trade_lane, b.carrier_code, b.schedule_id,
  s.planned_arrival, s.actual_arrival,
  DATETIME_DIFF(s.actual_arrival, s.planned_arrival, MINUTE) AS minutes_late,
  CASE
    WHEN s.actual_arrival IS NULL THEN NULL
    ELSE DATETIME_DIFF(s.actual_arrival, s.planned_arrival, MINUTE) <= 24 * 60
  END AS on_time
FROM freight.bookings b
LEFT JOIN freight.schedules s ON b.schedule_id = s.schedule_id;

CREATE OR REPLACE VIEW freight.exec_on_time_by_lane AS
SELECT
  shipper_id, mode, trade_lane,
  COUNT(*) AS bookings,
  COUNTIF(on_time IS NOT NULL) AS arrived,
  COUNTIF(on_time) AS on_time_n,
  ROUND(SAFE_DIVIDE(COUNTIF(on_time), COUNTIF(on_time IS NOT NULL)), 3) AS on_time_rate,
  IF(mode = 'AIR', 0.95, 0.65) AS target,
  SAFE_DIVIDE(COUNTIF(on_time), COUNTIF(on_time IS NOT NULL)) >= IF(mode = 'AIR', 0.95, 0.65) AS target_met
FROM freight.shipment_on_time
WHERE shipper_id = 'SHP05'
GROUP BY shipper_id, mode, trade_lane;
