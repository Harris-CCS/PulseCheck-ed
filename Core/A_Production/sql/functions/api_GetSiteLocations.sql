USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteLocations]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteLocations] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteLocations] 
(      
       @siteId TINYINT,
	   @dept CHAR(4) = NULL
)
RETURNS @Result TABLE (
	groupnum TINYINT,
	grouptype VARCHAR(50),
	dept CHAR(4),
	ward CHAR(8),
	bed CHAR(12),
	id VARCHAR(50),
	name VARCHAR(50),
	ibex CHAR(14),
	lname VARCHAR(35),
	fname VARCHAR(35),
	mname VARCHAR(20),
	suffix VARCHAR(4)
)
AS
BEGIN
	DECLARE @occupied_beds TABLE (
		dept CHAR(4),
		ward CHAR(8),
		bed CHAR(12),
		ibex CHAR(14)
	);
	INSERT INTO @occupied_beds
	SELECT dept, ward, bed, ibex FROM [api].[occupied_beds_vw] WHERE site = @siteId;

	DECLARE @holding_areas TABLE (
		dept CHAR(4),
		ward CHAR(8),
		name VARCHAR(40)
	);
	INSERT INTO @holding_areas
	SELECT dept, ward, name FROM [api].[holding_areas_vw] WHERE site = @siteId

	DECLARE @available_transfers TABLE (
		groupnum TINYINT,
		grouptype VARCHAR(50),
		dept CHAR(4),
		ward CHAR(8),
		bed CHAR(12),
		id VARCHAR(50),
		name VARCHAR(50)
	);
	-- Holding areas from active/default wards
	INSERT INTO @available_transfers
	SELECT
		1,
		'Area - Hold bed',
		h.dept,
		h.ward,
		NULL,
		h.dept + '|' + h.ward + '^HB',
		h.name + ' (Hold Bed)'
	FROM
		@holding_areas h
	UNION
	SELECT
		3,
		'Area - Do not hold bed',
		h.dept,
		h.ward,
		NULL,
		h.dept + '|' + h.ward,
		h.name
	FROM
		@holding_areas h

	-- Beds from active/default wards that are not currently occupied
	INSERT INTO @available_transfers
	SELECT
		2,
		'Available bed',
		b.dept,
		b.ward,
		b.bed,
		b.dept + '|' + b.ward + '|' + b.bed,
		b.ward + ' ' + b.bed
	FROM
			 bed b
		JOIN ward w ON b.site = w.site AND b.ward = w.ward AND w.dept = b.dept AND w.[status] IN ('A', 'D')
		LEFT JOIN @occupied_beds oc ON b.bed = oc.bed AND b.dept = oc.dept AND b.ward = oc.ward
	WHERE
			b.site = @siteId AND b.[status] = 'E'
		AND oc.bed IS NULL

	IF (@dept IS NOT NULL)
		DELETE FROM @available_transfers WHERE dept <> @dept

	-- Misc
	INSERT INTO @available_transfers VALUES
	(4, 'Return to Bed', NULL, NULL, NULL, '**RTB**', '**Return to Bed**'),
	(5, 'Share Bed', NULL, NULL, NULL, '**SHARE**', '**Share**')

	IF ((SELECT COUNT(1) FROM dept WHERE site = @siteId AND [status] = 'A') > 1)
		INSERT INTO @available_transfers VALUES (6, 'Out of department', NULL, NULL, NULL, '**OOD**', '**Out of Dept**');

	INSERT INTO @Result
	SELECT DISTINCT groupnum, grouptype, dept, ward, bed, id, name, NULL, NULL, NULL, NULL, NULL FROM @available_transfers ORDER BY groupnum, dept, name

	RETURN;
END; 



