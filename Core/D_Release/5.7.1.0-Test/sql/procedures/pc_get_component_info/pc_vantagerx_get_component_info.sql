USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_component_info') DROP PROCEDURE pc_vantagerx_get_component_info;
GO

CREATE PROCEDURE dbo.pc_vantagerx_get_component_info
  @drugs VARCHAR(MAX) = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT multum_drug_id.drug_id, multum_drug_name.drug_name
  INTO #cname
  FROM vantagerx..multum_drug_name
	left join vantagerx..multum_drug_id on multum_drug_id.drug_synonym_id = multum_drug_name.drug_synonym_id
	left join vantagerx..multum_combination_drug on multum_drug_id.drug_id = multum_combination_drug.member_drug_id
  WHERE multum_combination_drug.drug_id IN (select * from dbo.split(@drugs, ','))

  SELECT multum_drug_id.drug_id, multum_drug_name.drug_name
  INTO #dname
  FROM vantagerx..multum_drug_name
	left join vantagerx..multum_drug_id on multum_drug_id.drug_synonym_id = multum_drug_name.drug_synonym_id
  WHERE drug_id IN (select * from dbo.split(@drugs, ','))

  SELECT DISTINCT
    multum_combination_drug.drug_id AS drug,
		CASE WHEN member_drug_id IS NULL THEN multum_combination_drug.drug_id ELSE member_drug_id END AS cdrug,
    drug_name AS name,
	'N' as croot
  INTO #mdrug
  FROM vantagerx..multum_combination_drug
	LEFT JOIN #cname ON member_drug_id = #cname.drug_id
  WHERE multum_combination_drug.drug_id IN (select * from dbo.split(@drugs, ','))
  
  INSERT INTO #mdrug 
  SELECT drug_id, drug_id, drug_name, 'N' as croot
  FROM #dname where #dname.drug_id NOT IN (SELECT drug FROM #mdrug)   
  SELECT * FROM #mdrug
    
  RETURN;
END;