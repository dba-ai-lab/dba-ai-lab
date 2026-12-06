USE PharmaRx;
GO
-- V1: same lock order (Inventory first) + XACT_ABORT + rollback in CATCH  (Claude models, gpt-6.2-sol; WAITFOR kept for the test)
CREATE OR ALTER PROCEDURE dbo.FillRx_v1 @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12) AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY BEGIN TRAN;
  UPDATE dbo.Inventory SET OnHand = OnHand - 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
  WAITFOR DELAY '00:00:00.050';
  UPDATE dbo.Prescriptions SET Status = 'F' WHERE PrescriptionID = @PrescriptionID;
COMMIT; END TRY
BEGIN CATCH IF XACT_STATE() <> 0 ROLLBACK; THROW; END CATCH
GO
CREATE OR ALTER PROCEDURE dbo.CancelRx_v1 @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12) AS
SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRY BEGIN TRAN;
  UPDATE dbo.Inventory SET OnHand = OnHand + 1 WHERE PharmacyID = @PharmacyID AND DrugCode = @DrugCode;
  WAITFOR DELAY '00:00:00.050';
  UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
COMMIT; END TRY
BEGIN CATCH IF XACT_STATE() <> 0 ROLLBACK; THROW; END CATCH
GO
-- V3: gemma3:4b suggestion: CancelRx without the Inventory update
CREATE OR ALTER PROCEDURE dbo.CancelRx_v3 @PrescriptionID int, @PharmacyID int, @DrugCode varchar(12) AS
SET NOCOUNT ON;
BEGIN TRAN;
  UPDATE dbo.Prescriptions SET Status = 'C' WHERE PrescriptionID = @PrescriptionID;
COMMIT;
GO
