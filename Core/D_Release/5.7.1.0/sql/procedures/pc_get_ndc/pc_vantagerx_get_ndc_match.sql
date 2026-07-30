USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_ndc_match') DROP PROCEDURE pc_vantagerx_get_ndc_match;
GO

CREATE PROCEDURE dbo.pc_vantagerx_get_ndc_match
	@ndcs          VARCHAR(MAX) = NULL
	,@no_obsoletes VARCHAR(MAX) = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT * INTO #ndc_list FROM split(@ndcs, ',') 

  SELECT
	  base_ndc,
		ndc As entered_ndc
  INTO #base_ndc_list
  FROM ibex..vantagerx_ndc_info
  WHERE ndc IN ( SELECT id from #ndc_list )

  SELECT
		ndc AS ndc_skip,
    entered_ndc AS ndc_code,
		days_obsolete,
		CASE WHEN days_obsolete > 0
			THEN 'Y'
			ELSE 'N'
		END AS obsolete
  INTO #main_info
	FROM #base_ndc_list
	LEFT JOIN ibex..vantagerx_ndc_info on vantagerx_ndc_info.base_ndc = #base_ndc_list.base_ndc
	ORDER BY ndc, days_obsolete

  SELECT *
  FROM #main_info
  WHERE obsolete = 'N' OR obsolete <> @no_obsoletes
     OR ndc_code = ndc_skip
	
  RETURN;
END;