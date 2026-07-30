USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_qcpr_get_drug') DROP PROCEDURE pc_qcpr_get_drug;
GO

CREATE PROCEDURE [dbo].[pc_qcpr_get_drug] 
	@product_code int, 
	@procedure_code int
AS
BEGIN
	SET NOCOUNT ON;

	select DDID as primary_drug_id 
	from ibex_archive.dbo.QcprProcedureToProducts 
	where ProductCode = @product_code and ProcedureCode = @procedure_code
END
