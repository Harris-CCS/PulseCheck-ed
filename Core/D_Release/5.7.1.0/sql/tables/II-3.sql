IF NOT EXISTS(select * from information_schema.columns where table_name = 'med' and column_name = 'iv_edit')
    ALTER TABLE ibex..med ADD iv_edit CHAR(1)
