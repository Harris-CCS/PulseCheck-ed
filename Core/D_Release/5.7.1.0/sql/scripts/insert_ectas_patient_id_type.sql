IF NOT EXISTS (select 1 from patient_id_type where type = 'ectas') BEGIN
	insert into patient_id_type(type, type_desc, type_desc_short, status)
	Values('ectas', 'eCTAS', 'eCTAS', 'A')
END
