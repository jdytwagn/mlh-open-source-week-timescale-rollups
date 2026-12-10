\set ON_ERROR_STOP on
SET TIME ZONE 'UTC';

DO $$
BEGIN
    IF (SELECT count(*) FROM room_temperature) <> 219 THEN
        RAISE EXCEPTION 'Expected 216 historical observations and 3 new observations';
    END IF;
    IF (SELECT count(*) FROM room_temperature_hourly) <> 21 THEN
        RAISE EXCEPTION 'Expected 7 hourly buckets per room';
    END IF;
    IF (SELECT sum(samples) FROM room_temperature_hourly
        WHERE hour = (SELECT anchor_hour FROM demonstration_clock)) IS DISTINCT FROM 3 THEN
        RAISE EXCEPTION 'The real-time bucket must include all three newly inserted rows';
    END IF;
    IF EXISTS (
        WITH raw AS (
            SELECT time_bucket(interval '1 hour', observed_at) AS hour, room,
                   count(*) AS samples, avg(temperature_c) AS avg_c,
                   min(temperature_c) AS min_c, max(temperature_c) AS max_c
            FROM room_temperature
            GROUP BY 1, 2
        ), differences AS (
            (SELECT * FROM raw EXCEPT SELECT * FROM room_temperature_hourly)
            UNION ALL
            (SELECT * FROM room_temperature_hourly EXCEPT SELECT * FROM raw)
        )
        SELECT 1 FROM differences
    ) THEN
        RAISE EXCEPTION 'At least one rollup differs from a direct GROUP BY';
    END IF;
END
$$;

SELECT (SELECT extversion FROM pg_extension WHERE extname = 'timescaledb') AS timescaledb,
       (SELECT count(*) FROM room_temperature) AS raw_rows,
       (SELECT count(*) FROM room_temperature_hourly) AS aggregated_rows,
       (SELECT sum(samples) FROM room_temperature_hourly
        WHERE hour = (SELECT anchor_hour FROM demonstration_clock)) AS live_observations,
       'Matches direct GROUP BY' AS verification;

SELECT hour, room, samples, round(avg_c, 2) AS average_c, min_c, max_c
FROM room_temperature_hourly
ORDER BY hour DESC, room;
