USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSitePathways]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSitePathways] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSitePathways] 
(      
       @siteId TINYINT,
	   @pathwayNum INT = NULL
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
	IF (@pathwayNum = 0)
		SET @pathwayNum = NULL;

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
		-- Groups store color name, not code, so we have to join to the lu table using the name.
		LEFT JOIN lu_codes l ON c.[color] = l.[name] AND l.[type] = 'COLOR'
	WHERE 
			c.[type] = 'G'
		AND c.[grptype] IN (
				SELECT 
					c.[num]
				FROM 
						 cde c
					JOIN org o ON c.[site] = o.[svccs]
				WHERE
						c.[type] = 'T'
					AND o.[site] = @siteId
					AND o.[status] = 'A'
					AND c.[altcode] = 'C'
					AND c.[status] = 'A'
			) 
		AND c.[status] ='A'
		AND (@pathwayNum IS NULL OR c.[num] = @pathwayNum)

	IF (@pathwayNum IS NULL)
	BEGIN
		-- Change Blank* pathways into something that makes their intended purpose 
		-- (separators in the list) a bit more clear.
		UPDATE @Result SET 
			[name] = 'SEPARATOR',
			[num] = 0,
			[colorcode] = l.[pc_id],
			[colorname] = l.[name],
			[colorval1] = l.[value1],
			[colorval2] = l.[value2]
		FROM
				 @Result r
			JOIN [lu_codes] l ON l.[pc_id] = 'K' AND l.[type] = 'COLOR'
		WHERE
			r.[name] LIKE 'Blank%';
	END


	RETURN;
END; 
