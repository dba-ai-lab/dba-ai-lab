-- Run ADDM for two snapshots, then list its findings and recommended actions (task name and snapshot ids are from my run).

declare
  l_task varchar2(64) := 'ADDM_INCIDENT_128_129';
begin
  begin dbms_addm.delete(l_task); exception when others then null; end;
  dbms_addm.analyze_db(l_task, 128, 129);
end;
/

select f.finding_id id,
       round(f.impact / 1e6) impact_s,
       round(100 * f.impact / sum(f.impact) over (), 1) pct_of_findings,
       substr(f.message, 1, 90) finding
  from dba_advisor_findings f
 where f.task_name = 'ADDM_INCIDENT_128_129'
   and f.type = 'PROBLEM'
 order by f.impact desc;

select f.finding_id id,
       substr(f.message, 1, 45) finding,
       substr(a.message, 1, 110) recommended_action
  from dba_advisor_findings f
  join dba_advisor_recommendations r
    on r.task_name = f.task_name and r.finding_id = f.finding_id
  join dba_advisor_actions a
    on a.task_name = r.task_name and a.rec_id = r.rec_id
 where f.task_name = 'ADDM_INCIDENT_128_129'
 order by f.impact desc, r.rank
 fetch first 12 rows only;
