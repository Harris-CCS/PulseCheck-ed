USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteShareLocations]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteShareLocations] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteShareLocations] 
(      
       @siteId TINYINT,
	   @dept CHAR(4) = NULL
)
RETURNS @Result TABLE (
	site TINYINT,
	dept CHAR(4),
	ward CHAR(8),
	bed CHAR(12),
	ibex CHAR(14),
	lname VARCHAR(35),
	fname VARCHAR(35),
	mname VARCHAR(20),
	suffix VARCHAR(4),
	id VARCHAR(150),
	groupnum TINYINT,
	grouptype VARCHAR(50),
	name VARCHAR(50)
)
AS
BEGIN
	INSERT INTO @Result
	SELECT site, RTRIM(dept), RTRIM(ward), RTRIM(bed), ibex,  lname, fname, RTRIM(mname), RTRIM(suffix), id, 0, NULL, NULL FROM [api].[share_beds_vw] WHERE [site] = @siteId AND (dept = @dept OR @dept IS NULL)
	RETURN;
END; 



