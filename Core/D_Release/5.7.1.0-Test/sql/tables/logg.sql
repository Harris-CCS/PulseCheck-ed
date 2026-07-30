IF NOT EXISTS(select * from information_schema.columns where table_name = 'logg' and column_name = 'data_source')
        ALTER TABLE logg ADD data_source char(1)
