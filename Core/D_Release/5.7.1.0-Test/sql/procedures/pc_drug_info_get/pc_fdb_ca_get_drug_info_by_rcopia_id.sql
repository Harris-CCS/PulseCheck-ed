USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_drug_info_by_rcopia_id') DROP PROCEDURE pc_fdb_ca_get_drug_info_by_rcopia_id;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_get_drug_info_by_rcopia_id
  @rcopia_id           VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT DISTINCT
    rh.*,
    fdb_ca_brand_name.brand_name as md_brand,
    RMIID2_MED.GCN_SEQNO AS form_id,
    RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC AS md_dose,
    fdb_ca_idc_info.strength AS md_strength,
    RROUTED3_ROUTE_DESC.GCRT_DESC AS md_route
  FROM ibex..rcopia_drug_history AS rh
  LEFT JOIN fdb_ca..RMINDC1_NDC_MEDID ON RMINDC1_NDC_MEDID.NDC = rh.source_ndc OR RMINDC1_NDC_MEDID.NDC = rh.drug_ndc
  LEFT JOIN ibex..fdb_ca_idc_info ON fdb_ca_idc_info.din = rh.source_ndc
  LEFT JOIN ibex..fdb_ca_brand_name ON fdb_ca_brand_name.MEDID = RMINDC1_NDC_MEDID.MEDID
  LEFT JOIN fdb_ca..RMIID2_MED ON RMIID2_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
  LEFT JOIN fdb_ca..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID2_MED.GCN_SEQNO
  LEFT JOIN fdb_ca..RMIDFID2_ROUTED_DOSE_FORM_MED ON RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID2_MED.ROUTED_DOSAGE_FORM_MED_ID
  LEFT JOIN fdb_ca..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID2_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
  LEFT JOIN fdb_ca..RROUTED3_ROUTE_DESC ON RGCNSEQ4_GCNSEQNO_MSTR.GCRT = RROUTED3_ROUTE_DESC.GCRT
  WHERE rh.patient_rcopia IN (SELECT * FROM split(@rcopia_id, ','))
  ORDER BY rh.fill_date DESC

  RETURN;
END;
