USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_allergy_name') DROP PROCEDURE pc_fdb_ca_get_allergy_name;
GO

CREATE PROCEDURE [dbo].[pc_fdb_ca_get_allergy_name]
  @id VARCHAR(MAX) = NULL,
  @type VARCHAR(5) = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF @type = 'drug' BEGIN
    IF substring(@id, 1, 1) in ('L', 'G') BEGIN
      SELECT DISTINCT
				allergy_name as name,
				PC_HICL_SEQNO as alg_drug_id,
				med_name,
				PC_MED_NAME_ID as med_drug_id
	    FROM ibex..fdb_ca_allergy_name
	    WHERE PC_HICL_SEQNO = @id or PC_MED_NAME_ID = @id
    END
    ELSE BEGIN 
      SELECT DISTINCT
			  HIC_DESC as name,
				HIC_SEQN as alg_drug_id,
				'' as med_name,
				'' as med_drug_id
	    FROM fdb_ca..RHICD5_HIC_DESC
	    WHERE HIC_SEQN = @id
    END
  END
  ELSE IF @type = 'cat' BEGIN
		SELECT DAM_ALRGN_GRP_DESC as name
		FROM fdb_ca..RDAMAGD1_ALRGN_GRP_DESC
		WHERE DAM_ALRGN_GRP = @id
  END
  ELSE IF @TYPE = 'class' BEGIN
		SELECT DAM_ALRGN_XSENSE_DESC as name 
		FROM fdb_ca..RDAMCSD1_XSENSIT_ALLERGY_DESC
		WHERE DAM_ALRGN_XSENSE = @id
  END

  RETURN;
END;