USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[dbo].[fnTimeDiffMinutes]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [dbo].[fnTimeDiffMinutes] END
GO

CREATE FUNCTION [dbo].[fnTimeDiffMinutes]
(
	@timestamp VARCHAR(14)
)
RETURNS int
AS
BEGIN
	IF (LEN(@timestamp) < 14)
	BEGIN
		SET @timestamp = SUBSTRING(@timestamp + '00000000000000', 1, 14);
	END
	
	DECLARE @datestring NVARCHAR(20);
	SET @datestring = STUFF(STUFF(STUFF(@timestamp,13,0,':'),11,0,':'),9,0,' ');
	DECLARE @datestamp DATETIME = CONVERT(DATETIME, @datestring);

	RETURN DATEDIFF(MINUTE, @datestamp, GETDATE());
END
