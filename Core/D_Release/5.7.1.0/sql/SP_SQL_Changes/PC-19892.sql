IF NOT EXISTS(
    SELECT *
    FROM sys.columns 
    WHERE Name      = N'indication'
      AND Object_ID = Object_ID(N'grp'))
BEGIN
	ALTER TABLE grp ADD indication varchar(10)
END
