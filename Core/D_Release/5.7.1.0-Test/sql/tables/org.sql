IF NOT EXISTS(select * from information_schema.columns where table_name = 'org' and column_name = 'erx_url2')
  ALTER TABLE org ADD erx_url2 VARCHAR(255)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'org' and column_name = 'erx_url3')
  ALTER TABLE org ADD erx_url3 VARCHAR(255)
