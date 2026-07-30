USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteComments]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteComments] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteComments] 
(      
       @siteId TINYINT
)
RETURNS @Result TABLE (
	Id VARCHAR(10),
	Name VARCHAR(80),
	Code CHAR(1),
	ColorCode CHAR(1),
	ColorName VARCHAR(50),
	ColorVal1 VARCHAR(50),
	ColorVal2 VARCHAR(50)
) 
AS
BEGIN
	INSERT INTO @Result
	SELECT
		CAST(c.[num] AS VARCHAR(10)) AS [Id],
		c.[name] AS [Name],
		NULL AS [Code],
		ISNULL(c.[status], 'A') AS [ColorCode],
		lu.name AS [ColorName],
		lu.value1 AS [ColorVal1],
		lu.value2 AS [ColorVal2]
	FROM
				  cde c
			 JOIN org o ON o.[commentcs] = c.[site]
		LEFT JOIN lu_codes lu ON c.[status] = lu.[pc_id] AND lu.[type] = 'COLOR'
	WHERE
			c.[type] = 'C'
		AND c.[status] <> 'I'
		AND o.[site] = @siteId
	ORDER BY
		c.[Name]

	RETURN;
END; 