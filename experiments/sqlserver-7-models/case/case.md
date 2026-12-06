# Case file: PharmaRx (SQL Server 2022, migrated from SQL Server 2019)

You are a senior SQL Server DBA. Read the evidence below and answer.

## Environment
- SQL Server 2022 (16.0.4325.4) Developer Edition on Linux. Database PharmaRx, compatibility level 150 (kept from the 2019 server).
- dbo.Prescriptions: 1,200,000 rows. Pharmacy 1 (central hospital pharmacy) owns 900,000 rows; the other 999 pharmacies about 300 rows each.
- Server collation SQL_Latin1_General_CP1_CI_AS. Read committed isolation, no RCSI.

## Complaints from this morning
1. The pharmacy portal report (dbo.GetPharmacyFills) is fast for small pharmacies but takes about 2 seconds for the hospital pharmacy, every time since 08:55.
2. The call center patient lookup (dbo.GetPatientRx) returns one row but takes almost half a second.
3. The night batch runs dbo.FillRx and dbo.CancelRx at the same time. Last night one call failed with error 1205, and after that every CancelRx call failed with error 3930.

## Schema
```sql
CREATE TABLE dbo.Pharmacies (PharmacyID int PRIMARY KEY, Name varchar(60) NOT NULL, City varchar(40) NOT NULL);
CREATE TABLE dbo.Inventory (PharmacyID int NOT NULL, DrugCode varchar(12) NOT NULL, OnHand int NOT NULL,
  CONSTRAINT PK_Inventory PRIMARY KEY (PharmacyID, DrugCode));
CREATE TABLE dbo.Prescriptions (
  PrescriptionID int IDENTITY PRIMARY KEY,
  PharmacyID int NOT NULL,
  PatientRef varchar(20) NOT NULL,
  DrugCode varchar(12) NOT NULL,
  FilledAt datetime2(0) NOT NULL,
  Qty int NOT NULL,
  Status char(1) NOT NULL,          -- F filled, C cancelled, P pending
  Notes varchar(200) NULL);
GO
CREATE INDEX IX_Rx_Pharmacy_FilledAt ON dbo.Prescriptions (PharmacyID, FilledAt);
CREATE INDEX IX_Rx_PatientRef ON dbo.Prescriptions (PatientRef);
```

## Procedures
```sql
-- report used by the pharmacy portal
CREATE OR ALTER PROCEDURE dbo.GetPharmacyFills @PharmacyID int, @Since datetime2(0)
AS
SELECT p.PrescriptionID, p.PatientRef, p.DrugCode, p.FilledAt, p.Qty, p.Notes
FROM dbo.Prescriptions p
WHERE p.PharmacyID = @PharmacyID AND p.FilledAt >= @Since
ORDER BY p.FilledAt DESC;
GO
-- patient lookup used by the call center (the app sends .NET strings)
CREATE OR ALTER PROCEDURE dbo.GetPatientRx @PatientRef nvarchar(20)
AS
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @PatientRef;
GO
-- night batch: fill and cancel run at the same time
CREATE OR ALTER PROCEDURE dbo.FillRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
BEGIN TRAN;
  UPDATE dbo.Inventory SET OnHand = OnHand - 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
  WAITFOR DELAY '00:00:00.050';
  UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
COMMIT;
GO
CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
BEGIN TRAN;
  UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
  WAITFOR DELAY '00:00:00.050';
  UPDATE dbo.Inventory SET OnHand = OnHand + 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
COMMIT;
GO
```

## Evidence 1: GetPharmacyFills
Sequence: plan cache was empty. 08:55 `EXEC dbo.GetPharmacyFills @PharmacyID = 517, @Since = '2026-11-01'` ran first.
09:02 `EXEC dbo.GetPharmacyFills @PharmacyID = 1, @Since = '2026-11-01'` with SET STATISTICS IO, TIME and actual plan:
```
Table 'Prescriptions'. Scan count 1, logical reads 300411, physical reads 0, read-ahead reads 7
SQL Server Execution Times: CPU time = 1063 ms,  elapsed time = 1934 ms.
```
Actual plan (operators, estimated rows, actual rows, executions):
```
Nested Loops (Inner Join)                          est 106.79   actual 98,010   executions 1
  Index Seek  IX_Rx_Pharmacy_FilledAt              est 106.79   actual 98,010   executions 1
  Clustered Index Seek (Key Lookup) PK__Prescrip__40130812CD6EB438  est 1  actual 98,010   executions 98,010
ParameterList: @PharmacyID  ParameterCompiledValue=(517)  ParameterRuntimeValue=(1)
               @Since       ParameterCompiledValue='2026-11-01 00:00:00'  ParameterRuntimeValue='2026-11-01 00:00:00'
```

## Evidence 2: GetPatientRx
`EXEC dbo.GetPatientRx @PatientRef = N'PT-0012345'` (1 row returned):
```
Table 'Prescriptions'. Scan count 1, logical reads 3582, physical reads 0, read-ahead reads 14
SQL Server Execution Times: CPU time = 300 ms,  elapsed time = 449 ms.
Plan: Nested Loops -> Index Scan (IX_Rx_PatientRef) + Clustered Index Seek (Key Lookup)
Warning: <PlanAffectingConvert ConvertIssue="Seek Plan" Expression="CONVERT_IMPLICIT(nvarchar(20),[PharmaRx].[dbo].[Prescriptions].[PatientRef],0)=[@PatientRef]">
```

