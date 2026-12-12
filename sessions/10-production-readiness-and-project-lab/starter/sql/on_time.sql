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
LEFT JOIN freight.schedules_full s ON b.schedule_id = s.schedule_id;

