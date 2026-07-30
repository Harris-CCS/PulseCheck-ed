USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_allergy_picklist_admin_category_add_search') DROP PROCEDURE pc_allergy_picklist_admin_category_add_search;
GO

CREATE PROCEDURE dbo.pc_allergy_picklist_admin_category_add_search
  @limit        INT             = NULL
  ,@drug_db     CHAR(1)         = NULL
  ,@category    VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  IF (@drug_db = 'M')
  BEGIN
    EXEC dbo.pc_vantagerx_allergy_picklist_admin_category_add_search
      @limit = @limit
      ,@category = @category;
  END;

  ELSE IF (@drug_db = 'F')
  BEGIN
    EXEC dbo.pc_fdb_allergy_picklist_admin_category_add_search
      @limit = @limit
      ,@category = @category;
  END;
  ELSE IF (@drug_db = '1')
  BEGIN
    EXEC dbo.pc_fdb_ca_allergy_picklist_admin_category_add_search
      @limit = @limit
      ,@category = @category;
  END;

  RETURN;
END;