USE [ibex_archive]
GO

/****** Object:  StoredProcedure [dbo].[QcprProductGetByQcprProcedureId]    Script Date: 1/22/2019 2:46:38 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
CREATE PROCEDURE [dbo].[QcprProductGetByQcprProcedureId]
	@qcprProcedureId varchar(250)
AS
BEGIN
	SET NOCOUNT ON;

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
	  FROM [dbo].[QcprProduct] qprod
	  inner join [dbo].[QcprProcedure] qproc on qproc.[QcprProcedureId] = qprod.[QcprProcedureId]
	  WHERE qproc.QcprProcedureId = @qcprProcedureId

END
