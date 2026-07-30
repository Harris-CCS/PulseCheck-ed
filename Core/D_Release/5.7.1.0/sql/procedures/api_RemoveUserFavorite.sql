USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[RemoveUserFavorite]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[RemoveUserFavorite] END
GO

CREATE PROCEDURE [api].[RemoveUserFavorite] (
	@drsnum INT,
	@type CHAR(1),
	@favoritenum INT
)
AS
BEGIN
	SET NOCOUNT ON;

	IF(NOT EXISTS(SELECT 1 FROM favorites WHERE drsnum = @drsnum AND [type] = @type AND favoritenum = @favoritenum))
	BEGIN
		SELECT -1 AS Result;	-- -1 is recognized as a "favorite not found" error on the front end
	END
	DELETE FROM favorites WHERE drsnum = @drsnum AND [type] = @type AND favoritenum =  @favoritenum;
	SELECT 1 AS Result;
END
