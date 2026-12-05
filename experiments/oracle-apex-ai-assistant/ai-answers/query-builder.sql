-- What APEX Query Builder (local gemma3:4b) wrote for: "water used per district in the last 30 days"
-- Copied as it came, 2026-12-02. Run it as WATERLAB: ORA-00904 "MR"."CREW_ID": invalid identifier.
-- Also wrong: alias mt does not exist, reading_at should be read_at, date_trunc is PostgreSQL,
-- and summing a cumulative counter is wrong even when it runs (see 06-truth.sql).
select
    d.district_name,
    sum(mt.m3_total)
  as total_m3
  from districts d
  join meters m
    on d.district_id = m.district_id
  join meter_readings mr
    on m.meter_id = mr.meter_id
  join crews c
    on mr.crew_id = c.crew_id
  join leak_tickets lt
    on c.crew_id = lt.crew_id
  where
    mr.reading_id in (
      select
        reading_id
      from meter_readings
      where
        reading_at >= date_trunc('day', sysdate) - interval '30' day
    )
  group by
    d.district_name;
exit
