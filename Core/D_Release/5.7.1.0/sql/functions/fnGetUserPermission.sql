USE [ibex]
GO


IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[dbo].[fnGetUserPermission]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [dbo].[fnGetUserPermission] END
GO

CREATE FUNCTION [dbo].[fnGetUserPermission]
(
	@drsNum int,
	@permName varchar(20)
)
RETURNS char(1)
AS
BEGIN
	DECLARE @Return char(1) = 'X';
	DECLARE @Result VARCHAR(255) = (SELECT ISNULL(grid, '')  FROM drs WHERE num = @drsNum);
	DECLARE @permPosition tinyint = (SELECT position FROM permission WHERE name = @permName);
	IF (@permPosition > 0 AND LEN(@Result) >= @permPosition)
	BEGIN
		SET @Return = SUBSTRING(@Result, @permPosition, 1);
	END
	RETURN @Return;
END



