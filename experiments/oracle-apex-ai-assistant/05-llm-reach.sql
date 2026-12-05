-- 05-llm-reach.sql: can the APEX engine reach Ollama, and nothing else?
-- Run as WATERLAB in FREEPDB1 (APEX_WEB_SERVICE calls go out as the APEX engine schema, so its ACL applies).
set lines 200 pages 100 feedback off serveroutput on
declare
  l_resp clob;
begin
  apex_util.set_workspace('WATERLAB');

  -- allowed: Ollama on the host, port 11434
  l_resp := apex_web_service.make_rest_request(
              p_url         => 'http://host.docker.internal:11434/api/tags',
              p_http_method => 'GET');
  dbms_output.put_line('Ollama 11434: HTTP ' || apex_web_service.g_status_code
                       || ', models: ' || regexp_count(l_resp, '"model"'));

  -- not allowed: any other port on the same host
  begin
    l_resp := apex_web_service.make_rest_request(
                p_url         => 'http://host.docker.internal:11435/',
                p_http_method => 'GET');
    dbms_output.put_line('port 11435: reachable (the ACL is too wide)');
  exception when others then
    -- expected: ORA-24247 network access denied by access control list (ACL)
    dbms_output.put_line('port 11435: blocked -> ' || utl_http.get_detailed_sqlerrm);
  end;
end;
/
exit
