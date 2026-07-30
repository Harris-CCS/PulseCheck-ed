USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteMedIdxInfo]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteMedIdxInfo] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteMedIdxInfo] 
(      
	@siteId TINYINT
)
RETURNS @Result TABLE (
	[type] VARCHAR(2),
	[id] VARCHAR(20),
	[status] CHAR(1),
	[name] VARCHAR(40),
	[misc] VARCHAR(160),
	[misc2] CHAR(80),
	[misc3] VARCHAR(25),
	[misc4] VARCHAR(25)
)
AS
BEGIN
	INSERT INTO @Result
	SELECT 
		i.[type],i.[id],i.[status],i.[name],i.[misc],i.[misc2],i.[misc3],i.[misc4]
	FROM 
		idx i,
		org o
	WHERE 
		o.[site] = @siteId
		AND (
			(i.[type]='AC' AND i.[site]=o.[medroutecs]) OR 
			(i.[type]='BE' AND i.[site]=o.[medunitcs]) OR 
			(i.[type]='S'  AND i.[site]=o.[tidcs]) OR 
			(i.[type]='BS' AND i.[site]=o.[medschdcs])
		)
	RETURN;
END; 