## Evidence 3: night batch output
Two sessions, each looping 30 times over the same prescription (4004, pharmacy 1, AMX500), with TRY/CATCH that only prints the error:
```
CancelRx: error 1205 Transaction (Process ID 56) was deadlocked on lock resources with another process and has ...
CancelRx: error 3930 The current transaction cannot be committed and cannot support operations that write to th...   (29 times)
Msg 3998: Uncommittable transaction is detected at the end of the batch. The transaction is rolled back.
FillRx: (no errors)
```
Deadlock graph from the system_health session:
```xml
<deadlock>
<victim-list>
<victimProcess id="processb98249088"/>
</victim-list>
<process-list>
<process id="processb98249088" taskpriority="0" logused="240" waitresource="KEY: 7:72057594045792256 (4ec75ea9e3ee)" waittime="3901" ownerId="468617" transactionname="user_transaction" lasttranstarted="2026-12-01T02:32:17.980" lockMode="X" schedulerid="1" status="suspended" spid="56" priority="0" trancount="2" lastbatchstarted="2026-12-01T02:32:17.973" lastbatchcompleted="2026-12-01T02:32:17.970" clientapp="SQLCMD" hostname="sqllab" loginname="sa" isolationlevel="read committed (2)" xactid="468617" currentdb="7" currentdbname="PharmaRx" lockTimeout="4294967295">
<executionStack>
<frame procname="PharmaRx.dbo.CancelRx" line="7" stmtstart="482" stmtend="680" sqlhandle="0x030007000b44523ef694290013b5000001000000000000000000000000000000000000000000000000000000">
UPDATE dbo.Inventory SET OnHand = OnHand + 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCod    </frame>
<frame procname="adhoc" line="4" stmtstart="164" stmtend="320" sqlhandle="0x0200000084475e3893a83b0fdc7b838ca2f73c2a65a7f1df0000000000000000000000000000000000000000">
unknown    </frame>
</executionStack>
<inputbuf>
USE PharmaRx; SET NOCOUNT ON;
DECLARE @i int = 0;
WHILE @i &lt; 30 BEGIN
  BEGIN TRY EXEC dbo.CancelRx @PrescriptionID = 4004, @PharmacyID = 1, @DrugCode = 'AMX500'; END TRY
  BEGIN CATCH PRINT CONCAT('CancelRx: error ', ERROR_NUMBER(), ' ', LEFT(ERROR_MESSAGE(), 90)); END CATCH
  SET @i += 1;
END
   </inputbuf>
</process>
<process id="processb80079468" taskpriority="0" logused="252" waitresource="KEY: 7:72057594045857792 (3a2b9e337bda)" waittime="3949" ownerId="468585" transactionname="user_transaction" lasttranstarted="2026-12-01T02:32:17.940" lockMode="X" schedulerid="1" status="suspended" spid="52" priority="0" trancount="2" lastbatchstarted="2026-12-01T02:32:17.827" lastbatchcompleted="2026-12-01T02:32:17.823" clientapp="SQLCMD" hostname="sqllab" loginname="sa" isolationlevel="read committed (2)" xactid="468585" currentdb="7" currentdbname="PharmaRx" lockTimeout="4294967295">
<executionStack>
<frame procname="PharmaRx.dbo.FillRx" line="8" stmtstart="624" stmtend="782" sqlhandle="0x03000700d21f5e3df094290013b5000001000000000000000000000000000000000000000000000000000000">
UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionI    </frame>
<frame procname="adhoc" line="4" stmtstart="164" stmtend="316" sqlhandle="0x02000000d3651a0a37a196b614007dd752adebe10dbd0ee00000000000000000000000000000000000000000">
unknown    </frame>
</executionStack>
<inputbuf>
USE PharmaRx; SET NOCOUNT ON;
DECLARE @i int = 0;
WHILE @i &lt; 30 BEGIN
  BEGIN TRY EXEC dbo.FillRx @PrescriptionID = 4004, @PharmacyID = 1, @DrugCode = 'AMX500'; END TRY
  BEGIN CATCH PRINT CONCAT('FillRx: error ', ERROR_NUMBER(), ' ', LEFT(ERROR_MESSAGE(), 90)); END CATCH
  SET @i += 1;
END
   </inputbuf>
</process>
</process-list>
<resource-list>
<keylock hobtid="72057594045792256" dbid="7" objectname="PharmaRx.dbo.Inventory" indexname="PK_Inventory" id="lockb964e0b80" mode="X">
<owner-list>
<owner id="processb80079468" mode="X"/>
</owner-list>
<waiter-list>
<waiter id="processb98249088" mode="X" requestType="wait"/>
</waiter-list>
</keylock>
<keylock hobtid="72057594045857792" dbid="7" objectname="PharmaRx.dbo.Prescriptions" indexname="PK__Prescrip__40130812CD6EB438" id="lockb964e0d80" mode="X">
<owner-list>
<owner id="processb98249088" mode="X"/>
</owner-list>
<waiter-list>
<waiter id="processb80079468" mode="X" requestType="wait"/>
</waiter-list>
</keylock>
</resource-list>
</deadlock>
```

## Your task
For each complaint: give the root cause, the exact evidence that proves it, and a T-SQL fix you would deploy (full statements).
Then say how you would verify each fix. Be precise. Do not invent facts that are not in the evidence. Keep it under 900 words. Answer in English.
