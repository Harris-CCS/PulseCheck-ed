USE [ibex]
GO

/****** Object:  View [api].[locked_users_vw]    Script Date: 7/31/2017 5:13:43 PM ******/
IF EXISTS(select * FROM sys.views where name = 'locked_users_vw') BEGIN DROP VIEW [api].[locked_users_vw] END
GO

/****** Object:  View [api].[locked_users_vw]    Script Date: 7/31/2017 5:13:43 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE VIEW [api].[locked_users_vw] AS
	SELECT
		d.[num],
		d.[site] as [siteid],
		d.[type],
		d.[init],
		d.[last],
		d.[first]
	FROM
			 [dbo].[drs] d
		JOIN [dbo].[org] o ON d.[site] = o.[site] AND o.[status] = 'A'
	WHERE
			d.[status] = 'A'
		AND d.[ctr] >= o.[retry]



