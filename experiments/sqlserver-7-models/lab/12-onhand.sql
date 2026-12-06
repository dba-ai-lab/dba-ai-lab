set nocount on;
select OnHand from PharmaRx.dbo.Inventory where PharmacyID = 3 and DrugCode = 'MET850';
