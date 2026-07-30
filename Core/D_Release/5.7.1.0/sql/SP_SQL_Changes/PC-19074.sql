IF NOT EXISTS(select COLUMN_NAME from information_schema.columns where table_name = 'rul' and column_name = 'haslinkedgroup')
BEGIN
  ALTER TABLE rul ADD haslinkedgroup VARCHAR(1)
END
