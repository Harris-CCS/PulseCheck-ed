USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteGroups]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteGroups] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteGroups] 
(      
       @siteId TINYINT
)
RETURNS @Result TABLE (
	[type] CHAR(1),
	[name] VARCHAR(80),
	[num] INT,
	[colorcode] VARCHAR(15),
	[colorname] VARCHAR(100),
	[colorval1] VARCHAR(50),
	[colorval2] VARCHAR(50),
	[altcode] VARCHAR(7)
)
AS
BEGIN
	INSERT INTO @Result
	SELECT DISTINCT 
		c.[type],
		c.[name],
		c.[num],
		l.[pc_id] as [colorcode],
		c.[color] as [colorname],
		l.[value1] as [colorval1],
		l.[value2] as [colorval2],
		c.[altcode]
	FROM 
				  cde c
			 JOIN grp g ON c.[num] = g.[num] AND c.[site] = g.[site]
			 JOIN org o ON c.[site] = o.[svccs]
		-- Groups store color name, not code, so we have to join to the lu table using the name.
		LEFT JOIN lu_codes l ON c.[color] = l.[name] AND l.[type] = 'COLOR'
	WHERE 
			c.[grptype] IN (
				SELECT 
					c.[num]
				FROM 
						 cde c
					JOIN org o ON c.[site] = o.[svccs]
				WHERE
						o.[site] = @siteId
					AND o.[status] = 'A'
					AND c.[altcode] IN ('M','C','Q') 
					AND c.[type] = 'T'
					AND c.[status] = 'A'	
			) 
		AND g.[type] IN ('M','X','B','V') 
		AND c.[status] ='A'

	RETURN;
END; 
