CREATE TRIGGER TR_duration_override_U ON dbo.duration_override FOR INSERT, UPDATE AS
BEGIN

  INSERT INTO dbo.duration_override_history (status_id, site, code, description, status, position, modified_user, modified_date)

  SELECT id, site, code, description, status, position, modified_user, modified_date FROM inserted

END;
