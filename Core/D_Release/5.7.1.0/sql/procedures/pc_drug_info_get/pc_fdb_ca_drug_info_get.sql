USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_drug_info_get') DROP PROCEDURE pc_fdb_ca_drug_info_get;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_drug_info_get
  @limit                INT             = 100
  ,@ndc_codes           VARCHAR(MAX)    = NULL
  ,@brand               VARCHAR(MAX)    = NULL
  ,@formulation_id      VARCHAR(MAX)    = NULL
  ,@med_name_id         VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT
    TOP (@limit)
    RMINDC1_NDC_MEDID.NDC AS ndc,
    RMIID1_MED.MEDID,
    fdb_brand_name.long_brand_name as long_name,
    RMIID1_MED.GCN_SEQNO AS multum,

    fdb_brand_name.brand_name as brand,
    fdb_brand_name.PC_ROUTED_GEN_ID as drug,

    fdb_allergy_name.med_name,
    fdb_brand_name.PC_MED_NAME_ID med_drug_id,
    RMINMID1_MED_NAME.MED_NAME_ID,

    fdb_allergy_name.allergy_name as alg_name,
    fdb_allergy_name.PC_HICL_SEQNO as alg_drug_id,

    RHICD5_HIC_DESC.HIC_DESC as active,

    RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC AS dose_form,
    fdb_ndc_info.strength,
    RROUTED3_ROUTE_DESC.GCRT_DESC AS route,

    fdb_brand_name.dea_schedule,
    fdb_brand_name.rx_otc,
    fdb_ndc_info.days_obsolete,
    case when fdb_ndc_info.days_obsolete > 0 then 'Y' else 'N' end as obsolete,
    case
      when RNDC14_NDC_MSTR.GNI = 1 then 'G'
      when RNDC14_NDC_MSTR.GNI = 2 then 'N'
      else ''
    end as generic,
    RETCNDC0_ETC_NDC.ETC_ID AS drugcat
  FROM
    fdb_ca..RMINDC1_NDC_MEDID
    LEFT JOIN fdb_ca..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
    LEFT JOIN fdb_ca..RETCNDC0_ETC_NDC ON RETCNDC0_ETC_NDC.NDC = RMINDC1_NDC_MEDID.NDC
    LEFT JOIN fdb_ca..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
    LEFT JOIN fdb_ca..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK ON RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
    LEFT JOIN fdb_ca..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
    LEFT JOIN fdb_ca..RTMMID1_TM_MED ON RTMMID1_TM_MED.MEDID = RMIID1_MED.MEDID

    LEFT JOIN fdb_ca..RMIDFID2_ROUTED_DOSE_FORM_MED ON RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
    LEFT JOIN fdb_ca..RMIRMID1_ROUTED_MED ON RMIRMID1_ROUTED_MED.ROUTED_MED_ID = RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_MED_ID
    LEFT JOIN fdb_ca..RMINMID1_MED_NAME ON RMINMID1_MED_NAME.MED_NAME_ID = RMIRMID1_ROUTED_MED.MED_NAME_ID
    LEFT JOIN fdb_ca..RTMNMID1_TM_MED_NAME ON RTMNMID1_TM_MED_NAME.MED_NAME_ID = RMINMID1_MED_NAME.MED_NAME_ID

    LEFT JOIN fdb_ca..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID2_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
    LEFT JOIN fdb_ca..RROUTED3_ROUTE_DESC ON RGCNSEQ4_GCNSEQNO_MSTR.GCRT = RROUTED3_ROUTE_DESC.GCRT

    LEFT JOIN fdb_ca..RHICL1_HIC_HICLSEQNO_LINK ON RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO
    LEFT JOIN fdb_ca..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN

    LEFT JOIN ibex..fdb_ndc_info ON fdb_ndc_info.ndc = RMINDC1_NDC_MEDID.NDC
    LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMIID1_MED.MEDID
    LEFT JOIN ibex..fdb_allergy_name ON fdb_allergy_name.MEDID = RMIID1_MED.MEDID
  WHERE
    RMIID1_MED.MED_STATUS_CD IN (0,3)
    AND RETCNDC0_ETC_NDC.ETC_COMMON_USE_IND = 1
    AND
    (
      @ndc_codes IS NULL
      OR RMINDC1_NDC_MEDID.NDC IN (SELECT * FROM split(@ndc_codes, ','))
    )
    AND
    (
      @brand IS NULL
      OR ( fdb_brand_name.brand_name = @brand AND fdb_ndc_info.base_ndc = 1 )
    )
    AND
    (
      @formulation_id IS NULL
      OR ( RMIID1_MED.GCN_SEQNO = @formulation_id AND fdb_ndc_info.base_ndc = 1 )
    )
    AND
    (
      @med_name_id IS NULL
      OR ( RMINMID1_MED_NAME.MED_NAME_ID = @med_name_id AND fdb_ndc_info.base_ndc = 1 )
    )
  ORDER BY
    fdb_brand_name.brand_name
    ,RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC
    ,RGCNSEQ4_GCNSEQNO_MSTR.STR60
    ,RHICL1_HIC_HICLSEQNO_LINK.HIC_REL_NO;

  RETURN;
END;