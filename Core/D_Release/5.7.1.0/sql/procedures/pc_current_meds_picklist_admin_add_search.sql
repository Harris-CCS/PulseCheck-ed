USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_current_meds_picklist_admin_add_search') DROP PROCEDURE pc_current_meds_picklist_admin_add_search;
GO

CREATE PROCEDURE dbo.pc_current_meds_picklist_admin_add_search
  @drug_db          CHAR(1)         = NULL
  ,@site            TINYINT         = NULL
  ,@limit           INT             = NULL
  ,@ndc             VARCHAR(MAX)    = NULL
  ,@med_name        VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  IF (@drug_db = 'M')
  BEGIN
    EXEC dbo.pc_vantagerx_current_meds_picklist_admin_add_search
      @site = @site
      ,@limit = @limit
      ,@ndc = @ndc
      ,@med_name = @med_name;
  END;

  ELSE IF (@drug_db = 'F')
  BEGIN
    EXEC dbo.pc_fdb_current_meds_picklist_admin_add_search
      @site = @site
      ,@limit = @limit
      ,@ndc = @ndc
      ,@med_name = @med_name;
  END;
  ELSE IF (@drug_db = '1')
  BEGIN
    EXEC dbo.pc_fdb_ca_current_meds_picklist_admin_add_search
      @site = @site
      ,@limit = @limit
      ,@ndc = @ndc
      ,@med_name = @med_name;
  END;

  RETURN;
END;