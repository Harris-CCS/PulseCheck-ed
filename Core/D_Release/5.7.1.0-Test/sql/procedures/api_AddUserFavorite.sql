USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[AddUserFavorite]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[AddUserFavorite] END
GO
CREATE PROCEDURE [api].[AddUserFavorite] (
	@drsnum INT,
	@type CHAR(1),
	@favoritenum INT
)
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @favoriteLimit INT = 250;
	DECLARE @currentFavoriteCount INT = (SELECT COUNT(1) FROM favorites WHERE drsnum = @drsnum AND [type] = @type);
	IF (@currentFavoriteCount >= @favoriteLimit)
	BEGIN
		SELECT -1 AS Result;	-- -1 is recognized as a "favorite limit exceeded" error on the front end
	END

	IF (NOT EXISTS(SELECT 1 FROM favorites WHERE drsnum = @drsnum AND [type] = @type AND favoritenum = @favoritenum))
	BEGIN
		INSERT INTO favorites ([type], [drsnum], [favoritenum]) VALUES (@type, @drsnum, @favoritenum);
		SELECT 1 AS Result;
	END
	ELSE
	BEGIN
		SELECT 0 AS Result;		-- 0 is recognized as "favorite already exists" error on the front end
	END
END