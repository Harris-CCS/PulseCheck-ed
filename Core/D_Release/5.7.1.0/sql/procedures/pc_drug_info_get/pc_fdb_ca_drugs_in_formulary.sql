USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_drugs_in_formulary') DROP PROCEDURE pc_fdb_ca_drugs_in_formulary;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_drugs_in_formulary
  @site          VARCHAR(MAX) = NULL
  ,@drug_ids     VARCHAR(MAX) = NULL
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @rxexact   CHAR(1), @rxinpat   CHAR(1), @rxoutpat  CHAR(1), @rxpyxis   CHAR(1)
  DECLARE @medexact  CHAR(1), @medinpat  CHAR(1), @medoutpat CHAR(1), @medpyxis  CHAR(1)
  
  SELECT
    @rxexact   = rxexactmatch,
    @rxinpat   = rxinpat,
    @rxoutpat  = rxoutpat,
    @rxpyxis   = rxpyxis,
    @medexact  = medexactmatch,
    @medinpat  = medinpat,
    @medoutpat = medoutpat,
    @medpyxis  = medpyxis
  FROM ibex..org WHERE site=@site
  
  -- create an empty table
  SELECT TOP 1
    brand
  INTO #brands
  FROM ibex..frm
  WHERE brand=''
  DELETE FROM #brands
    
  if ( @rxexact = 'Y' ) BEGIN
    INSERT INTO #brands
    SELECT
      brand
    FROM ibex..frm
    WHERE site = @site
      AND ( inpat=@rxinpat OR outpat=@rxoutpat OR pyxis=@rxpyxis )
      AND dnum IN (SELECT * FROM split(@drug_ids, ','))
  END
  ELSE IF ( @rxinpat = 'Y' OR @rxoutpat = 'Y' OR @rxpyxis = 'Y') BEGIN
    INSERT INTO #brands
    SELECT DISTINCT
      brand
    FROM ibex..frm
    LEFT JOIN ibex..fdb_ca_brand_name ON fdb_ca_brand_name.ROUTED_GEN_ID = frm.dnum
    WHERE site = @site
      AND ( frm.inpat=@rxinpat OR frm.outpat=@rxoutpat OR frm.pyxis=@rxpyxis )
      AND PC_ROUTED_GEN_ID IN (SELECT * FROM split(@drug_ids, ','))
    ORDER BY brand
  END
  ELSE BEGIN
    INSERT INTO #brands
    SELECT DISTINCT
      brand_name AS brand
    FROM ibex..fdb_ca_brand_name
    WHERE PC_ROUTED_GEN_ID IN (SELECT * FROM split(@drug_ids, ','))
    ORDER BY brand_name
  END

  if ( @medexact = 'Y' ) BEGIN
    INSERT INTO #brands
    SELECT
      brand
    FROM ibex..frm
    WHERE site = @site
      AND ( inpat=@medinpat OR outpat=@medoutpat OR pyxis=@medpyxis )
      AND dnum IN (SELECT * FROM split(@drug_ids, ','))
  END
  ELSE IF ( @medinpat = 'Y' OR @medoutpat = 'Y' OR @medpyxis = 'Y') BEGIN
    INSERT INTO #brands
    SELECT DISTINCT
      brand
    FROM ibex..frm
    LEFT JOIN ibex..fdb_ca_brand_name ON fdb_ca_brand_name.PC_ROUTED_GEN_ID = frm.dnum
    WHERE site = @site
      AND ( frm.inpat=@medinpat OR frm.outpat=@medoutpat OR frm.pyxis=@medpyxis )
      AND PC_ROUTED_GEN_ID IN (SELECT * FROM split(@drug_ids, ','))
    ORDER BY brand
  END
  ELSE BEGIN
    INSERT INTO #brands
    SELECT DISTINCT
      brand_name AS brand
    FROM ibex..fdb_ca_brand_name
    WHERE  PC_ROUTED_GEN_ID IN (SELECT * FROM split(@drug_ids, ','))
    ORDER BY brand
  END
 
  SELECT DISTINCT
    brand
  FROM #brands
  ORDER BY brand

  RETURN;
  
END;
