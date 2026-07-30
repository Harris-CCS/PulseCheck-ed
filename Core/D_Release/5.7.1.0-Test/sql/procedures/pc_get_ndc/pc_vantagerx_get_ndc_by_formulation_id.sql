USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_ndc_by_formulation_id') DROP PROCEDURE pc_vantagerx_get_ndc_by_formulation_id;
GO

CREATE PROCEDURE dbo.pc_vantagerx_get_ndc_by_formulation_id
  @formulation_id INT = NULL
 ,@site INT = NULL
AS
BEGIN
  SELECT TOP 1 ndc
  INTO #info
  FROM ibex..frm
  WHERE multum=@formulation_id AND site=@site
  
  IF (@@ROWCOUNT = 0)
  BEGIN
    INSERT INTO #info
    SELECT TOP 1 ndc_code AS ndc
    FROM vantagerx..ndc_denorm
    WHERE main_multum_drug_code=@formulation_id
    ORDER BY gbo, obsolete_date, ndc
  END;
  
  SELECT * FROM #info
  RETURN;
END;