USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_check_fdb_ca_picklist_alt_name') DROP PROCEDURE pc_check_fdb_ca_picklist_alt_name;
GO

CREATE PROCEDURE dbo.pc_check_fdb_ca_picklist_alt_name
  @name      VARCHAR(MAX)  = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT HIC_DESC AS name
  INTO #match
  FROM fdb_ca..RHICD5_HIC_DESC
  WHERE HIC_DESC = @name
  
  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 BN AS name
    FROM fdb_ca..RICAIDC1_DRUG_PRODUCT
    WHERE BN = @name
  END

  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 LN AS name
    FROM fdb_ca..RICAIDC1_DRUG_PRODUCT
    WHERE LN = @name
  END

  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 ICABN AS name
    FROM fdb_ca..RICAIDC1_DRUG_PRODUCT
    WHERE ICABN = @name
  END

  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 MED_NAME AS name
    FROM fdb_ca..RMINMID2_MED_NAME
    WHERE MED_NAME = @name
  END

  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 MED_ROUTED_MED_ID_DESC AS name
    FROM fdb_ca..RMIRMID2_ROUTED_MED
    WHERE MED_ROUTED_MED_ID_DESC = @name
  END

  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 MED_ROUTED_DF_MED_ID_DESC AS name
    FROM fdb_ca..RMIDFID2_ROUTED_DOSE_FORM_MED
    WHERE MED_ROUTED_DF_MED_ID_DESC = @name
  END

  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT TOP 1 MED_MEDID_DESC AS name
    FROM fdb_ca..RMIID2_MED
    WHERE MED_MEDID_DESC = @name
  END

  SELECT * FROM #match

  RETURN;
END;
