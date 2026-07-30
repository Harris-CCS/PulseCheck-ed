USE ibex;
GO

IF OBJECT_ID('dbo.pc_vantagerx_meds_search') IS NOT NULL DROP PROCEDURE dbo.pc_vantagerx_meds_search;
GO

CREATE PROCEDURE dbo.pc_vantagerx_meds_search
  @med_name         VARCHAR(MAX)    = NULL
  ,@drug_ids        VARCHAR(MAX)    = NULL
  ,@limit           INT             = NULL
  ,@erx_search			INT             = NULL
AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @RC1 INT, @med_name_escaped VARCHAR(MAX);

  -- Temp table. If the rowcount of the first query is less than @limit, return the second query instead.
  CREATE TABLE #meds (
    name    NVARCHAR(255)   NULL
    ,ct     INT             NULL
  );
  
  -- This first query selects meds based on the brand name.
  -- Choose the correct query to run
IF @med_name IS NOT NULL AND @drug_ids IS NULL
  BEGIN
    -- Escape the @med_name
    SELECT @med_name_escaped = escaped FROM escape_sql(@med_name)

    INSERT INTO #meds (name, ct)
    SELECT
      DISTINCT TOP (@limit) 
      brand AS name
      ,(CHARINDEX(@med_name, brand) - 1000) % 1000 AS ct
    FROM ibex..vantagerx_ndc_info ni
    WHERE
      ni.ndc = ni.base_ndc AND brand LIKE '%' + @med_name_escaped + '%' ESCAPE '\' -- '
			AND (@erx_search = 0 OR ( days_obsolete = 0 AND repackaged = 'F' ))
    ORDER BY
      ct, brand;
    SET @rc1 = @@ROWCOUNT;
    
    -- If the first query on brand name didn't return @limit rows,
    -- then fill out the remainder with rows with a matching active ingredient.
    IF (@rc1 < @limit)
    BEGIN
      -- Update the limit with the remaining rowcount after getting the first query.
      SET @limit = @limit - @rc1;
      -- This query selects meds based on the active ingredient.
      INSERT INTO #meds (name, ct)
      SELECT
        DISTINCT TOP (@limit)
        brand_description AS name
        ,NULL as ct
      FROM
        vantagerx..ndc_denorm v
        LEFT JOIN #meds m ON v.brand_description = m.name
        LEFT JOIN ibex..vantagerx_ndc_info ni ON ni.ndc = v.ndc_code AND ni.ndc = ni.base_ndc
      WHERE
        m.name IS NULL
        AND active_ingredient LIKE @med_name + '%' ESCAPE '\' -- '
        AND (@erx_search = 0 OR ( days_obsolete = 0 AND ni.repackaged = 'F'))
      ORDER BY
        brand_description;
    END;
    SELECT * FROM #meds;
  END
  ELSE IF @drug_ids IS NOT NULL
  BEGIN
    -- Populate temp table with drug_ids
    SELECT id
    INTO #drug_ids
    FROM split(@drug_ids, ',')

    -- Get drugs with matching drug ids
    SELECT DISTINCT TOP (@limit) 
      brand_description AS name
      ,(CHARINDEX(@med_name, brand_description) - 1000) % 1000 AS ct
    FROM
      vantagerx..ndc_denorm v
      JOIN #drug_ids d ON v.drug_id = d.id
    ORDER BY
      ct, brand_description;
    SET @rc1 = @@ROWCOUNT;
  END;
END;