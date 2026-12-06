## 1. GetPharmacyFills: parameter sniffing on skewed data

**Root cause.** The plan was compiled at 08:55 for a small pharmacy (517, about 300 rows) and is reused for pharmacy 1 (900,000 rows). That plan is an index seek plus a key lookup per row, which is cheap for 517 and expensive for pharmacy 1. Compatibility level 150 also rules out SQL Server 2022's Parameter Sensitive Plan optimization, which needs level 160.

**Evidence.**
- `ParameterCompiledValue=(517)` against `ParameterRuntimeValue=(1)`.
- Estimated 106.79 rows, actual 98,010.
- The key lookup executed 98,010 times; at roughly 3 reads each, that accounts for the 300,411 logical reads (CPU 1063 ms, elapsed 1934 ms).
- `IX_Rx_Pharmacy_FilledAt` does not cover PatientRef, DrugCode, Qty or Notes, hence the lookup.

**Fix.** Make the index covering, so one plan is safe for every pharmacy:

```sql
CREATE INDEX IX_Rx_Pharmacy_FilledAt
ON dbo.Prescriptions (PharmacyID, FilledAt)
INCLUDE (PatientRef, DrugCode, Qty, Notes)
WITH (DROP_EXISTING = ON, ONLINE = ON);
```

- The index change invalidates the cached plan, so no separate recompile is needed.
- `ONLINE = ON` needs Enterprise or Developer edition; drop it elsewhere.
- If the wider index is unacceptable, the alternative is `OPTION (RECOMPILE)` on the SELECT.
- `sp_recompile` alone is not a fix: whichever pharmacy runs first sets the plan again.

**Verify.**
- Run `sp_recompile`, then execute for 517 and then for 1 with `SET STATISTICS IO, TIME ON` and the actual plan. Repeat in the reverse order.
- Expect a single Index Seek (backward range scan), with no Key Lookup and no Sort, in both orders.
- Logical reads for pharmacy 1 should fall far below 300,411, and the 2-second elapsed time should be gone.

## 2. GetPatientRx: implicit conversion from an nvarchar parameter

**Root cause.** The parameter is `nvarchar(20)` but the column `PatientRef` is `varchar(20)`. nvarchar has higher data type precedence, so SQL Server converts the column on every row. Under SQL collation `SQL_Latin1_General_CP1_CI_AS` that makes the predicate non-sargable, so the whole index is scanned to return one row.

**Evidence.**
- The plan warning: `PlanAffectingConvert ConvertIssue="Seek Plan" Expression="CONVERT_IMPLICIT(nvarchar(20),[PatientRef],0)=[@PatientRef]"`.
- The plan shows an **Index Scan** on `IX_Rx_PatientRef`, not a seek.
- 3,582 logical reads, 300 ms CPU and 449 ms elapsed for one row.

**Fix.** Match the parameter to the column. The .NET string is then converted once, at the parameter boundary:

```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx @PatientRef varchar(20)
AS
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @PatientRef;
GO
```

**Verify.**
- Run `EXEC dbo.GetPatientRx @PatientRef = N'PT-0012345'` with statistics and the actual plan.
- Expect an Index Seek on `IX_Rx_PatientRef` plus the key lookup, and no `PlanAffectingConvert` warning.
- Logical reads should drop from 3,582 to single digits, with the same one row returned.

## 3. Night batch: lock-order deadlock (1205), then an unhandled doomed transaction (3930)

**Root cause of 1205.** The two procedures take the same two locks in opposite order. FillRx updates Inventory then Prescriptions; CancelRx updates Prescriptions then Inventory. The 50 ms `WAITFOR` inside each transaction widens the window.

**Evidence for 1205.**
- spid 56 (CancelRx, line 7, `UPDATE dbo.Inventory`) owns X on the `Prescriptions` primary key and waits for X on `PK_Inventory`.
- spid 52 (FillRx, line 8, `UPDATE dbo.Prescriptions`) owns X on `PK_Inventory` and waits for X on the `Prescriptions` key.
- The victim is `processb98249088`, which is spid 56 (CancelRx).

**Root cause of 3930.** The 1205 was caught by a TRY/CATCH that only prints. The transaction was left open and uncommittable, and nothing rolled it back. Every later CancelRx call tried to write inside that doomed transaction.

**Evidence for 3930.**
- One 1205 followed by exactly 29 errors of 3930, which is the remaining 29 loop iterations.
- `Msg 3998: Uncommittable transaction is detected at the end of the batch`.
- So the 29 later cancels were never applied.

**Fix.** Use the same lock order in both procedures (Inventory first), remove the `WAITFOR`, and roll back on error:

```sql
CREATE OR ALTER PROCEDURE dbo.FillRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRAN;
    UPDATE dbo.Inventory SET OnHand = OnHand - 1
      WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
    UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
  COMMIT;
END TRY
BEGIN CATCH
  IF XACT_STATE() <> 0 ROLLBACK;
  THROW;
END CATCH
GO
CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRAN;
    UPDATE dbo.Inventory SET OnHand = OnHand + 1
      WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
    UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
  COMMIT;
END TRY
BEGIN CATCH
  IF XACT_STATE() <> 0 ROLLBACK;
  THROW;
END CATCH
GO
```

- The case does not say why the `WAITFOR` is there. If it is deliberate, keep it; the lock-order fix does not depend on removing it.
- The batch's own CATCH should also run `IF XACT_STATE() <> 0 ROLLBACK;` and retry the call when `ERROR_NUMBER() = 1205`, in case other code paths can still deadlock.

**Verify.**
- Rerun the two 30-iteration loops concurrently on prescription 4004, pharmacy 1, AMX500. Expect no 1205, 3930 or 3998.
- `@@TRANCOUNT` should be 0 in both sessions afterwards.
- `system_health` should show no new `xml_deadlock_report` event.
- Force an error inside one call and confirm the next call succeeds, with `XACT_STATE() = 0` in between.
- `Inventory.OnHand` for (1, 'AMX500') should have changed by exactly the number of successful cancels minus the number of successful fills.
