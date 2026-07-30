USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_vantagerx_get_drug_info_by_rcopia_id') DROP PROCEDURE pc_vantagerx_get_drug_info_by_rcopia_id;
GO

CREATE PROCEDURE dbo.pc_vantagerx_get_drug_info_by_rcopia_id
  @rcopia_id            VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT DISTINCT
    rh.*,
    md.brand_description AS md_brand,
    md.main_multum_drug_code AS form_id,
    md.dose_form_description AS md_dose,
    vantagerx_ndc_info.strength AS md_strength,
    md.route_description AS md_route,
    md.drug_id
  FROM ibex..rcopia_drug_history AS rh
  LEFT JOIN vantagerx..ndc_denorm AS md ON rh.source_ndc=md.ndc_code OR rh.drug_ndc=md.ndc_code
  LEFT JOIN ibex..vantagerx_ndc_info ON vantagerx_ndc_info.ndc=md.ndc_code
  WHERE rh.patient_rcopia IN (SELECT * FROM split(@rcopia_id, ','))
  ORDER BY rh.fill_date DESC

  RETURN;
END;
