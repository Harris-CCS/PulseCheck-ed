USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientComments]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientComments] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetPatientComments] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14),
	   @MTBOnly BIT = 0
)
RETURNS @Result TABLE (
	   siteid TINYINT,
	   ibex CHAR(14),
	   CommentNum INT,
	   losecs INT,
	   comment VARCHAR(250),
	   [date] CHAR(12),
	   [user] INT,
	   [userinit] CHAR(4),
	   [status] CHAR(1),
	   colorcode VARCHAR(50),
	   colorname VARCHAR(50),
	   colorval1 VARCHAR(50),
	   colorval2 VARCHAR(50)
) 
AS
BEGIN
	IF (@MTBOnly = 1)
	BEGIN
		-- Get count of comments currently on MTB, to try to avoid a situation where the same comment
		-- has been entered multiple times but only one of them is currently on the MTB.
		-- There doesn't seem to be a foolproof way of getting comments from the MTB and associating them 
		-- back to user/trx information.
		DECLARE @MTBCommentCount INT = ISNULL((SELECT SUM(c) FROM (
			SELECT 1 AS c FROM pat WHERE ibex=@ibex AND site=@siteId AND RTRIM(ISNULL(cmt1, '')) <> ''
			UNION ALL
			SELECT 1 AS c FROM pat WHERE ibex=@ibex AND site=@siteId AND RTRIM(ISNULL(cmt2, '')) <> ''
			UNION ALL
			SELECT 1 AS c FROM pat WHERE ibex=@ibex AND site=@siteId AND RTRIM(ISNULL(cmt3, '')) <> ''
		) a), 0);

		IF (@MTBCommentCount = 0)
		RETURN;

		INSERT INTO @Result
		SELECT TOP (@MTBCommentCount)
			v.site,
			v.ibex,
			ROW_NUMBER() OVER (ORDER BY trxdate DESC),
			v.losecs,
			v.[name],
			v.trxdate,
			v.usr,
			v.usrinit,
			v.[status],
			v.colorcode,
			v.colorname,
			v.colorval1,
			v.colorval2
		FROM
				 [dbo].[pat] p
			JOIN [api].[patient_comment_vw] v on p.ibex = v.ibex and p.site = v.site
		WHERE
				v.site = @siteId
			AND v.ibex = @ibex
			AND v.name IN (p.cmt1, p.cmt2, p.cmt3)
		ORDER BY
			v.trxdate DESC
					
		RETURN;
	END

	INSERT INTO @Result
	SELECT
		v.site,
		v.ibex,
		0,			-- TODO: Do we need comment numbers for MTB here?
		v.losecs,
		v.[name],
		v.trxdate,
		v.usr,
		v.usrinit,
		v.[status],
		v.colorcode,
		v.colorname,
		v.colorval1,
		v.colorval2
	FROM
		[api].[patient_comment_vw] v
	WHERE
			v.site = @siteId
		AND v.ibex = @ibex

	RETURN;
END; 