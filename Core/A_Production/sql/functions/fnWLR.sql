USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[dbo].[fnWLR]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [dbo].[fnWLR] END
GO

CREATE FUNCTION [dbo].[fnWLR]
(
	@character CHAR(1)
)
RETURNS INT
AS
BEGIN
	SET @character = UPPER(@character);
	-- Default to a polar bear
	DECLARE @Return INT = ASCII('E') * -1;
	IF (@character IN ('A','B','C','D','E','F','G','H','I','J','K','L','N','P','R','T','U'))
	BEGIN
		SET @Return = ASCII(@character) * -1;
	END
	RETURN @Return;
END


