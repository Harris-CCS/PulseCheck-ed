if not exists (select id from code_systems where name = 'NACRS')
begin

INSERT INTO code_systems values('NACRS', '', 'NACRS Codes')

end