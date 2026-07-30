
IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[UpdateEmptiedBed]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[UpdateEmptiedBed] END
GO

CREATE PROC [api].[UpdateEmptiedBed] (
	@site TINYINT,
	@user INT,
	@dept VARCHAR(4),
	@ward VARCHAR(8),
	@bed VARCHAR(12)
)
AS
BEGIN
	SET NOCOUNT ON;

	DECLARE @status VARCHAR(2) = (
		SELECT 
			CASE WHEN housekeep = 'Y' THEN 'ES' ELSE 'E' END AS [housekeep]
		FROM
			org
		WHERE
			[site] = @site
	)
	
	EXEC [api].[SetBedStatus] @site, @user, @dept, @ward, @bed, @status
END
