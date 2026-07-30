USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_generic_name') DROP PROCEDURE pc_fdb_ca_get_generic_name;
GO

create PROCEDURE pc_fdb_ca_get_generic_name
	@drug VARCHAR(MAX) = NULL
AS
BEGIN
  SET NOCOUNT ON

  -- If the id is a HIC, one name is returned and the search is done
  DECLARE @id AS CHAR(1);
  SET @id = ( SELECT SUBSTRING(@drug,1,1) );
  
  if ( @id <> 'L' AND @id <>'R' AND @id <> 'G' ) BEGIN
    SELECT
      @drug AS drug_id,
      HIC_DESC AS name
    FROM fdb_ca..RHICD5_HIC_DESC
    WHERE HIC_SEQN = @drug
    return;
  END
  
  -- Find the HICL(s) associated with the drug id
  -- HICL/Routed Generic ID will return only 1 HICL
  -- MNID (G#######) can return multiple HICLs
  SELECT DISTINCT
    @drug AS drug_id,
    HICL_SEQNO
  INTO #hicl_list
  FROM ibex..fdb_ca_brand_name
  LEFT JOIN ibex..fdb_ca_allergy_name ON fdb_ca_allergy_name.MEDID = fdb_ca_brand_name.MEDID
  WHERE PC_HICL_SEQNO = @drug
     OR fdb_ca_brand_name.PC_MED_NAME_ID = @drug
     OR PC_ROUTED_GEN_ID = @drug
  
  -- get the names/sort order of ingredients for the HICL(s)
  -- MNID codes are not to sort the ingredient names to avoid duplicating names
  SELECT 
    drug_id,
    HIC_DESC,
    CASE
      WHEN ( SUBSTRING(drug_id,1,1) = 'G' ) THEN 0
      ELSE HIC_REL_NO
    END AS HIC_REL_NO
  INTO #generic_info
  FROM #hicl_list
  INNER JOIN fdb_ca..RHICL1_HIC_HICLSEQNO_LINK on RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = #hicl_list.HICL_SEQNO
  INNER JOIN fdb_ca..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN
  ORDER BY HIC_REL_NO

  SELECT DISTINCT
    #generic_info.drug_id,
    stuff((
      SELECT '/' + HIC_DESC
      FROM #generic_info
      FOR XML PATH('') 
	), 1, 1, '') as name
  FROM #generic_info
  
  return;
END
