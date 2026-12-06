SET NOCOUNT ON;
SELECT TOP (1) CAST(event_data AS xml).query('(event/data[@name="xml_report"]/value/deadlock)[1]')
FROM sys.fn_xe_file_target_read_file('system_health*.xel', NULL, NULL, NULL)
WHERE object_name = 'xml_deadlock_report'
ORDER BY CAST(event_data AS xml).value('(event/@timestamp)[1]', 'datetime2') DESC;
