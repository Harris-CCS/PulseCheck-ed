USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_search') DROP PROCEDURE pc_meds_search;
GO

CREATE PROCEDURE dbo.pc_meds_search
  @drug_db      CHAR(1)      = NULL
  ,@med_name    VARCHAR(MAX) = NULL
  ,@drug_ids    VARCHAR(MAX) = NULL
  ,@limit       INT          = NULL
	,@erx_search  INT          = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF (@drug_db = 'F')
    EXEC dbo.pc_fdb_meds_search
      @limit = @limit
      ,@med_name = @med_name
      ,@drug_ids = @drug_ids
      ,@erx_search = @erx_search;
  
  IF (@drug_db = '1')
    EXEC dbo.pc_fdb_ca_meds_search
      @limit = @limit
      ,@med_name = @med_name
      ,@drug_ids = @drug_ids
      ,@erx_search = @erx_search;
  
  IF (@drug_db = 'M')
    EXEC dbo.pc_vantagerx_meds_search
      @limit = @limit
      ,@med_name = @med_name
      ,@drug_ids = @drug_ids
      ,@erx_search = @erx_search;

  RETURN;
END;