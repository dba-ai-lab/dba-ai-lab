# PharmaRx case: root causes, fixes and verification

## 1. GetPharmacyFills is slow for pharmacy 1 (parameter sniffing)

**Root cause.** The plan cache was empty, and pharmacy 517 ran first at 08:55. The plan was compiled for 517 and reused for pharmacy 1. It is a Nested Loops plan with an Index Seek and a Key Lookup per row. That suits about 107 rows. It does not suit 98,010 rows.

**Evidence.**
- The ParameterList shows `@PharmacyID` compiled for 517 and run with 1.
- The plan estimated 106.79 rows and returned 98,010.
- The Key Lookup ran 98,010 executions.
- The query read 300,411 pages (roughly 3 reads per lookup) and used 1,063 ms of CPU.
- The index `IX_Rx_Pharmacy_FilledAt` does not cover `PatientRef`, `DrugCode`, `Qty` or `Notes`, so the lookup is needed.
- Compatibility level 150 is kept from 2019, so SQL Server 2022's parameter-sensitive plan optimization (which needs level 160) is not available here. The evidence does not show whether anyone tried it.

**Fix.** Make the index covering. The seek then returns every column, there is no lookup, and the plan is good for any parameter value.
```sql
CREATE NONCLUSTERED INDEX IX_Rx_Pharmacy_FilledAt
ON dbo.Prescriptions (PharmacyID, FilledAt)
INCLUDE (PatientRef, DrugCode, Qty, Notes)
WITH (DROP_EXISTING = ON, ONLINE = ON);
```
The cost is a larger index and slightly slower writes. As a stopgap before the index is built, add `OPTION (RECOMPILE)` to the query.

**Verify.**
- Clear the cache, then run 517 followed by 1 (the same order as this morning).
- The plan should show an Index Seek only, with no Key Lookup.
- Logical reads for pharmacy 1 should fall far below 300,411.
- Pharmacy 517 should not get slower.

## 2. GetPatientRx takes 449 ms for one row (implicit conversion)

**Root cause.** The parameter is `nvarchar(20)` and the column `PatientRef` is `varchar(20)`. The higher data-type precedence of nvarchar means SQL Server converts the column, not the parameter. That makes the predicate non-sargable, so the index is scanned instead of seeked.

**Evidence.**
- The plan warning reads `PlanAffectingConvert ConvertIssue="Seek Plan" Expression="CONVERT_IMPLICIT(nvarchar(20),[...].[PatientRef],0)=[@PatientRef]"`.
- The plan uses an Index Scan on `IX_Rx_PatientRef`.
- The query read 3,582 pages and used 300 ms of CPU to return 1 row.
- The server collation is SQL_Latin1_General_CP1_CI_AS (a SQL collation), which supports the "Seek Plan" warning. The evidence does not show whether the database collation matches.

**Fix.** Convert the parameter once, on the parameter side.
```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx @PatientRef nvarchar(20)
AS
SET NOCOUNT ON;
DECLARE @p varchar(20) = CONVERT(varchar(20), @PatientRef);
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @p;
GO
```
The cleaner long-term fix is for the application to send `varchar` parameters (`SqlDbType.VarChar` or AnsiString). Any non-ASCII input would be converted to `?`, which is acceptable only if patient references are ASCII. The one sample, `PT-0012345`, is.

**Verify.**
- Run with STATISTICS IO and the actual plan.
- The plan should show an Index Seek, and the PlanAffectingConvert warning should be gone.
- Logical reads should drop from 3,582 to a handful.
- Elapsed time should be a few milliseconds.

## 3. Error 1205 and then 3930 in CancelRx (inverse lock order, no rollback handling)

**Root cause A (deadlock).** The two procedures lock the same two rows in opposite order.
- FillRx locks Inventory first and then Prescriptions.
- CancelRx locks Prescriptions first and then Inventory.
- The 50 ms WAITFOR between the two updates guarantees the overlap.

**Evidence.**
- spid 52 (FillRx, line 8, `UPDATE dbo.Prescriptions`) owns the X lock on the Inventory key `PK_Inventory`. It waits on the Prescriptions key owned by spid 56.
- spid 56 (CancelRx, line 7, `UPDATE dbo.Inventory`) owns the X lock on the Prescriptions key. It waits on the Inventory key.
- Both sessions were working on prescription 4004 / pharmacy 1 / AMX500.
- spid 56 (CancelRx) was chosen as the victim.
- FillRx printed no errors.

**Root cause B (3930).** After the 1205, the CancelRx loop kept executing inside a transaction that could no longer be committed.
- Neither procedure sets `XACT_ABORT ON` or has a CATCH block that rolls back.
- The caller's CATCH only prints the error.
- Every later CancelRx call failed at its first write with 3930. That happened 29 times, which is the rest of the 30-iteration loop.
- Msg 3998 at the end of the batch confirms that an uncommittable transaction was still open.
- The evidence does not show why the engine left the transaction open after the 1205.

**Fix.** Use one lock order everywhere (Inventory first), and make failures roll back and re-raise.
```sql
CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRAN;
    UPDATE dbo.Inventory SET OnHand = OnHand + 1
      WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
    WAITFOR DELAY '00:00:00.050';
    UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
  COMMIT;
END TRY
BEGIN CATCH
  IF XACT_STATE() <> 0 ROLLBACK;
  THROW;
END CATCH;
GO
CREATE OR ALTER PROCEDURE dbo.FillRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRAN;
    UPDATE dbo.Inventory SET OnHand = OnHand - 1
      WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
    WAITFOR DELAY '00:00:00.050';
    UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
  COMMIT;
END TRY
BEGIN CATCH
  IF XACT_STATE() <> 0 ROLLBACK;
  THROW;
END CATCH;
GO
```
The batch caller should also retry on error 1205 (a few attempts with a short delay) and should roll back in its own CATCH if `XACT_STATE() <> 0`. The WAITFOR DELAY lines come from the case file and should not exist in production code.

**Verify.**
- Record `OnHand` before the test.
- Rerun the same two 30-iteration loops concurrently.
- Expect no 1205 or 3930 errors and no Msg 3998.
- Query the `system_health` session for new `xml_deadlock_report` events. There should be none.
- `OnHand` should end unchanged, because 30 fills (-1 each) and 30 cancels (+1 each) cancel out.
- Run the test several times, since deadlocks are timing dependent.
