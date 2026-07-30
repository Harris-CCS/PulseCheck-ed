CREATE TRIGGER TR_medication_indication_U ON dbo.medication_indication FOR INSERT, UPDATE AS
BEGIN

  INSERT INTO dbo.medication_indication_history (status_id, site, code, description, status, position, modified_user, modified_date)

  SELECT id, site, code, description, status, position, modified_user, modified_date FROM inserted

END;
