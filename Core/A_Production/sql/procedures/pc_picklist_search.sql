USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_picklist_search') DROP PROCEDURE pc_picklist_search;
GO

CREATE PROCEDURE dbo.pc_picklist_search
  @picklist_type    CHAR(1)         = NULL
  ,@site            TINYINT         = NULL
  ,@limit           INT             = NULL
  ,@name            VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  IF (@picklist_type = 'A')
    EXEC dbo.pc_alg_picklist_search
      @site = @site
      ,@limit = @limit
      ,@name = @name;
  
  IF (@picklist_type = 'M')
    EXEC dbo.pc_med_picklist_search
      @site = @site
      ,@limit = @limit
      ,@name = @name;

  RETURN;
END;