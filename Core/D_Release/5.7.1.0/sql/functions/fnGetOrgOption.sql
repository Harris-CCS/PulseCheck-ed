USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[dbo].[fnGetOrgOption]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [dbo].[fnGetOrgOption] END
GO

CREATE FUNCTION [dbo].[fnGetOrgOption]
(
	@siteNum tinyint,
	@optName varchar(40)
)
RETURNS char(1)
AS
BEGIN
	DECLARE @Return char(1) = '';
	DECLARE @Result VARCHAR(255) = (SELECT ISNULL(opts, '')  FROM org WHERE site = @siteNum);
	DECLARE @optPosition tinyint = (SELECT position FROM org_option WHERE name = @optName);
	IF (@optPosition > 0 AND LEN(@Result) >= @optPosition)
	BEGIN
		SET @Return = SUBSTRING(@Result, @optPosition, 1);
	END
	RETURN @Return;
END
