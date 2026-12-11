CREATE OR REPLACE VIEW freight.ops_events AS
WITH unioned AS (
  SELECT publish_time, data FROM freight.air_events_raw
  UNION ALL
  SELECT publish_time, data FROM freight.ocean_events_raw
),
parsed AS (
  SELECT
    publish_time,
    JSON_VALUE(data, '$.event_id') AS event_id,
    JSON_VALUE(data, '$.shipment_id') AS shipment_id,
    JSON_VALUE(data, '$.shipper_id') AS shipper_id,
    JSON_VALUE(data, '$.mode') AS mode,
    JSON_VALUE(data, '$.event_type') AS event_type,
    JSON_VALUE(data, '$.carrier') AS carrier,
    JSON_VALUE(data, '$.trade_lane') AS trade_lane,
    JSON_VALUE(data, '$.origin') AS origin,
    JSON_VALUE(data, '$.destination') AS destination,
    JSON_VALUE(data, '$.location') AS location,
    SAFE.TIMESTAMP(JSON_VALUE(data, '$.event_time')) AS event_time
  FROM unioned
)
SELECT *, TIMESTAMP_DIFF(publish_time, event_time, SECOND) AS ingest_lag_s
FROM parsed
WHERE shipper_id = 'SHP05'
QUALIFY ROW_NUMBER() OVER (PARTITION BY event_id ORDER BY publish_time) = 1;
