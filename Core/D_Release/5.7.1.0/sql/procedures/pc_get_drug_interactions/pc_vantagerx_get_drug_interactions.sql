USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_drug_interactions') DROP PROCEDURE pc_vantagerx_get_drug_interactions;
GO

CREATE PROCEDURE dbo.pc_vantagerx_get_drug_interactions
  @drugs  VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT DISTINCT *
  INTO #drug_list
  FROM dbo.split(@drugs, ',')

  INSERT INTO #drug_list
  SELECT DISTINCT member_drug_id AS id
  FROM   #drug_list AS t
  JOIN   vantagerx.dbo.multum_combination_drug d
    ON   d.drug_id = t.id


  -- get the initial set of interactions
  SELECT
    drug_id_1 AS drug_1_id,
    drug_id_2 AS drug_2_id,
    int_id,
    severity_id
  INTO #ints
  FROM vantagerx..int_drug_interactions
  WHERE ( drug_id_1 IN (select * from #drug_list) AND drug_id_2 IN (select * from #drug_list) )

  SELECT *
  INTO #base_ints
  FROM #ints

  -- create parent entries based on drug_1_id matches
  INSERT INTO #ints
  SELECT
    drug_id AS drug_1_id,
    drug_2_id,
	int_id,
	severity_id
  FROM #drug_list
  INNER JOIN vantagerx..multum_combination_drug cd ON cd.drug_id = #drug_list.id
  INNER JOIN #base_ints ON #base_ints.drug_1_id = cd.member_drug_id

  -- create parent entries based on drug_2_id matches
  INSERT INTO #ints
  SELECT
    drug_1_id,
    drug_id AS drug_2_id,
	int_id,
	severity_id
  FROM #drug_list
  INNER JOIN vantagerx..multum_combination_drug cd ON cd.drug_id = #drug_list.id
  INNER JOIN #base_ints ON #base_ints.drug_2_id = cd.member_drug_id

  -- insert the swapped set of interactions
  INSERT INTO #ints (drug_1_id, drug_2_id, int_id, severity_id)
  SELECT drug_2_id, drug_1_id, int_id, severity_id
  FROM #ints

  SELECT
    drug_1_id AS drug_id_1,
    drug_2_id AS drug_id_2,
    int_id,
    severity_id
  FROM #ints

  RETURN;
END;