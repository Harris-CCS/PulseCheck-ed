USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_allergy_picklist_admin_category_add_search') DROP PROCEDURE pc_vantagerx_allergy_picklist_admin_category_add_search;
GO

CREATE PROCEDURE dbo.pc_vantagerx_allergy_picklist_admin_category_add_search
  @limit            INT             = NULL
  ,@category        VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT TOP (@limit)
    category_description_plural AS name,
    0 AS class,
    alr_category_id AS cat
  INTO #names
  FROM vantagerx..alr_category
  WHERE category_description_plural LIKE '%' + (SELECT * FROM escape_sql(@category)) + '%' ESCAPE '\'

  INSERT INTO #names
  SELECT TOP (@limit)
    class_description AS name,
    class_id AS class,
    0 AS cat
  FROM vantagerx..alr_class
  WHERE alr_class.class_description LIKE '%' + (SELECT * FROM escape_sql(@category)) + '%' ESCAPE '\'

  SELECT DISTINCT TOP (@limit) *
  FROM #names
  ORDER BY name
  
  RETURN;
END;
