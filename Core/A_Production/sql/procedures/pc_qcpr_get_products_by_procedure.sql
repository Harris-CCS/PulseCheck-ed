USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_qcpr_get_products_by_procedure') DROP PROCEDURE pc_qcpr_get_products_by_procedure;
GO

CREATE PROCEDURE [dbo].[pc_qcpr_get_products_by_procedure] 
	@qcpr_procedure_code int,
	@site tinyint
AS
BEGIN
	SET NOCOUNT ON;

	SELECT procedure_code, procedure_name, product_code, product_name, primary_drug_id
	from qcpr_product 
	where site = @site and procedure_code = @qcpr_procedure_code
	order by product_name
END