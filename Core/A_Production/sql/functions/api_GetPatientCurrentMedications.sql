USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientCurrentMedications]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientCurrentMedications] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientCurrentMedications] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	num INT,
	siteId TINYINT,
	ibex CHAR(14),
	name VARCHAR(255),
	dose VARCHAR(20),
	unitcode VARCHAR(20),
	unitname CHAR(40),
	routecode VARCHAR(20),
	routename CHAR(40),
	schedulecode VARCHAR(40),
	schedulename CHAR(40),
	lasttaken VARCHAR(20),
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
		a.[dose],
		a.[unit],
		ISNULL(i1.[name], a.[unit]) AS [unitname],
		a.[route],
		ISNULL(i2.[name], a.[route]) AS [routename],
		a.[sched],
		ISNULL(i3.[name], a.[sched]) AS [schedname],
		a.[taken],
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

		LEFT JOIN [dbo].[idx] i1 ON a.[unit]  = i1.[id] AND i1.[status] = 'A' AND i1.[type] = 'BE' AND i1.[site] = o.[medunitcs]
		LEFT JOIN [dbo].[idx] i2 ON a.[route] = i2.[id] AND i2.[status] = 'A' AND i2.[type] = 'AC' AND i2.[site] = o.[medroutecs]
		LEFT JOIN [dbo].[idx] i3 ON a.[sched] = i3.[id] AND i3.[status] = 'A' AND i3.[type] = 'BS' AND i3.[site] = o.[medschdcs]
	WHERE
			a.[site] = @siteId
		AND a.[ibex] = @ibex
		AND a.[type] = 'M'
    
	RETURN;
END; 