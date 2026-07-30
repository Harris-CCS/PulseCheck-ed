USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_get_component_info') DROP PROCEDURE pc_get_component_info;
GO

CREATE PROCEDURE dbo.pc_get_component_info
  @drug_db   CHAR(1)         = NULL
  ,@drugs    VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF (@drug_db = 'M')
    EXEC  [dbo].[pc_vantagerx_get_component_info]
      @drugs = @drugs;

  RETURN;
END;