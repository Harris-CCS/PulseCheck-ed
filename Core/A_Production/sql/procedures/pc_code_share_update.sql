USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_code_share_update') DROP PROCEDURE pc_code_share_update;
GO

CREATE PROCEDURE dbo.pc_code_share_update
	@site        tinyint      = NULL
	,@cs_name    varchar(max) = NULL
	,@cs_site    tinyint      = NULL
AS
BEGIN
	SET NOCOUNT ON;

	MERGE INTO code_share cs
	USING (
	  SELECT @cs_site as cs_site, @cs_name as cs_name, @site as site
	) source
	ON cs.cs_name = source.cs_name and cs.site = source.site
	WHEN MATCHED THEN
	  UPDATE SET cs.cs_site = source.cs_site
	WHEN NOT MATCHED THEN
	  INSERT (site, cs_name, cs_site)
	  VALUES (source.site, source.cs_name, source.cs_site);
	RETURN;
END;