USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[fnTimestamp]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[fnTimestamp] END
GO

CREATE FUNCTION [dbo].[fnTimestamp]
(
	@date DATETIME = NULL
)
RETURNS char(14)
AS
BEGIN
	IF (@date IS NULL)
		SET @date = GETDATE();

	RETURN REPLACE(CONVERT(VARCHAR(8), @date, 112) + CONVERT(VARCHAR(8), @date, 114), ':', '');
END


