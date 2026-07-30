IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'rxcui')
  ALTER TABLE rx ADD rxcui int
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'med_details' and column_name = 'rxcui')
  ALTER TABLE med_details ADD rxcui int