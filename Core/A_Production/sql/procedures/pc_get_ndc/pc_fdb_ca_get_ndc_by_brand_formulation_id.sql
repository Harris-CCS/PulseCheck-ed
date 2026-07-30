USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_ndc_by_brand_formulation_id') DROP PROCEDURE pc_fdb_ca_get_ndc_by_brand_formulation_id;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_get_ndc_by_brand_formulation_id
  @brand VARCHAR(MAX) = NULL
 ,@formulation_id INT = NULL
 ,@site INT = NULL
AS
BEGIN
  SELECT TOP 1 ndc
  INTO #info
  FROM ibex..frm
  WHERE brand=@brand AND multum=@formulation_id AND site=@site
  
  IF (@@ROWCOUNT = 0)
  BEGIN
    INSERT INTO #info
    SELECT TOP 1 fdb_ca_idc_info.base_din AS ndc
    FROM ibex..fdb_ca_brand_name
    LEFT JOIN ibex..fdb_ca_idc_info on fdb_ca_idc_info.medid = fdb_ca_brand_name.MEDID
    LEFT JOIN fdb_ca..RMIID2_MED ON RMIID2_MED.MEDID = fdb_ca_brand_name.MEDID
    LEFT JOIN fdb_ca..RMIDFID2_ROUTED_DOSE_FORM_MED ON RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID2_MED.ROUTED_DOSAGE_FORM_MED_ID
    LEFT JOIN fdb_ca..RMIRMID2_ROUTED_MED ON RMIRMID2_ROUTED_MED.ROUTED_MED_ID = RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_MED_ID
    LEFT JOIN fdb_ca..RMINMID2_MED_NAME ON RMINMID2_MED_NAME.MED_NAME_ID = RMIRMID2_ROUTED_MED.MED_NAME_ID
    WHERE
      RMIID2_MED.GCN_SEQNO = @formulation_id
    AND
     (    RMIID2_MED.MED_MEDID_DESC = @brand
       OR RMIDFID2_ROUTED_DOSE_FORM_MED.MED_ROUTED_DF_MED_ID_DESC = @brand
       OR RMIRMID2_ROUTED_MED.MED_ROUTED_MED_ID_DESC = @brand
       OR RMINMID2_MED_NAME.MED_NAME = @brand
     )
  END;
  
  SELECT * FROM #info
  RETURN;
END;