USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteSignupInfo]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteSignupInfo] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteSignupInfo] 
(      
       @siteId TINYINT
)
RETURNS @Result TABLE (
	doctorSeenText VARCHAR(120),
	residentSeenText VARCHAR(120),
	doctorExtenderSeenText VARCHAR(120)
)
AS
BEGIN
	INSERT INTO @Result
	SELECT
		doctor_seen_text,
		resident_seen_text,
		drextender_seen_text
	FROM
		org
	WHERE
		site = @siteId
	RETURN;
END; 

