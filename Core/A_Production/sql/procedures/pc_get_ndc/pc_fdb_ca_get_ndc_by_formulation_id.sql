USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_ndc_by_formulation_id') DROP PROCEDURE pc_fdb_ca_get_ndc_by_formulation_id;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_get_ndc_by_formulation_id
  @formulation_id INT = NULL
 ,@site INT = NULL
AS
BEGIN
  SELECT TOP 1 ndc
  INTO #info
  FROM ibex..frm
  WHERE multum=@formulation_id AND site=@site
  
  IF (@@ROWCOUNT = 0)
  BEGIN
    INSERT INTO #info
    SELECT Top 1 fdb_ca_idc_info.base_din AS ndc
    FROM ibex..fdb_ca_brand_name
    LEFT JOIN ibex..fdb_ca_idc_info ON fdb_ca_idc_info.medid = fdb_ca_brand_name.MEDID
    LEFT JOIN fdb_ca..RMIID2_MED ON RMIID2_MED.MEDID = fdb_ca_brand_name.MEDID
    WHERE RMIID2_MED.GCN_SEQNO = @formulation_id
  END;
  
  SELECT * FROM #info
  RETURN;
END;