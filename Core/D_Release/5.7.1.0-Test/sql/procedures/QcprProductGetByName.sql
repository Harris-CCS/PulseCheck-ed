USE ibex_archive;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'QcprProductGetByName') DROP PROCEDURE QcprProductGetByName;
GO

CREATE PROCEDURE [dbo].[QcprProductGetByName]
	@name varchar(250)
	,@site tinyint
AS
BEGIN
	SET NOCOUNT ON;

	declare @searchName varchar(250) = '%' + left(@name, 248) + '%'

	SELECT qprod.[QcprProductId]
		  ,qprod.[QcprProcedureId]
		  ,qprod.[Code]
		  ,qprod.[Name]
		  ,qprod.[DDID]
		  ,qprod.[GPI]
		  ,qprod.[Form]
		  ,qprod.[FormInterface]
		  ,qprod.[Strength]
		  ,qprod.[Interface]
		  ,qprod.[ConcentrationName]
		  ,qproc.[SiteId]
		  ,qproc.[Name] as [ProcedureName]
	  FROM [dbo].[QcprProduct] qprod
	  inner join [dbo].QcprProcedure qproc on qproc.QcprProcedureId = qprod.QcprProcedureId
	  WHERE qprod.[Name] IS NOT NULL AND qprod.[Name] LIKE @searchName and qproc.[SiteId] = @site

END
