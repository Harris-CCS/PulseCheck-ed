USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientAllergies]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientAllergies] END
GO
-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientAllergies] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	num INT,
	siteId TINYINT,
	ibex CHAR(14),
	name VARCHAR(255),
	reactioncode VARCHAR(80),
	reactionname VARCHAR(80),
	severitycode VARCHAR(80),
	severityname VARCHAR(80),
	sourcecode VARCHAR(80),
	sourcename VARCHAR(80),
	comment VARCHAR(255),
	[status] CHAR(1),
	actionstatus CHAR(1),
	[user] INT,
	userinit CHAR(4),
	[userchg] INT,
	userchginit CHAR(4),
	[dateadd] CHAR(12),
	[datechg] CHAR(12)
) 
AS
BEGIN  
	INSERT INTO @Result
	SELECT
		a.[num],
		a.[site],
		a.[ibex],
		a.[name],
		a.[reaction],
		ISNULL(i1.[misc2], a.[reaction]) AS [reactionname],
		a.[severity],
		ISNULL(i2.[misc2], a.[severity]) AS [severityname],
		a.[source],
		ISNULL(i3.[misc2], a.[source]) AS [sourcename],
		a.[cmt],
		a.[status],
		a.[actionstatus],
		a.[usr],
		d1.[init] AS [usrinit],
		a.[usrchg],
		d2.[init] AS [usrchginit],
		a.[dateadd],
		a.[datechg]
	FROM
				  [dbo].[alg] a
			 JOIN [dbo].[org] o ON a.[site] = o.[site]

		LEFT JOIN [dbo].[drs] d1 ON a.[usr] = d1.[num] AND a.[site] = d1.[site]
		LEFT JOIN [dbo].[drs] d2 ON a.[usrchg] = d2.[num] AND a.[site] = d2.[site]

		LEFT JOIN [dbo].[idx] i1 ON a.[reaction] = i1.[id] AND i1.[status] = 'A' AND i1.[type] = 'LQ' AND i1.[site] = o.[algreactioncs]
		LEFT JOIN [dbo].[idx] i2 ON a.[severity] = i2.[id] AND i2.[status] = 'A' AND i2.[type] = 'LR' AND i2.[site] = o.[algseveritycs]
		LEFT JOIN [dbo].[idx] i3 ON a.[source]   = i3.[id] AND i3.[status] = 'A' AND i3.[type] = 'LS' AND i3.[site] = o.[algsourcecs]
	WHERE
			a.[site] = @siteId
		AND a.[ibex] = @ibex
		AND a.[type] = 'A'
    
	RETURN;
END; 