IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetSiteVSRanges]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetSiteVSRanges] END

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetSiteVSRanges]
(
       @siteId TINYINT,
	   @age INT
)
RETURNS @Result TABLE (
	value DECIMAL(9,1),
	vitalType VARCHAR(100),
	vitalRange VARCHAR(100)
)
AS
BEGIN
	IF (@age < 0)
		SET @age = 0;

	DECLARE @maxAge INT = (SELECT MAX(v.ageEnd) FROM vital_ranges v JOIN org o ON o.vscs=v.site WHERE o.site = @siteId);

	-- Age could be higher than the max range values, use the max value then
	IF (@age > @maxAge)
		SET @age = @maxAge;

	INSERT INTO @Result
	SELECT
		vital_ranges.value,
		vital_types.name AS vitalType,
		vital_range_types.name AS vitalRange
    FROM
				  vital_ranges
			 JOIN org o ON o.vscs = vital_ranges.site
        LEFT JOIN vital_types ON vital_types.id = vital_ranges.typeId
        LEFT JOIN vital_range_types ON vital_range_types.id = vital_ranges.rangeTypeId
    WHERE
			o.site = @siteId
		AND vital_ranges.ageStart <= @age AND @age < vital_ranges.ageEnd

	RETURN;
END;
