USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_ndc_by_brand') DROP PROCEDURE pc_vantagerx_get_ndc_by_brand;
GO

CREATE PROCEDURE dbo.pc_vantagerx_get_ndc_by_brand
  @brand  VARCHAR(MAX) = NULL
 ,@site INT = NULLS
AS
BEGIN
  SELECT TOP 1 ndc
  INTO #info
  FROM ibex..frm
  WHERE brand=@brand AND site=@site
  
  IF (@@ROWCOUNT = 0)
  BEGIN
    INSERT INTO #info
    SELECT TOP 1 ndc_code AS ndc
    FROM vantagerx..ndc_denorm
    WHERE brand_description=@brand
    ORDER BY obsolete_date, ndc
  END;
  
  SELECT ndc FROM #info
  RETURN;
END;
