USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientLateResults]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientLateResults] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientLateResults] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	   losecs INT,
	   alienkey VARCHAR(20),
	   ordname VARCHAR(80),
	   svcname VARCHAR(80),
	   dteorder CHAR(12),
	   [timeout] INT,
	   usrorder INT,
	   usrorderinit CHAR(4),
	   ordernumber INT
) 
AS
BEGIN  
	INSERT INTO @Result
	SELECT 
		o.[losecs],
		o.[alienkey],
		o.[name] AS [ordname],
		s.[name] AS [svcname],
		o.[dteorder],
		s.[timeout],
		o.[usrorder],
		d.[init] AS [usrorderinit],
		o.[order_number]
	FROM 
			 ord_info o 
		JOIN pat p ON o.[site] = p.[site] AND o.[ibex] = p.[ibex]
		JOIN org og ON o.[site] = og.[site]
		JOIN svc s ON o.alienkey = s.code AND s.[site] = og.svccs
		LEFT JOIN drs d ON o.[usrorder] = d.[num]
	WHERE
			o.[site] = @siteId
		AND o.[ibex] = @ibex
		AND p.[ord29] = 'Y'
		AND o.dtedone IS NULL 
		AND o.[status] NOT IN (40, 50, 52)
		AND ISNULL(s.[timeout], 0) > 0
		AND [dbo].[fnTimeDiffMinutes](o.[dteorder]) > s.[timeout]
		AND og.[site] = @siteId

       RETURN;
END; 