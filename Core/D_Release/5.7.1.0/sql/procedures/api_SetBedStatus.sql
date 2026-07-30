USE [ibex]
GO


IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[SetBedStatus]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[SetBedStatus] END
GO

CREATE PROCEDURE [api].[SetBedStatus] (
	@site TINYINT,
	@user INT,
	@dept VARCHAR(4),
	@ward VARCHAR(8),
	@bed VARCHAR(12),
	@status VARCHAR(2)
)
AS
BEGIN
	SET NOCOUNT ON;

	UPDATE
		bed
	SET
		[status] = @status,
		[user_change] = @user,
		[date_change] = SUBSTRING(dbo.fnTimestamp(NULL), 1, 12)
	WHERE
			dept = @dept
		AND ward = @ward
		AND bed = @bed
		AND [site] = @site
END
