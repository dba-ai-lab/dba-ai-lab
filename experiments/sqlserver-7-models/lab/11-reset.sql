set nocount on;
update PharmaRx.dbo.Inventory set OnHand = 500 where PharmacyID = 3 and DrugCode = 'MET850';
