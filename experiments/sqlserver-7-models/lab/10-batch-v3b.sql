USE PharmaRx; SET NOCOUNT ON;
DECLARE @i int = 0;
WHILE @i < 30 BEGIN
  BEGIN TRY EXEC dbo.CancelRx_v3 @PrescriptionID = 6006, @PharmacyID = 3, @DrugCode = 'MET850'; END TRY
  BEGIN CATCH IF XACT_STATE() <> 0 ROLLBACK; PRINT CONCAT('CancelRx_v3: error ', ERROR_NUMBER()); END CATCH
  SET @i += 1;
END
