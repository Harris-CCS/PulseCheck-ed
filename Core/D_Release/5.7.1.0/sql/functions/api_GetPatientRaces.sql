USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientRaces]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientRaces] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientRaces] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	site TINYINT,
	ibex CHAR(14),
	name CHAR(40),
	code VARCHAR(40)
) 
AS
BEGIN
	INSERT INTO @Result
	SELECT
		d.site,
		d.ibex,
		i.name AS [name],
		d.id AS [code]
	FROM
			 demographics d
		JOIN org o ON d.site = o.site
		JOIN idx i ON i.site = o.racecs AND i.type = 'R' AND i.id = d.id
	WHERE
			d.site = @siteId
		AND d.ibex = @ibex
		AND d.type = 'R'

	RETURN;
END; 