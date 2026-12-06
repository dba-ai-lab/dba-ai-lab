# PharmaRx: root causes, fixes, and verification

## 1. Pharmacy portal report (GetPharmacyFills), hospital pharmacy slow

**Root cause: parameter sniffing.** The plan was compiled for `@PharmacyID = 517` (about 300 rows per pharmacy) and reused for pharmacy 1 (about 900,000 rows). The compiled estimate was 106.79 rows, but the runtime returned 98,010. The optimizer chose an index seek plus a key lookup per row, which is cheap for small pharmacies and expensive here. The index `IX_Rx_Pharmacy_FilledAt` holds only `(PharmacyID, FilledAt)`, so `PatientRef`, `DrugCode`, `Qty` and `Notes` each require a lookup.

**Evidence:**
- `ParameterCompiledValue=(517)` versus `ParameterRuntimeValue=(1)`.
- Key Lookup: estimated 1 row, actual 98,010 rows, 98,010 executions.
- `logical reads 300411`, `elapsed time = 1934 ms`.
- The plan cache was empty and the first call at 08:55 was for pharmacy 517, which matches "every time since 08:55".

**Fix:**
```sql
CREATE NONCLUSTERED INDEX IX_Rx_Pharmacy_FilledAt ON dbo.Prescriptions (PharmacyID, FilledAt)
  INCLUDE (PatientRef, DrugCode, Qty, Notes)
  WITH (DROP_EXISTING = ON, ONLINE = ON);
GO
CREATE OR ALTER PROCEDURE dbo.GetPharmacyFills @PharmacyID int, @Since datetime2(0)
AS
SELECT p.PrescriptionID, p.PatientRef, p.DrugCode, p.FilledAt, p.Qty, p.Notes
FROM dbo.Prescriptions p
WHERE p.PharmacyID = @PharmacyID AND p.FilledAt >= @Since
ORDER BY p.FilledAt DESC
OPTION (RECOMPILE);
GO
```
The covering index removes the key lookups. `OPTION (RECOMPILE)` stops the 517 plan from being reused for pharmacy 1. The compile cost is small for a portal report.

**Verification:** Run `SET STATISTICS IO, TIME ON` and capture actual plans for `@PharmacyID = 1` and `517`. Expect no Key Lookup operator, and logical reads for pharmacy 1 far below 300,411. Confirm the new index is used in the plan.

## 2. Call center lookup (GetPatientRx), about 450 ms for one row

**Root cause: implicit conversion on the column.** The procedure parameter is `nvarchar(20)`, but `PatientRef` is `varchar(20)`. Because `nvarchar` has higher precedence, SQL Server converts the column (`CONVERT_IMPLICIT(nvarchar(20), PatientRef)`). The predicate is no longer SARGable, so `IX_Rx_PatientRef` is scanned instead of sought.

**Evidence:**
- The plan shows `Index Scan (IX_Rx_PatientRef)` for a one-row result.
- Warning: `PlanAffectingConvert ConvertIssue="Seek Plan"` on `CONVERT_IMPLICIT(nvarchar(20),[PatientRef],0)`.
- `logical reads 3582`, `CPU time = 300 ms`, `elapsed time = 449 ms`.

**Fix:**
```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx @PatientRef varchar(20)
AS
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @PatientRef;
GO
```
The app's `nvarchar` value is now converted on the parameter side, not the column. The sample value `PT-0012345` is ASCII, so nothing is lost. If any patient references can contain non-ASCII characters, validate them before deploying.

**Verification:** Run `EXEC dbo.GetPatientRx @PatientRef = N'PT-0012345'` with `STATISTICS IO`. Expect an Index Seek on `IX_Rx_PatientRef` with a key lookup, and logical reads far below 3582. Check the actual plan XML for the absence of `PlanAffectingConvert` and `CONVERT_IMPLICIT`.

## 3. Night batch: error 1205, then error 3930 on every CancelRx

**Root cause: opposite lock order.** `FillRx` updates `Inventory` then `Prescriptions`, with a 50 ms `WAITFOR` holding X locks in between. `CancelRx` updates `Prescriptions` then `Inventory`. The deadlock graph confirms the cycle:
- spid 52 (FillRx) owns the X key on `PK_Inventory` and waits for the `Prescriptions` key.
- spid 56 (CancelRx) owns the `Prescriptions` key and waits for the `Inventory` key.
- SQL Server chose spid 56 as the victim, which matches the first `CancelRx: error 1205`.

**Why 3930 repeats:** Neither procedure uses `SET XACT_ABORT ON` or error handling. Both deadlock processes report `trancount="2"`, yet the batch has no explicit `BEGIN TRAN`. The evidence does not show where the extra open transaction comes from, but it means the session was not clean. After the victim error, the session's transaction stayed uncommittable, so each later `CancelRx` failed at `COMMIT` with 3930 (29 times), and the batch ended with 3998.

**Fix:** Use one lock order, `Inventory` then `Prescriptions`, in both procedures. Add `XACT_ABORT ON`, roll back in `CATCH`, and retry only on 1205. Remove the test `WAITFOR` from inside the transaction.
```sql
CREATE OR ALTER PROCEDURE dbo.FillRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @try int = 0;
WHILE 1 = 1
BEGIN
  BEGIN TRY
    BEGIN TRAN;
      UPDATE dbo.Inventory SET OnHand = OnHand - 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
      UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
    COMMIT;
    RETURN 0;
  END TRY
  BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 1205 AND @try < 3 BEGIN SET @try += 1; CONTINUE; END
    THROW;
  END CATCH
END
GO
CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @try int = 0;
WHILE 1 = 1
BEGIN
  BEGIN TRY
    BEGIN TRAN;
      UPDATE dbo.Inventory SET OnHand = OnHand + 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
      UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
    COMMIT;
    RETURN 0;
  END TRY
  BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 1205 AND @try < 3 BEGIN SET @try += 1; CONTINUE; END
    THROW;
  END CATCH
END
GO
```

**Verification:**
- Rerun the same two-session reproduction (30 loops on prescription 4004, pharmacy 1, AMX500). Expect no 3930 or 3998 messages, and no 1205 that is not retried successfully.
- Check `@@TRANCOUNT` is 0 after each call and at batch end.
- Compare `OnHand` before and after: equal fills and cancels should net to zero.
- Confirm no new `xml_deadlock_report` events appear in `system_health`.
- Also find and close the source of the leftover open transaction (trancount 2), since the evidence does not show it.
