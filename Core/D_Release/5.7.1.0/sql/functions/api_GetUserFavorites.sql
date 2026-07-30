USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetUserFavorites]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetUserFavorites] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetUserFavorites] 
(      
       @siteId TINYINT,
	   @drsnum INT,
	   @favoriteType CHAR(1)
)
RETURNS @Result TABLE (
	[num] INT,
	[name] VARCHAR(80),
	[status] CHAR(1)
)
AS
BEGIN
	-- Favorite pathways
	IF (@favoriteType = 'P')
	BEGIN
		INSERT INTO @Result
		SELECT
			c.[num],
			c.[name],
			c.[status]
		FROM 
			cde c
		WHERE
				c.[type] = 'G'
			AND c.[num] IN (
				SELECT favoritenum FROM favorites WHERE drsnum = @drsnum AND type = @favoriteType
			) 
			AND c.[status] ='A'
	END

	-- Favorite orders
	ELSE IF (@favoriteType = 'O')
	BEGIN
		INSERT INTO @Result
		SELECT
			c.[svc] AS [num],
			c.[name],
			c.[status]
		FROM 
			svc c
		WHERE
			c.[svc] IN (
				SELECT favoritenum FROM favorites WHERE drsnum = @drsnum AND type = @favoriteType
			) 
			AND c.[status] ='A'
	END

	RETURN;
END; 