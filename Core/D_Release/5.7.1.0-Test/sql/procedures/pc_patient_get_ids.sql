USE [ibex]
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_patient_get_ids') DROP PROCEDURE pc_patient_get_ids;
GO

create PROCEDURE pc_patient_get_ids
        @ibex varchar(14)
AS
BEGIN
        SET NOCOUNT ON;

        SELECT patient_id_type_id, patient_id
        from patient_id
        where ibex = @ibex
END
