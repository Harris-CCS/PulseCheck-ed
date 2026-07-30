IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'authorization_codes'))
BEGIN
	CREATE TABLE [dbo].[authorization_codes](
		[authorization_code_id] [int] IDENTITY(1,1) NOT NULL,
		[authorization_code] [varchar](20) NULL,
		[expiration_date] [datetime] NOT NULL,
		[user_account_id] [varchar](20) NULL
	) ON [PRIMARY]
end
