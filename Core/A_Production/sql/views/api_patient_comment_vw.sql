USE [ibex]
GO

IF EXISTS(select * FROM sys.views where name = 'patient_comment_vw') BEGIN DROP VIEW [api].[patient_comment_vw] END
GO

/****** Object:  View [api].[patient_comment_vw]    Script Date: 6/26/2017 3:19:00 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE VIEW [api].[patient_comment_vw] AS
	SELECT 
		t.ibex,
		t.site,
		t.losecs,
		t.name,
		t.trxdate,
		t.usr,
		d.init as [usrinit],
		t.status,
		t.alienkey AS [colorcode],
		lu1.[name] AS [colorname],
		lu1.[value1] AS [colorval1],
		lu1.[value2] AS [colorval2]
	FROM
				  trx t
			 JOIN [dbo].[drs] d ON t.usr = d.num
		LEFT JOIN [dbo].[lu_codes] lu1 ON t.[alienkey] = lu1.[pc_id] AND lu1.[type] = 'COLOR'
	WHERE
			t.type = 'N'
		AND t.service = 10
