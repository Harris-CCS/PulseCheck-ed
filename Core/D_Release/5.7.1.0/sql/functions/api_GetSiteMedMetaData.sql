USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteMedMetaData]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteMedMetaData] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteMedMetaData] 
(      
	@siteId TINYINT
)
RETURNS @Result TABLE (
	[type] VARCHAR(2),
	[id] VARCHAR(20),
	[name] VARCHAR(80),
	[misc2] VARCHAR(80)
)
AS
BEGIN
	INSERT INTO @Result
	SELECT type, id, name, misc2 FROM [api].[GetSiteMedIdxInfo] (@siteId) WHERE [status] <> 'I'
	UNION SELECT type, CAST(id AS VARCHAR(20)), name, NULL FROM idx WHERE site=@siteId AND type='SO' AND status='Y'
	UNION SELECT type, CAST(num AS VARCHAR(20)), name, NULL FROM cde WHERE status = 'A' AND site = (select interactcs from org where site=@siteId) AND type IN ('A', 'M')
	UNION SELECT CASE WHEN ordonly='Y' THEN 'OO' ELSE 'OP' END, CAST(num AS VARCHAR(20)), last + ', ' + first, NULL FROM drs WHERE site = @siteId AND [status] = 'A' AND [type] = 'D'
	UNION SELECT 'IN', code, [description], '' from medication_indication where site = @siteId and [status] = 'A'
	RETURN;
END; 
