USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_current_meds_picklist_admin_add_search') DROP PROCEDURE pc_fdb_ca_current_meds_picklist_admin_add_search;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_current_meds_picklist_admin_add_search
  @site             TINYINT         = NULL
  ,@limit           INT             = 100
  ,@ndc             VARCHAR(MAX)    = NULL
  ,@med_name        VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF @med_name IS NOT NULL
  BEGIN
    SELECT DISTINCT TOP (@limit)
      brand_name
    FROM
      ibex..fdb_ca_brand_name
    WHERE
      brand_name LIKE '%' + (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\' -- '
    ORDER BY
      brand_name
  END
  
  ELSE
  BEGIN
    SELECT DISTINCT TOP (@limit)
      fii.din AS ndc
      ,bn.brand_name
    FROM
      ibex..fdb_ca_brand_name AS bn
      LEFT JOIN ibex..fdb_ca_idc_info AS fii ON fii.MEDID = bn.MEDID
    WHERE
      fii.din LIKE '%' + (SELECT * FROM escape_sql(@ndc)) + '%' ESCAPE '\' -- '
    ORDER BY
      fii.din
  END
  
  RETURN;
END;