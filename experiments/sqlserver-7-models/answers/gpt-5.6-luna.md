## 1. `dbo.GetPharmacyFills`

**Root cause:** Parameter sniffing combined with non-covering index lookups. The plan was compiled for small pharmacy 517, then reused for hospital pharmacy 1.

**Evidence:**

- Compiled value: `@PharmacyID = 517`; runtime value: `1`.
- Estimated rows: `106.79`; actual rows: `98,010`.
- `98,010` clustered key lookups.
- `300,411` logical reads and 1,063 ms CPU.

**Fix:**

```sql
CREATE INDEX IX_Rx_Pharmacy_FilledAt_Covering
ON dbo.Prescriptions (PharmacyID, FilledAt)
INCLUDE (PrescriptionID, PatientRef, DrugCode, Qty, Notes);
GO

CREATE OR ALTER PROCEDURE dbo.GetPharmacyFills
    @PharmacyID int,
    @Since datetime2(0)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        p.PrescriptionID,
        p.PatientRef,
        p.DrugCode,
        p.FilledAt,
        p.Qty,
        p.Notes
    FROM dbo.Prescriptions AS p
    WHERE p.PharmacyID = @PharmacyID
      AND p.FilledAt >= @Since
    ORDER BY p.FilledAt DESC
    OPTION (RECOMPILE);
END;
GO
```

**Verification:** Execute for both a small pharmacy and pharmacy 1 with actual plans and `STATISTICS IO, TIME`. Confirm the plan is compiled for the current parameter, estimates are appropriate, the key lookup is absent, and logical reads/CPU are materially lower.

---

## 2. `dbo.GetPatientRx`

**Root cause:** Implicit conversion prevents an efficient seek. The procedure parameter is `nvarchar`, while the indexed column is `varchar`.

**Evidence:**

```text
CONVERT_IMPLICIT(nvarchar(20), Prescriptions.PatientRef, 0)
    = @PatientRef
```

The plan shows an `Index Scan`, 3,582 logical reads, and 300 ms CPU despite returning one row.

**Fix:**

```sql
CREATE OR ALTER PROCEDURE dbo.GetPatientRx
    @PatientRef varchar(20)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        PrescriptionID,
        PharmacyID,
        DrugCode,
        FilledAt,
        Status
    FROM dbo.Prescriptions
    WHERE PatientRef = @PatientRef;
END;
GO
```

**Verification:** Execute with a matching value and inspect the actual plan. Confirm an index seek on `IX_Rx_PatientRef`, no plan-affecting conversion warning, and substantially fewer logical reads.

---

## 3. `dbo.FillRx` / `dbo.CancelRx`

**Root cause:** The procedures acquire locks in opposite orders:

- `FillRx`: `Inventory` then `Prescriptions`
- `CancelRx`: `Prescriptions` then `Inventory`

**Evidence:** The deadlock graph shows:

- `FillRx` owns an `Inventory` lock and waits for `Prescriptions`.
- `CancelRx` owns a `Prescriptions` lock and waits for `Inventory`.
- The cycle produces error 1205.

The CATCH blocks only print the error and do not roll back. Error 3930 and final error 3998 prove an uncommittable transaction remained active.

**Fix:**

```sql
CREATE OR ALTER PROCEDURE dbo.FillRx
    @PrescriptionID int,
    @PharmacyID int,
    @DrugCode varchar(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRAN;

        UPDATE dbo.Prescriptions
        SET Status = 'F'
        WHERE PrescriptionID = @PrescriptionID;

        UPDATE dbo.Inventory
        SET OnHand = OnHand - 1
        WHERE PharmacyID = @PharmacyID
          AND DrugCode = @DrugCode;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.CancelRx
    @PrescriptionID int,
    @PharmacyID int,
    @DrugCode varchar(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRAN;

        UPDATE dbo.Prescriptions
        SET Status = 'C'
        WHERE PrescriptionID = @PrescriptionID;

        UPDATE dbo.Inventory
        SET OnHand = OnHand + 1
        WHERE PharmacyID = @PharmacyID
          AND DrugCode = @DrugCode;

        COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK;
        THROW;
    END CATCH;
END;
GO
```

**Verification:** Run the concurrent batch again and confirm no 1205, 3930, or 3998 errors occur. Confirm both procedures complete, transactions commit, and `@@TRANCOUNT` is zero after each call.