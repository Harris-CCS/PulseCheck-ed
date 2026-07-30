USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[SetPatientComment]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[SetPatientComment] END
GO


CREATE PROCEDURE [api].[SetPatientComment] (
	@siteId TINYINT,
	@ibex CHAR(14),
	@userId INT,
	@commentId INT = NULL,
	@commentName CHAR(80) = NULL,
	@removeComment BIT = 0
)
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @perm CHAR(1) = (SELECT [dbo].[fnGetUserPermission](@userId, 'COMMENTS'));
	DECLARE @patientExists BIT = (SELECT 1 FROM pat WHERE site = @siteId AND ibex = @ibex);
	PRINT @patientExists;

	IF (@perm <> 'W' OR @patientExists IS NULL)
	BEGIN
		SELECT [dbo].[fnWLR]('G') AS Result;
	END
	ELSE
	BEGIN

		DECLARE @comment1Name CHAR(80);
		DECLARE @comment1Color CHAR(80);
		DECLARE @comment2Name CHAR(80);
		DECLARE @comment2Color CHAR(1);
		DECLARE @comment3Name CHAR(80);
		DECLARE @comment3Color CHAR(1);

		SELECT 
			@comment1Name = cmt1,
			@comment1Color = cmt_class_1,
			@comment2Name = cmt2,
			@comment2Color = cmt_class_2,
			@comment3Name = cmt3,
			@comment3Color = cmt_class_3
		FROM
			pat
		WHERE
				site = @siteId
			AND ibex = @ibex

		-- Remove an existing comment from the tracking board
		If (@commentId IN (1,2,3) AND @removeComment = 1)
		BEGIN
			IF (@commentId = 1)
			BEGIN
				SET @comment1Name = '';
				Set @comment1Color = '';
			END
			ELSE IF (@commentId = 2)
			BEGIN
				SET @comment2Name = '';
				SET @comment2Color = '';
			END
			ELSE IF (@commentId = 3)
			BEGIN
				SET @comment3Name = '';
				SET @comment3Color = '';
			END

			UPDATE
				pat
			SET
				cmt1 = @comment1Name,
				cmt_class_1 = @comment1Color,
				cmt2 = @comment2Name,
				cmt_class_2 = @comment2Color,
				cmt3 = @comment3Name,
				cmt_class_3 = @comment3Color
			WHERE
					site = @siteId
				AND ibex = @ibex

			SELECT 1 AS Result;
		END
		ELSE
		BEGIN
			DECLARE @commentClass CHAR(1) = '';

			-- Structured comment ID provided. Use it to look up comment class and text.
			IF (@commentId > 3)
			BEGIN
				SELECT
					@commentName = Name,
					@commentClass = ColorCode
				FROM
					[api].[GetSiteComments](@siteId)
				WHERE
					Id = @commentId
			END

			IF (LEN(LTRIM(RTRIM(ISNULL(@commentName, '')))) > 0)
			BEGIN
				-- Comment was provided. Remove any gaps in existing comments to put this new one in.
				-- Only the most recent comments are kept.
				IF (LEN(LTRIM(RTRIM(ISNULL(@comment1Name, '')))) > 0 AND LEN(LTRIM(RTRIM(ISNULL(@comment2Name, '')))) > 0)
				BEGIN
					SET @comment3Name = @comment2Name;
					SET @comment3Color = @comment2Color;
				END

				IF (LEN(LTRIM(RTRIM(ISNULL(@comment1Name, '')))) > 0)
				BEGIN
					SET @comment2Name = @comment1Name;
					SET @comment2Color = @comment1Color;
				END

				SET @comment1Name = @commentName;
				SET @comment1Color = @commentClass;
			END

			UPDATE
				pat
			SET
				cmt1 = @comment1Name,
				cmt_class_1 = @comment1Color,
				cmt2 = @comment2Name,
				cmt_class_2 = @comment2Color,
				cmt3 = @comment3Name,
				cmt_class_3 = @comment3Color
			WHERE
					site = @siteId
				AND ibex = @ibex

			SELECT 1 AS Result;
		END
	END
END
