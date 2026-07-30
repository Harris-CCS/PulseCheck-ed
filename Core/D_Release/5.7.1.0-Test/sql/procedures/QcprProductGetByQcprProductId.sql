USE [ibex_archive]
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'QcprProductGetByQcprProductId') DROP PROCEDURE QcprProductGetByQcprProductId;
GO


/****** Object:  StoredProcedure [dbo].[QcprProductGetByQcprProductId]    Script Date: 11/8/2018 6:35:08 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
create PROCEDURE [dbo].[QcprProductGetByQcprProductId]
	@qcprProductId bigint
AS
BEGIN
	SET NOCOUNT ON;

	SELECT [QcprProductId]
		  ,[QcprProcedureId]
		  ,[Code]
		  ,[Name]
		  ,[DDID]
		  ,[GPI]
		  ,[Form]
		  ,[FormInterface]
		  ,[Strength]
		  ,[Interface]
		  ,[ConcentrationName]
	  FROM [dbo].[QcprProduct]
	  WHERE [QcprProductId] = @qcprProductId

END
