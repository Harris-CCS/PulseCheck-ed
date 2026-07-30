CREATE INDEX XIE1ndc_denorm ON dbo.ndc_denorm(drug_id, j_code, main_multum_drug_code, ndc_code, strength_num, unit_dose_code) INCLUDE([brand_description]) 
GO 
CREATE INDEX [IX_ndc_denorm_brand_description] [dbo].[ndc_denorm] ([brand_description]) INCLUDE ([drug_id]) 
GO 
CREATE CLUSTERED INDEX ndc_code ON dbo.ndc_denorm (ndc_code ASC); 
GO 