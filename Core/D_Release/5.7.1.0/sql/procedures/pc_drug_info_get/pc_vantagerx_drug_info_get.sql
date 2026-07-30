USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_drug_info_get') DROP PROCEDURE pc_vantagerx_drug_info_get;
GO

CREATE PROCEDURE dbo.pc_vantagerx_drug_info_get
  @limit                INT             = 100
  ,@ndc_codes           VARCHAR(MAX)    = NULL
  ,@brand               VARCHAR(MAX)    = NULL
  ,@formulation_id      VARCHAR(MAX)    = NULL
  ,@med_name_id         VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT
    TOP (@limit)
    ndc_code AS ndc
    ,main_multum_drug_code AS multum
    ,(brand_description + ' ' + product_strength_description + ' ' + dose_form_description) as long_brand
    ,vantagerx_ndc_info.strength AS strength
    ,dose_form_description AS dose_form
    ,route_description AS route
    ,brand_description AS brand
    ,brand_description AS med_name
    ,brand_description AS alg_name
    ,ndc_denorm.drug_id AS drug
    ,ndc_denorm.drug_id AS med_drug_id
    ,ndc_denorm.drug_id AS alg_drug_id
    ,active_ingredient AS active
    ,csa_schedule AS dea_schedule
    ,vantagerx_ndc_info.days_obsolete
    ,CASE WHEN vantagerx_ndc_info.days_obsolete > 0 THEN 'Y' ELSE 'N' END AS obsolete
    ,CASE WHEN otc_status = 'T' THEN 'O' ELSE 'R' END AS rx_otc
    ,gbo AS generic
    ,(
      SELECT
        TOP 1 multum_category_id
      FROM
        vantagerx..multum_category_drug_xref
      WHERE
        ndc_denorm.drug_id = multum_category_drug_xref.drug_id
    ) AS drugcat
  FROM 
    vantagerx..ndc_denorm
    LEFT JOIN ibex..vantagerx_ndc_info ON vantagerx_ndc_info.ndc = ndc_denorm.ndc_code
  WHERE
    (
      @ndc_codes IS NULL
      OR ndc_code IN(SELECT * FROM split(@ndc_codes, ','))
    )
    AND
    (
      @brand IS NULL
      OR ( brand_description = @brand AND vantagerx_ndc_info.base_ndc = 1 )
    )
    AND
    (
      @formulation_id IS NULL
      OR ( main_multum_drug_code = @formulation_id AND vantagerx_ndc_info.base_ndc = 1 )
    )
    AND
    (
      @med_name_id IS NULL
      OR ( drug_id = @med_name_id AND vantagerx_ndc_info.base_ndc = 1 )
    )
  ORDER BY
    brand_description
    ,dose_form_description
    ,product_strength_description
    ,days_obsolete
  ;

  RETURN;
END;