USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_ndc_by_rxcui_and_brand') DROP PROCEDURE pc_fdb_ca_get_ndc_by_rxcui_and_brand;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_get_ndc_by_rxcui_and_brand
    @brand VARCHAR(MAX) = NULL,
    @rxcui VARCHAR(MAX) = NULL
AS
BEGIN
  
    SELECT TOP 1 fdb_ca_idc_info.din as ndc
    FROM fdb_ca..rxn_map 
    LEFT JOIN fdb_ca..rxn_xref on rxn_map.tty = rxn_xref.tty 
    LEFT JOIN fdb_ca..RMIID2_MED on RMIID2_MED.GCN_SEQNO = rxn_map.drug_id 
    inner join ibex..fdb_ca_idc_info on fdb_ca_idc_info.MEDID = RMIID2_MED.medid
    inner join ibex..fdb_ca_brand_name on fdb_ca_brand_name.MEDID = RMIID2_MED.medid
    LEFT JOIN fdb_ca..RMIDFID2_ROUTED_DOSE_FORM_MED ON RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID2_MED.ROUTED_DOSAGE_FORM_MED_ID
    LEFT JOIN fdb_ca..RMIRMID2_ROUTED_MED ON RMIRMID2_ROUTED_MED.ROUTED_MED_ID = RMIDFID2_ROUTED_DOSE_FORM_MED.ROUTED_MED_ID
    LEFT JOIN fdb_ca..RMINMID2_MED_NAME ON RMINMID2_MED_NAME.MED_NAME_ID = RMIRMID2_ROUTED_MED.MED_NAME_ID
    WHERE 
        (
            fdb_ca_brand_name.brand_name = @brand
            OR fdb_ca_brand_name.long_brand_name = @brand
            OR RMIID2_MED.MED_MEDID_DESC = @brand
            OR RMIDFID2_ROUTED_DOSE_FORM_MED.MED_ROUTED_DF_MED_ID_DESC = @brand
            OR RMIRMID2_ROUTED_MED.MED_ROUTED_MED_ID_DESC = @brand
            OR RMINMID2_MED_NAME.MED_NAME = @brand
        ) AND
        (code_type = 'form_id' and rxcui = @rxcui)
    ORDER BY preference,fdb_ca_idc_info.days_obsolete, fdb_ca_idc_info.din

    RETURN;
END;