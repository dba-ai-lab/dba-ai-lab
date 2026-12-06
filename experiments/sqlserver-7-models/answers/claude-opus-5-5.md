## Complaint 1: GetPharmacyFills is slow for pharmacy 1 (parameter sniffing)

**Root cause:** The plan cache was empty, so the first call at 08:55 for pharmacy 517 compiled the plan. That plan was built for a small pharmacy: an index seek plus a Key Lookup for each row. Pharmacy 1 owns 900,000 of the 1.2M rows, and it now reuses that cached plan. Every pharmacy-1 call since 08:55 is slow because the plan never changes.

**Proof:**
- `ParameterCompiledValue=(517)` but `ParameterRuntimeValue=(1)`.
- The seek was estimated at **106.79** rows and returned **98,010**.
- The Key Lookup ran **98,010** times.
- This gave **300,411 logical reads** and 1,934 ms elapsed.
- The lookups are needed because `IX_Rx_Pharmacy_FilledAt` does not contain PatientRef, DrugCode, Qty or Notes.

**Fix:** Make the index cover the query. Then the seek-and-range-scan plan is cheap for any pharmacy, so it no longer matters which value compiled the plan. The index key order (PharmacyID, FilledAt) still satisfies `ORDER BY FilledAt DESC` with a backward scan, so no sort is added.
```sql
CREATE INDEX IX_Rx_Pharmacy_FilledAt
  ON dbo.Prescriptions (PharmacyID, FilledAt)
  INCLUDE (PatientRef, DrugCode, Qty, Notes)
  WITH (DROP_EXISTING = ON, ONLINE = ON);
GO
EXEC sp_recompile N'dbo.GetPharmacyFills';
```
If the index can't be changed, a fallback is to add `OPTION (RECOMPILE)` to the SELECT. Note that SQL Server 2022's Parameter Sensitive Plan optimization will not help here, because it needs compatibility level 160 and the database is at 150.

**Verify:** Run the procedure with `SET STATISTICS IO, TIME ON` for pharmacy 517 first, then for pharmacy 1.
- The actual plan should show no Key Lookup and no Sort.
- Logical reads for pharmacy 1 should drop to roughly the leaf pages for its rows, far below 300,411.
- Elapsed time should drop well below 1.9 s.
- Swap the call order and check the results stay the same.

## Complaint 2: GetPatientRx takes ~0.5 s for one row (implicit conversion)

**Root cause:** `@PatientRef` is `nvarchar(20)`, but `PatientRef` is `varchar(20)` with a SQL collation. Data type precedence makes SQL Server convert the **column** to nvarchar, which stops it from seeking the index.

**Proof:**
- The plan warning is `PlanAffectingConvert ConvertIssue="Seek Plan"` with `CONVERT_IMPLICIT(nvarchar(20),[...].[PatientRef],0)=[@PatientRef]`.
- The plan uses an **Index Scan** of IX_Rx_PatientRef, not a seek.
- It costs 3,582 logical reads and 300 ms CPU to return 1 row.

**Fix:** Match the parameter type to the column. The app can keep sending .NET strings; the nvarchar value is converted once when it is assigned to the parameter. Changing the app's parameter to `SqlDbType.VarChar`, size 20, is also worth doing.
```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx @PatientRef varchar(20)
AS
SET NOCOUNT ON;
SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
FROM dbo.Prescriptions
WHERE PatientRef = @PatientRef;
GO
```

**Verify:** Run `EXEC dbo.GetPatientRx @PatientRef = N'PT-0012345'` with STATISTICS IO and the actual plan. Expect:
- an **Index Seek** on IX_Rx_PatientRef plus 1 Key Lookup
- no PlanAffectingConvert warning
- single-digit logical reads and near-zero CPU

## Complaint 3: deadlock (1205), then 3930 on every later CancelRx

**Root cause, part (a):** The two procedures lock the same rows in opposite order.
- FillRx locks Inventory, then Prescriptions.
- CancelRx locks Prescriptions, then Inventory.
- The 50 ms delay between the two updates makes the overlap almost certain.

**Proof, part (a):** In the deadlock graph:
- spid 52 (FillRx, line 8) owns the X key lock on `Inventory.PK_Inventory` and waits for X on `Prescriptions.PK__Prescrip__...`.
- spid 56 (CancelRx, line 7) owns that Prescriptions key and waits for the Inventory key.
- spid 56 is the victim.

**Root cause, part (b):** The 1205 was caught by TRY/CATCH, which left the transaction **doomed** (uncommittable). The CATCH block only prints the error and never rolls back. So the doomed transaction stayed open for the rest of the loop:
- Each later CancelRx ran a nested `BEGIN TRAN`.
- Its first write failed with 3930.

**Proof, part (b):**
- There was exactly one 1205, followed by 3930 **29 times**, which is the remaining loop iterations.
- At the end of the batch came `Msg 3998: Uncommittable transaction is detected at the end of the batch`, which proves the transaction was still open.
- FillRx reported no errors because it was never the victim.

**Fix:** Use the same lock order in both procedures (Inventory first, as FillRx already does). Add XACT_ABORT, and roll back in CATCH.
```sql
CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRAN;
    UPDATE dbo.Inventory SET OnHand = OnHand + 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
    UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
  COMMIT;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  THROW;
END CATCH;
GO
CREATE OR ALTER PROCEDURE dbo.FillRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRAN;
    UPDATE dbo.Inventory SET OnHand = OnHand - 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
    UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
  COMMIT;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  THROW;
END CATCH;
GO
```
I removed the `WAITFOR` delays. If they are only there for the test, put them back between the two updates; lock order is what prevents the deadlock.

The batch caller must also roll back in its CATCH block, and should retry on 1205:
```sql
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  PRINT CONCAT('CancelRx: error ', ERROR_NUMBER(), ' ', LEFT(ERROR_MESSAGE(), 90));
END CATCH
```

**Verify:**
1. Re-run the two concurrent 30-iteration loops on prescription 4004, pharmacy 1, AMX500. Expect no 1205, no 3930 and no 3998.
2. Check `SELECT @@TRANCOUNT;` after each batch. It must be 0.
3. Query the system_health session for new `xml_deadlock_report` events after the deploy time. There should be none.
4. Check that `OnHand` for (1, 'AMX500') changed by exactly (successful cancels − successful fills).
