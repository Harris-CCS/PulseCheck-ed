-- Checkout #5

USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_current_meds_picklist_admin_add_search') DROP PROCEDURE pc_vantagerx_current_meds_picklist_admin_add_search;
GO

CREATE PROCEDURE dbo.pc_vantagerx_current_meds_picklist_admin_add_search
  @site             TINYINT         = NULL
  ,@limit           INT             = 100
  ,@ndc             VARCHAR(MAX)    = NULL
  ,@med_name        VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF  @med_name IS NOT NULL
  BEGIN
    SELECT DISTINCT TOP (@limit)
      brand_description AS brand_name
    FROM
      vantagerx..ndc_denorm
    WHERE
      brand_description LIKE '%' + (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\' -- '
    ORDER BY
      brand_name
  END
  ELSE
  BEGIN
    SELECT DISTINCT TOP (@limit)
      ndc_code AS ndc
      ,brand_description AS brand_name
    FROM
      vantagerx..ndc_denorm
    WHERE
      ndc_code LIKE '%' + (SELECT * FROM escape_sql(@ndc)) + '%' ESCAPE '\' -- '
    ORDER BY
      ndc
  END
  
  RETURN;
END;