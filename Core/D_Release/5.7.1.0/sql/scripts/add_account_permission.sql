if not exists (select 1 from permission where name = 'ACCOUNTS') BEGIN
	insert into permission(name, position, description)
	Values('ACCOUNTS', 124, 'Master Account')
END