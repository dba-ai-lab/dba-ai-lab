USE PharmaRx; SET NOCOUNT ON;
DECLARE @i int = 0;
WHILE @i < 30 BEGIN
  BEGIN TRY EXEC dbo.FillRx @PrescriptionID = 6006, @PharmacyID = 3, @DrugCode = 'MET850'; END TRY
  BEGIN CATCH IF XACT_STATE() <> 0 ROLLBACK; PRINT CONCAT('FillRx: error ', ERROR_NUMBER()); END CATCH
  SET @i += 1;
END
