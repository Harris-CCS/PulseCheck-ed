USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[SearchSitePathways]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[SearchSitePathways] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[SearchSitePathways] 
(      
       @siteId TINYINT,
	   @name VARCHAR(80),
	   @limit INT
)
RETURNS @Result TABLE (
	[num] INT,
	[name] VARCHAR(80),
	[status] CHAR(1)
)
AS
BEGIN
	IF (ISNULL(@limit, 0) = 0)
		SET @limit = 100;

	SET @name = REPLACE(@name, '%', '[%]');
	SET @name = REPLACE(@name, '[', '[]]');
	SET @name = REPLACE(@name, '_', '[_]');

	DECLARE @search VARCHAR(255) = '%' + @name + '%';
	INSERT INTO @Result
	SELECT TOP (@limit)
		c.[num],
		c.[name],
		c.[status]
	FROM 
		cde c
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
		AND c.[name] LIKE @search 
		AND c.[name] NOT LIKE 'Blank%';

	RETURN;
END; 