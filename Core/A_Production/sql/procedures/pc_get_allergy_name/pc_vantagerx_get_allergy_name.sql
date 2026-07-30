USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_allergy_name') DROP PROCEDURE pc_vantagerx_get_allergy_name;
GO

CREATE PROCEDURE [dbo].[pc_vantagerx_get_allergy_name]
  @id VARCHAR(MAX) = NULL,
  @type VARCHAR(5) = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  IF @TYPE = 'drug' BEGIN
	  SELECT DISTINCT 
		  brand_description as name,
		  drug_id as alg_drug_id,
		  brand_description as med_name,
		  drug_id as med_drug_id
    INTO #temp_drugs
	  FROM vantagerx..ndc_denorm
	  WHERE drug_id = @id
	
    INSERT INTO #temp_drugs
		SELECT distinct
		  multum_drug_name.drug_name as name,
		  drug_id as alg_drug_id,
			'' as med_name,
			'' as med_drug_id
		FROM vantagerx..multum_drug_name left join vantagerx..multum_drug_id
		  on multum_drug_name.drug_synonym_id = multum_drug_id.drug_synonym_id
		WHERE drug_id = @id

    select * from #temp_drugs
  END
  ELSE IF @TYPE = 'cat' BEGIN
		SELECT category_description_plural as name
		FROM vantagerx..alr_category
		WHERE alr_category_id = @id
  END
  ELSE IF @TYPE = 'class' BEGIN
		SELECT class_description as name 
		FROM vantagerx..alr_class
		WHERE class_id = @id
  END

  RETURN;
END;