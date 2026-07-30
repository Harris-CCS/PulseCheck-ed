USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_drug_info_get') DROP PROCEDURE pc_drug_info_get;
GO

CREATE PROCEDURE dbo.pc_drug_info_get
  @drug_db              CHAR(1)         = NULL
  ,@limit               INT             = 100
  ,@ndc_codes           VARCHAR(MAX)    = NULL
  ,@brand               VARCHAR(MAX)    = NULL
  ,@formulation_id      VARCHAR(MAX)    = NULL
  ,@med_name_id         VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF (@drug_db = 'M')
    EXEC dbo.pc_vantagerx_drug_info_get
      @limit = @limit
      ,@ndc_codes = @ndc_codes
      ,@brand = @brand
      ,@formulation_id = @formulation_id
      ,@med_name_id = @med_name_id;

  ELSE IF (@drug_db = 'F')
    EXEC dbo.pc_fdb_drug_info_get
      @limit = @limit
      ,@ndc_codes = @ndc_codes
      ,@brand = @brand
      ,@formulation_id = @formulation_id
      ,@med_name_id = @med_name_id;
  ELSE IF (@drug_db = '1')
    EXEC dbo.pc_fdb_ca_drug_info_get
      @limit = @limit
      ,@ndc_codes = @ndc_codes
      ,@brand = @brand
      ,@formulation_id = @formulation_id
      ,@med_name_id = @med_name_id;

  RETURN;
END;