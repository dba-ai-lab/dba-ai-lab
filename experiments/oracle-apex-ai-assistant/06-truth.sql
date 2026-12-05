-- 06-truth.sql: the numbers to check the AI against
-- Run as WATERLAB in FREEPDB1. The window moves with sysdate (readings end yesterday 06:00).
set lines 200 pages 100 feedback off
column district_name format a18

prompt == right: usage = last reading - first reading per meter, last 30 days
select d.district_name, round(sum(u.used_m3)) as used_m3
  from (select meter_id, max(m3_total) - min(m3_total) as used_m3
          from meter_readings
         where read_at >= trunc(sysdate) - 30
         group by meter_id) u
  join meters m    on m.meter_id = u.meter_id
  join districts d on d.district_id = m.district_id
 group by d.district_name
 order by used_m3 desc;

prompt == wrong: summing a cumulative counter
select d.district_name, round(sum(r.m3_total)) as naive_sum
  from meter_readings r
  join meters m    on m.meter_id = r.meter_id
  join districts d on d.district_id = m.district_id
 where r.read_at >= sysdate - 30
 group by d.district_name
 order by 2 desc;

prompt == open or assigned leak tickets per district
select d.district_name, count(*) as open_tickets
  from leak_tickets t
  join districts d on d.district_id = t.district_id
 where t.status in ('OPEN', 'ASSIGNED')
 group by d.district_name
 order by 2 desc;
exit
