USE PharmaRx; SET NOCOUNT ON;
DECLARE @i int = 0;
WHILE @i < 30 BEGIN
  BEGIN TRY EXEC dbo.FillRx @PrescriptionID = 5005, @PharmacyID = 2, @DrugCode = 'IBU400'; END TRY
  BEGIN CATCH PRINT CONCAT('FillRx: error ', ERROR_NUMBER(), ' xact_state=', XACT_STATE(), ' trancount=', @@TRANCOUNT); END CATCH
  SET @i += 1;
END
