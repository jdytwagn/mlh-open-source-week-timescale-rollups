# Real-time hourly room temperature rollups

This MLH Open Source Week project uses a local, self-hosted TimescaleDB database. It loads
deterministic synthetic temperature readings for three rooms into a hypertable, then
materializes hourly count, average, minimum, and maximum values with a continuous
aggregate. A 15-minute policy refreshes historical buckets. Real-time aggregation also
returns readings inserted after the manual refresh and before the current hour ends.

In an empty PostgreSQL database with TimescaleDB installed, run:

```bash
psql -X -f setup.sql
psql -X -f verify.sql
```

The verification checks 219 raw observations and 21 per-room hourly rows, compares every
rollup with a direct aggregation, and checks that the three unmaterialized observations are
visible. A GitHub Copilot review pointed out a clock-hour boundary issue in the test.
The setup now stores its anchor hour so that validation uses the same timestamp even
if it runs in a different clock hour.
