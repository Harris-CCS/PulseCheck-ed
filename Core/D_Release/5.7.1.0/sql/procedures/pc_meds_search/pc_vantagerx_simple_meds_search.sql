USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_simple_meds_search') DROP PROCEDURE pc_vantagerx_simple_meds_search;
GO

CREATE PROCEDURE dbo.pc_vantagerx_simple_meds_search
  @limit          INT             = NULL
  ,@med_name      VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT
    DISTINCT TOP (@limit) brand_description AS name,
    ( CHARINDEX(@med_name, brand_description) - 1000 ) % 1000 AS ct
  FROM
    vantagerx..ndc_denorm
  WHERE
    brand_description LIKE '%' + (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\' -- '
  ORDER BY
    ct
    ,name;

  RETURN;
END;
