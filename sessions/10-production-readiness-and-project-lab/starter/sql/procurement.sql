CREATE OR REPLACE VIEW freight.procurement_air_delays AS
SELECT shipment_id, carrier, trade_lane, origin, destination, event_time, publish_time
FROM freight.ops_events
WHERE mode = 'AIR' AND event_type = 'DELAYED';
