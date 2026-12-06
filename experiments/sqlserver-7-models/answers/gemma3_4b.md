Okay, let’s analyze the PharmaRx issue and provide a detailed response.

**Complaint 1: Pharmacy Portal Report Slow Performance**

*   **Root Cause:** The `GetPharmacyFills` procedure is performing a nested loop join against the `Prescriptions` table, and the index `IX_Rx_Pharmacy_FilledAt` is being used effectively. However, the large number of rows in the `Prescriptions` table (1,200,000) combined with the `FilledAt` column being used in the WHERE clause is causing a full table scan on the `Prescriptions` table. The actual plan shows 300411 logical reads, which is a significant amount.
*   **Evidence:** Evidence 1 demonstrates a full table scan on `Prescriptions` with 300411 logical reads. The execution time is 1934ms.
*   **T-SQL Fix:** Add a filtered index on `Prescriptions` that includes `PharmacyID` and `FilledAt`.
    ```sql
    CREATE INDEX IX_Rx_Pharmacy_FilledAt_Filtered
    ON dbo.Prescriptions (PharmacyID, FilledAt)
    WHERE FilledAt >= '2026-11-01 00:00:00';
    ```
*   **Verification:**
    1.  Run `GetPharmacyFills` with a sample `PharmacyID` and `Since` date.
    2.  Monitor the execution plan. The new filtered index should be used.
    3.  Measure the execution time. It should be significantly reduced (ideally < 500ms).
    4.  Check the number of logical reads in the execution plan. It should be much lower than 300411.

**Complaint 2: Patient Lookup Slow Performance**

*   **Root Cause:** The `GetPatientRx` procedure is performing a nested loop join against the `Prescriptions` table using the `PatientRef` column. While an index exists (`IX_Rx_PatientRef`), the query is still performing a full table scan. The warning message indicates a potential issue with implicit conversions.
*   **Evidence:** Evidence 2 shows a full table scan on `Prescriptions` with 3582 logical reads and 449ms execution time. The warning message highlights a potential conversion issue.
*   **T-SQL Fix:** Ensure the `PatientRef` column is consistently stored as a `VARCHAR(20)` and that the application sends the `PatientRef` as a `VARCHAR(20)` string.  If this is not possible, and the data is inconsistent, consider adding a computed column to the `Prescriptions` table that converts the `PatientRef` to a consistent format.
    ```sql
    ALTER TABLE dbo.Prescriptions ADD PatientRef_Clean VARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS;
    UPDATE dbo.Prescriptions SET PatientRef_Clean = LOWER(PatientRef);
    ```
*   **Verification:**
    1.  Run `GetPatientRx` with a sample `PatientRef`.
    2.  Monitor the execution plan. The index `IX_Rx_PatientRef` should be used.
    3.  Measure the execution time. It should be significantly reduced (ideally < 200ms).
    4.  Verify that the `PatientRef_Clean` column is populated correctly.

**Complaint 3: Night Batch Failures**

*   **Root Cause:** The night batch procedure `CancelRx` is experiencing deadlocks. The `WAITFOR DELAY` statement in `FillRx` is holding locks on the `Inventory` table while `CancelRx` attempts to update the same table. This creates a circular dependency, leading to the deadlocks. The error messages (1205 and 3930) confirm this.
*   **Evidence:** Evidence 3 clearly shows the deadlocked process IDs (56 and 52) and the repeated error messages. The deadlock graph confirms the circular dependency.
*   **T-SQL Fix:**  Remove the `WAITFOR DELAY` statement from the `CancelRx` procedure. This eliminates the lock contention.
    ```sql
    -- Modified CancelRx Procedure
    CREATE OR ALTER PROCEDURE dbo.CancelRx @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12)
    AS
    SET NOCOUNT ON;
    BEGIN TRAN;
      UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
    COMMIT;
    GO
    ```
*   **Verification:**
    1.  Run the night batch with the modified `CancelRx` procedure.
    2.  Monitor the execution of the batch. It should complete without errors.
    3.  Check the `Inventory` table for any inconsistencies. The `OnHand` count should be correctly updated.

**Additional Notes:**

*   **Compatibility Level:** The compatibility level of 150 is likely contributing to the performance issues. Consider upgrading to a more recent compatibility level (e.g., 160) to leverage newer SQL Server features and optimizations.
*   **RCSI:** The absence of Read Committed Snapshot Isolation (RCSI) can exacerbate concurrency issues.  Investigate enabling RCSI if possible, as it can significantly reduce deadlocks.
*   **Monitoring:** Implement robust monitoring to detect and prevent future performance issues.

This detailed response provides the root causes, evidence, T-SQL fixes, and verification steps for each complaint. It addresses the specific issues identified in the case file and offers practical solutions.