USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_check_fdb_ca_picklist_alg_name_id') DROP PROCEDURE pc_check_fdb_ca_picklist_alg_name_id;
GO

CREATE PROCEDURE dbo.pc_check_fdb_ca_picklist_alg_name_id
  @name VARCHAR(MAX) = NULL
  ,@id  VARCHAR(9)   = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT DISTINCT med_name AS name
  INTO #match
  FROM ibex..fdb_ca_allergy_name
  WHERE ( med_name     = @name AND PC_MED_NAME_ID = cast(@id AS VARCHAR(20))  )
  OR    ( allergy_name = @name AND PC_HICL_SEQNO  = cast(@id AS VARCHAR(20))  )
  
  IF ( @@rowcount = 0 ) BEGIN
    INSERT INTO #match
    SELECT DISTINCT HIC_DESC AS name
    from fdb_ca..RHICD5_HIC_DESC 
    WHERE HIC_DESC = @name AND RHICD5_HIC_DESC.HIC_SEQN = cast(@id AS INT)
  END
  
  SELECT * FROM #match
  
  RETURN;
END;
