IF NOT EXISTS(select * from information_schema.columns where table_name = 'med' and column_name = 'indication')
        ALTER TABLE med ADD indication VARCHAR(80)
ELSE
        ALTER TABLE med ALTER COLUMN indication VARCHAR(80)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'med' and column_name = 'combo')
        ALTER TABLE med ADD combo VARCHAR(20)
ELSE
        ALTER TABLE med ALTER COLUMN combo VARCHAR(20)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'med' and column_name = 'data_source')
        ALTER TABLE med ADD data_source char(1)
