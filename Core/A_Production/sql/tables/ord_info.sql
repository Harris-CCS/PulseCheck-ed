IF NOT EXISTS(select * from information_schema.columns where table_name = 'ord_info' and column_name = 'data_source')
        alter table ord_info add [data_source] char(1) default 'I'
