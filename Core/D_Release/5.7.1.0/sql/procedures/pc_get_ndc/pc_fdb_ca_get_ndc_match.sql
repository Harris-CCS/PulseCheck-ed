USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_ndc_match') DROP PROCEDURE pc_fdb_ca_get_ndc_match;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_get_ndc_match
	@ndcs          VARCHAR(MAX) = NULL
	,@no_obsoletes VARCHAR(MAX) = NULL
AS
BEGIN
	SET NOCOUNT ON;

	SELECT * INTO #din_list FROM split(@ndcs, ',') 

	SELECT
		base_din,
		din as entered_din
	INTO #base_din_list
	FROM ibex..fdb_ca_idc_info
	WHERE din IN ( SELECT id from #din_list )

	SELECT
		din AS ndc_skip,
		entered_din AS ndc_code,
		days_obsolete,
		CASE WHEN days_obsolete > 0
			THEN 'Y'
			ELSE 'N'
		END AS obsolete
	INTO #main_info
  FROM #base_din_list
	LEFT JOIN ibex..fdb_ca_idc_info ON fdb_ca_idc_info.base_din = #base_din_list.base_din
	ORDER BY din, days_obsolete
	
	SELECT *
	FROM #main_info
	WHERE obsolete = 'N' OR obsolete <> @no_obsoletes
		 OR ndc_code = ndc_skip	

	RETURN;
END;