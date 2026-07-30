USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_patient_update_id') DROP PROCEDURE pc_patient_update_id;
GO

CREATE PROCEDURE pc_patient_update_id 
	@ibex varchar(14),
	@site tinyint,
	@patient_id varchar(80),
	@patient_id_type_id int = null,
	@type varchar(10) = null
AS
BEGIN
	SET NOCOUNT ON;

	if @patient_id_type_id is null begin
		select @patient_id_type_id = patient_id_type_id 
		from patient_id_type
		where type = @type
	end

	MERGE INTO patient_id as t
	USING (
		SELECT @ibex, @patient_id_type_id, @patient_id
	) as s(ibex, patient_id_type_id, patient_id) 
	ON t.ibex = s.ibex and t.patient_id_type_id = s.patient_id_type_id
	WHEN NOT MATCHED THEN
		insert(ibex, site, patient_id_type_id, patient_id)
		values(@ibex, @site, @patient_id_type_id, @patient_id)
	WHEN MATCHED THEN
		update set t.patient_id = s.patient_id
	;
END
