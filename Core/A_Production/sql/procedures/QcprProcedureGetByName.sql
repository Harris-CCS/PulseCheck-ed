USE ibex_archive;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'QcprProcedureGetByName') DROP PROCEDURE [QcprProcedureGetByName];
GO

CREATE PROCEDURE [dbo].[QcprProcedureGetByName]
	@name varchar(250)
	,@siteId tinyint
AS
BEGIN
	SET NOCOUNT ON;

	declare @searchName varchar(250) = '%' + left(@name, 248) + '%'

	SELECT [QcprProcedureId]
		  ,[QcprImportId]
		  ,[Code]
		  ,[Name]
		  ,[Facility]
		  ,[Interface]
	  FROM [dbo].[QcprProcedure]
	  WHERE [Name] IS NOT NULL AND [Name] LIKE @searchName and [SiteId] = @siteId

END
