IF NOT EXISTS(select * from information_schema.columns where table_name = 'rxl' and column_name = 'cat')
	ALTER TABLE rxl ADD cat VARCHAR(50)
else
	ALTER TABLE rxl alter column cat VARCHAR(50)