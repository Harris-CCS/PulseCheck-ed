USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_QCPR_combo_med') DROP PROCEDURE pc_QCPR_combo_med;
GO

create PROCEDURE [dbo].[pc_QCPR_combo_med] 
	@cde_num int, 
	@qcpr_product_code varchar(10) = null,
	@qcpr_procedure_code varchar(10) = null
AS
BEGIN
	MERGE QCPR_combo_med as target
	USING (select @cde_num, @qcpr_product_code, @qcpr_procedure_code) as source (cde_num, qcpr_product_code, qcpr_procedure_code)
	ON source.cde_num = target.cde_num
	WHEN MATCHED THEN
		update set target.QCPR_product_code = source.qcpr_product_code, target.QCPR_procedure_code = source.qcpr_procedure_code
	WHEN NOT MATCHED THEN
		insert(cde_num, qcpr_product_code, qcpr_procedure_code)
		Values(source.cde_num, source.qcpr_product_code, source.qcpr_procedure_code)
	;
END