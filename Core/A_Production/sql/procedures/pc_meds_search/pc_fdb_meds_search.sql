USE ibex;
GO

IF OBJECT_ID('dbo.pc_fdb_meds_search', 'P') IS NOT NULL DROP PROCEDURE pc_fdb_meds_search;
GO

CREATE PROCEDURE dbo.pc_fdb_meds_search
  @med_name         VARCHAR(MAX)    = NULL
  ,@drug_ids        VARCHAR(MAX)    = NULL
  ,@limit           INT             = NULL
  ,@erx_search      INT             = 0
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @RC1 INT;
  DECLARE @med_name_escaped VARCHAR(MAX);

  -- Temp table. If the rowcount of the first query is less than @limit, return the second query instead.
  CREATE TABLE #meds (
    name    VARCHAR(70)   NULL
    ,ct     INT           NULL
  );
  
  -- This first query selects meds based on the brand name.
  -- Choose the correct query to run
  IF @med_name IS NOT NULL AND @drug_ids IS NULL
  BEGIN
    SELECT @med_name_escaped = escaped FROM escape_sql(@med_name);
    
    INSERT INTO #meds
    SELECT
      DISTINCT
      TOP (@limit)
      brand_name AS name
	    ,(CHARINDEX(@med_name, brand_name) - 1000) % 1000 AS ct
    FROM fdb_brand_name fbn
    LEFT JOIN fdb_ndc_info fni ON fni.medid = fbn.medid AND fni.ndc = fni.base_ndc
    WHERE brand_name LIKE '%' + @med_name_escaped + '%' ESCAPE '\'   -- '
      AND ( @erx_search = 0 OR ( erx_search = 1 AND repackaged = 0 ) )
    ORDER BY ct, brand_name;
      
    -- Get the rowcount for comparison.
    SET @RC1 = @@ROWCOUNT;
    -- If the first query on brand name didn't return @limit rows,
    -- then fill out the remainder with rows with a matching active ingredient.
    IF (@RC1 < @limit)
    BEGIN
      -- Update the limit with the remaining rowcount after getting the first query.
      SET @limit = @limit - @rc1;
      -- This query selects meds based on the active ingredient.
      INSERT INTO #meds
      SELECT
        DISTINCT
        TOP (@limit)
        brand_name AS name
        ,NULL AS ct
      FROM
        ibex..fdb_brand_name fbn
        LEFT JOIN fdb..RMIID1_MED                 ON RMIID1_MED.MEDID = fbn.MEDID 
        LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR     ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
        LEFT JOIN fdb..RHICL1_HIC_HICLSEQNO_LINK  ON RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO
        LEFT JOIN fdb..RHICD5_HIC_DESC            ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN
        LEFT JOIN fdb_ndc_info fni                ON fni.medid = fbn.medid AND fni.ndc = fni.base_ndc
      WHERE 
        RHICD5_HIC_DESC.HIC_DESC LIKE @med_name_escaped + '%' ESCAPE '\'   -- '
        AND NOT brand_name IN (SELECT name FROM #meds)
        AND ( @erx_search = 0 OR ( erx_search = 1 AND repackaged = 0 ) )
      ORDER BY
        fbn.brand_name;
    END;
    SELECT * FROM #meds;
  END
  
  -- Query for searching by drug ids
  ELSE IF @drug_ids IS NOT NULL
  BEGIN
    -- Populate temp table with drug ids
    SELECT id
    INTO #drug_ids
    FROM split(@drug_ids, ',');

    -- Get drugs with matching drug ids
    SELECT DISTINCT TOP (@limit)
      brand_name AS name
      ,(CHARINDEX(@med_name, brand_name) - 1000) % 1000 AS ct
    FROM
      fdb_brand_name f
      JOIN #drug_ids d ON f.PC_ROUTED_GEN_ID = d.id
    ORDER BY
      ct, brand_name;
  END;
END;