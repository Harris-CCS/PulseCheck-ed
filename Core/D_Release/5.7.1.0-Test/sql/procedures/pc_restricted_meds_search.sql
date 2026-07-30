USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_restricted_meds_search') DROP PROCEDURE pc_restricted_meds_search;
GO

CREATE PROCEDURE dbo.pc_restricted_meds_search
  @drug_db    CHAR(1)         = NULL
  ,@med_name  VARCHAR(MAX)    = NULL
  ,@limit     INT             = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF (@drug_db = 'F')
    EXEC dbo.pc_fdb_restricted_meds_search
      @limit = @limit
      ,@med_name = @med_name;
  
  IF (@drug_db = '1')
    EXEC dbo.pc_fdb_ca_restricted_meds_search
      @limit = @limit
      ,@med_name = @med_name;
  
  -- Multum / vantagerx does not provide restricted ordering
  
  RETURN;
END;