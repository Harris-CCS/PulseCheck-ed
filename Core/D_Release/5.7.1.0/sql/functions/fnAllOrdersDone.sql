USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[dbo].[fnAllOrdersDone]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [dbo].[fnAllOrdersDone] END
GO


CREATE FUNCTION [dbo].[fnAllOrdersDone]
(
	@site TINYINT,
	@ibex CHAR(14)
)
RETURNS bit
AS
BEGIN
	DECLARE @bool BIT = 0;

	SELECT @bool =
		CASE 
			WHEN SUM(CAST(status AS int)) / COUNT(1) = 40 THEN 1
			ELSE 0
		END
	FROM
		ord_info 
	WHERE 
			face IN ('X','L') 
		AND ibex = @ibex
		AND site = @site

	RETURN @bool
END
