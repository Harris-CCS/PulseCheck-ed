USE [ibex_archive]
GO

/****** Object:  View [api].[share_beds_vw]    Script Date: 7/17/2017 1:19:22 PM ******/
IF EXISTS(select * FROM sys.views where name = 'QcprProcedureToProducts') BEGIN DROP VIEW QcprProcedureToProducts END
GO

/****** Object:  View [api].[share_beds_vw]    Script Date: 7/17/2017 1:19:22 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW [dbo].[QcprProcedureToProducts]
AS
SELECT        pc.SiteId, pc.Code AS ProcedureCode, pc.Name AS ProcedureName, pc.QcprProcedureId, pd.QcprProductId, pd.Code AS ProductCode, pd.Name AS ProductName, pd.DDID
FROM            ibex_archive..QcprProcedure AS pc INNER JOIN
                         ibex_archive..QcprProduct AS pd ON pd.QcprProcedureId = pc.QcprProcedureId

