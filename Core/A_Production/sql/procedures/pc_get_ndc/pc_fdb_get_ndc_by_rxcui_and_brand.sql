USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_get_ndc_by_rxcui_and_brand') DROP PROCEDURE pc_fdb_get_ndc_by_rxcui_and_brand;
GO

CREATE PROCEDURE dbo.pc_fdb_get_ndc_by_rxcui_and_brand
    @brand VARCHAR(MAX) = NULL,
    @rxcui VARCHAR(MAX) = NULL
AS
BEGIN
    SELECT TOP 1 RMINDC1_NDC_MEDID.NDC as ndc
    FROM fdb..rxn_map 
    LEFT JOIN fdb..rxn_xref on rxn_map.tty = rxn_xref.tty 
    LEFT JOIN fdb..RMIID1_MED on RMIID1_MED.GCN_SEQNO = rxn_map.drug_id 
    inner join fdb..RMINDC1_NDC_MEDID on RMINDC1_NDC_MEDID.MEDID = RMIID1_MED.medid
    LEFT JOIN ibex..fdb_brand_name on fdb_brand_name.MEDID = RMINDC1_NDC_MEDID.MEDID
    LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
    LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
    LEFT JOIN fdb..RMIRMID1_ROUTED_MED ON RMIRMID1_ROUTED_MED.ROUTED_MED_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_MED_ID
    LEFT JOIN fdb..RMINMID1_MED_NAME ON RMINMID1_MED_NAME.MED_NAME_ID = RMIRMID1_ROUTED_MED.MED_NAME_ID
    WHERE 
        (
            fdb_brand_name.long_brand_name = @brand
            OR RMIID1_MED.MED_MEDID_DESC = @brand
            OR RMIDFID1_ROUTED_DOSE_FORM_MED.MED_ROUTED_DF_MED_ID_DESC = @brand
            OR RMIRMID1_ROUTED_MED.MED_ROUTED_MED_ID_DESC = @brand
            OR RMINMID1_MED_NAME.MED_NAME = @brand
        ) AND
        (code_type = 'form_id' and rxcui = @rxcui)
    ORDER BY preference,RNDC14_NDC_MSTR.OBSDTEC, RMINDC1_NDC_MEDID.NDC

    RETURN;
END;