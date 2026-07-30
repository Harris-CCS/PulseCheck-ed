USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_current_meds_picklist_admin_search') DROP PROCEDURE pc_current_meds_picklist_admin_search;
GO

CREATE PROCEDURE dbo.pc_current_meds_picklist_admin_search
  @site             TINYINT         = NULL
  ,@limit           INT             = 100
  ,@ndc             VARCHAR(MAX)    = NULL
  ,@med_name        VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  IF (@med_name IS NOT NULL) BEGIN
    ( SELECT DISTINCT TOP (@limit)
        pl.med_name as med_name
        ,'' AS ndc
      FROM
        ibex..med_picklist AS pl
      WHERE
        pl.site = @site
        AND pl.med_name LIKE (SELECT * FROM escape_sql(@med_name))  + '%' ESCAPE '\'
      UNION
      SELECT DISTINCT TOP (@limit)
        pl.alt_name med_name
        ,'' AS ndc
      FROM
        ibex..med_picklist AS pl
      WHERE
        pl.site = @site
        AND pl.alt_name LIKE (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\'
    ) order by med_name
        

  END
  IF (@ndc IS NOT NULL ) BEGIN
    SELECT TOP (@limit)
      pl.ndc AS pl_ndc
      ,pl.*
    FROM
      ibex..med_picklist AS pl
    WHERE
      pl.site = @site
      AND pl.ndc like '%' + (SELECT * FROM escape_sql(@ndc)) + '%' ESCAPE '\'
    ORDER BY pl.ndc;
  END
  RETURN;
END; 