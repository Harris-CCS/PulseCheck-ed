USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_get_details') DROP PROCEDURE pc_meds_get_details;
GO

CREATE PROCEDURE [dbo].[pc_meds_get_details] 
	@id int
AS
BEGIN
	SET NOCOUNT ON;

    select md.[id]
      ,md.[ibex]
      ,md.[site]
      ,md.[losecs]
      ,md.[brand_name]
      ,md.[active_name]
      ,md.[drug_route]
      ,md.[drug_form]
      ,md.[drug_strength]
      ,md.[entered_dose]
      ,md.[entered_unit]
      ,md.[drug_db_type]
      ,md.[active_id]
      ,md.[drug_id]
      ,md.[packaging_id]
      ,md.[drug_category_id]
      ,md.[type]
      ,md.[drug_form_id]
      ,md.[rxcui]
	  ,qmd.procedure_code
	  ,qmd.product_code
	  ,frm.svc as [service]
	from med_details md
	left join QCPR_med_details qmd on qmd.med_details_id = md.id
	left join frm on frm.ndc = md.packaging_id
	where md.id = @id
END;
