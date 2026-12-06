## 1. `GetPharmacyFills`

Parameter sniffing caused SQL Server to reuse a plan compiled for pharmacy 517. The plan shows `@PharmacyID` compiled as `517` and executed as `1`, with the same `@Since` value. The seek estimated 106.79 rows and returned 98,010. The nested loops plan performed 98,010 key lookups, and the query consumed 300,411 logical reads with zero physical reads.

Deploy statement-level recompilation so the optimizer can use both current parameter values. Compatibility level 150 leaves SQL Server 2022’s Parameter Sensitive Plan optimization unavailable.

```sql
CREATE OR ALTER PROCEDURE dbo.GetPharmacyFills
    @PharmacyID int,
    @Since datetime2(0)
AS
BEGIN
    SELECT p.PrescriptionID, p.PatientRef, p.DrugCode,
           p.FilledAt, p.Qty, p.Notes
    FROM dbo.Prescriptions AS p
    WHERE p.PharmacyID = @PharmacyID
      AND p.FilledAt >= @Since
    ORDER BY p.FilledAt DESC
    OPTION (RECOMPILE);
END;
GO
```

**Verify** with actual plans and `SET STATISTICS IO, TIME ON`. Run pharmacies 517 and 1 with `@Since = '2026-11-01'` in both execution orders. Confirm each plan compiles for the current inputs, compare estimates with actual rows, and check that hospital reads and execution time improve while small-pharmacy performance and report results hold.

## 2. `GetPatientRx`

The `nvarchar(20)` parameter causes SQL Server to convert the indexed `varchar(20)` column. The plan explicitly flags `CONVERT_IMPLICIT(nvarchar(20), …PatientRef, 0)` with `ConvertIssue="Seek Plan"`. It scans `IX_Rx_PatientRef` and uses 3,582 logical reads to return one row.

Match the procedure parameter to the column and bind the application parameter as `varchar(20)`. Confirm that accepted patient references fit the column’s length and character repertoire before changing the binding.

```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx
    @PatientRef varchar(20)
AS
BEGIN
    SELECT PrescriptionID, PharmacyID, DrugCode, FilledAt, Status
    FROM dbo.Prescriptions
    WHERE PatientRef = @PatientRef;
END;
GO
```

**Verify** through the call center’s normal RPC path. For `PT-0012345`, confirm the same row, an `IX_Rx_PatientRef` seek, no column-side conversion, and substantially fewer logical reads. A key lookup can still fetch the projected columns.

## 3. `FillRx` and `CancelRx`

The deadlock graph proves the reversed lock order. SPID 52 (`FillRx`) owned the `Inventory` key in X mode and waited for the `Prescriptions` key. SPID 56 (`CancelRx`) owned that prescription key in X mode and waited for the inventory key. SQL Server chose SPID 56 as the victim.

Error 3930 shows that later calls encountered an uncommittable transaction. Error 3998 shows one remained open at batch end. Error 1205 rolls back the victim transaction, so the sequence does not establish how the later transaction became uncommittable. Both graph entries have `trancount="2"`, whose source is unexplained by the displayed code.

Use `Inventory` before `Prescriptions` in both procedures and remove the delays. The following deployment makes each call own its transaction. Run the batch calls outside any caller transaction. The entry guard makes that contract explicit, and disabling implicit transactions ensures one `BEGIN TRANSACTION` opens one level.

```sql
CREATE OR ALTER PROCEDURE dbo.FillRx
    @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT <> 0
    BEGIN
        RAISERROR ('FillRx requires a session without an active transaction.', 16, 1);
        RETURN;
    END;
    SET IMPLICIT_TRANSACTIONS OFF;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Inventory SET OnHand = OnHand - 1
        WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
        UPDATE dbo.Prescriptions SET Status = 'F'
        WHERE PrescriptionID = @PrescriptionID;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.CancelRx
    @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
AS
BEGIN
    SET NOCOUNT ON;
    IF @@TRANCOUNT <> 0
    BEGIN
        RAISERROR ('CancelRx requires a session without an active transaction.', 16, 1);
        RETURN;
    END;
    SET IMPLICIT_TRANSACTIONS OFF;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;
        UPDATE dbo.Inventory SET OnHand = OnHand + 1
        WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
        UPDATE dbo.Prescriptions SET Status = 'C'
        WHERE PrescriptionID = @PrescriptionID;
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
```

**Verify** by repeating the two-session test. Check for no new deadlock graph for this cycle, no 1205, 3930, or 3998, and `@@TRANCOUNT = 0` and `XACT_STATE() = 0` after every call. With 30 successful calls per session, inventory should return to its starting value and status should match the last committed operation. In a separate test, force the second update to fail and confirm the inventory update rolls back and the next call succeeds.