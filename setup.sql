\set ON_ERROR_STOP on
SET TIME ZONE 'UTC';
CREATE EXTENSION IF NOT EXISTS timescaledb;

CREATE TABLE demonstration_clock (anchor_hour timestamptz NOT NULL);
INSERT INTO demonstration_clock VALUES (date_trunc('hour', now()));

CREATE TABLE room_temperature (
    observed_at timestamptz NOT NULL,
    room text NOT NULL,
    temperature_c numeric(5, 2) NOT NULL
);

SELECT create_hypertable('room_temperature', by_range('observed_at'));

INSERT INTO room_temperature (observed_at, room, temperature_c)
SELECT stamp, room, round(base + 1.3 * sin(step::double precision / 11)::numeric, 2)
FROM (
    SELECT stamp, row_number() OVER (ORDER BY stamp) AS step
    FROM generate_series(
        (SELECT anchor_hour FROM demonstration_clock) - interval '6 hours',
        (SELECT anchor_hour FROM demonstration_clock) - interval '5 minutes',
        interval '5 minutes'
    ) AS sample(stamp)
) AS ticks
CROSS JOIN (VALUES ('Library', 20.7), ('Lab', 23.1), ('Workshop', 21.6)) AS rooms(room, base);

CREATE MATERIALIZED VIEW room_temperature_hourly
WITH (timescaledb.continuous, timescaledb.materialized_only = false) AS
SELECT time_bucket(interval '1 hour', observed_at) AS hour,
       room,
       count(*) AS samples,
       avg(temperature_c) AS avg_c,
       min(temperature_c) AS min_c,
       max(temperature_c) AS max_c
FROM room_temperature
GROUP BY 1, 2
WITH NO DATA;

SELECT anchor_hour, anchor_hour - interval '6 hours' AS start_hour
FROM demonstration_clock
\gset
CALL refresh_continuous_aggregate(
    'room_temperature_hourly',
    :'start_hour'::timestamptz,
    :'anchor_hour'::timestamptz
);

SELECT add_continuous_aggregate_policy(
    'room_temperature_hourly',
    start_offset => interval '7 days',
    end_offset => interval '1 hour',
    schedule_interval => interval '15 minutes'
);

-- These observations arrive after refresh. The real-time view must still include them.
INSERT INTO room_temperature
SELECT anchor_hour + interval '5 minutes', room, temperature_c
FROM demonstration_clock
CROSS JOIN (VALUES ('Lab', 23.35), ('Library', 20.15), ('Workshop', 22.42))
    AS rooms(room, temperature_c);
