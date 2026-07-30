USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_get_ndc_by_formulation_id') DROP PROCEDURE pc_fdb_get_ndc_by_formulation_id;
GO

CREATE PROCEDURE dbo.pc_fdb_get_ndc_by_formulation_id
  @formulation_id INT = NULL
 ,@site INT = NULL
AS
BEGIN
  SELECT TOP 1 ndc
  INTO #info
  FROM ibex..frm
  WHERE multum=@formulation_id AND site=@site
  
  IF (@@ROWCOUNT = 0)
  BEGIN
    INSERT INTO #info
    SELECT Top 1 RMINDC1_NDC_MEDID.NDC
    FROM ibex..fdb_brand_name
    LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = fdb_brand_name.MEDID
    LEFT JOIN fdb..RMINDC1_NDC_MEDID ON RMINDC1_NDC_MEDID.MEDID = fdb_brand_name.MEDID
    LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
    WHERE RMIID1_MED.GCN_SEQNO = @formulation_id
    ORDER BY RNDC14_NDC_MSTR.OBSDTEC, RMINDC1_NDC_MEDID.NDC
  END;
  
  SELECT * FROM #info
  RETURN;
END;