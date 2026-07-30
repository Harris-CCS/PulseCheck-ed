USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_formulary_drug_ids_get') DROP PROCEDURE pc_formulary_drug_ids_get;
GO

CREATE PROCEDURE dbo.pc_formulary_drug_ids_get
  @site     TINYINT   = NULL
  ,@inpat   CHAR(1)   = NULL
  ,@outpat  CHAR(1)   = NULL
  ,@pyxis   CHAR(1)   = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT
    DISTINCT
    dnum
  FROM
    ibex..frm
  WHERE
    (
      @site IS NULL
      OR site = @site
    )
    AND (
      dnum <> ''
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