USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_formulary_search') DROP PROCEDURE pc_formulary_search;
GO

CREATE PROCEDURE dbo.pc_formulary_search
  @site       TINYINT       = NULL
  ,@limit     INT           = 100
  ,@ndc       VARCHAR(MAX)  = NULL
  ,@hosp_id   VARCHAR(MAX)  = NULL
  ,@svc       VARCHAR(MAX)  = NULL
  ,@name      VARCHAR(MAX)  = NULL
  ,@inpat     CHAR(1)       = NULL
  ,@outpat    CHAR(1)       = NULL
  ,@pyxis     CHAR(1)       = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT
    DISTINCT
    TOP (@limit)
    ndc
    ,dnum
    ,brand
    ,active
    ,drugcat
    ,svc
    ,aliencode
    ,usradd
    ,[dateadd]
    ,multum
    ,site
    ,inpat
    ,outpat
    ,pyxis
  FROM
    ibex..frm
  WHERE
    (
      @site IS NULL
      OR site = @site
    )
    AND (
      @name IS NULL
      OR (
        brand LIKE '%' + (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
        OR active LIKE '%' + @name + '%'
      )
    )
    AND (
      @ndc IS NULL
      OR ndc LIKE '%' + (SELECT * FROM escape_sql(@ndc)) + '%' ESCAPE '\'
    )
    AND (
      @hosp_id IS NULL
      OR aliencode LIKE '%' + (SELECT * FROM escape_sql(@hosp_id)) + '%' ESCAPE '\'
    )
    AND (
      @svc IS NULL
      OR svc = @svc
    )
    AND (
      @inpat IS NULL
      OR inpat = @inpat
    )
    AND (
      @outpat IS NULL
      OR outpat = @outpat
    )
    AND (
      @pyxis IS NULL
      OR pyxis = @pyxis
    );

  RETURN;
END;