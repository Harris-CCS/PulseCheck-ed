IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'master_settings'))
BEGIN
	CREATE TABLE [dbo].[master_settings](
		[master_settings_id] [int] IDENTITY(1,1) NOT NULL,
		[setting_key] [varchar](50) NOT NULL,
		[setting_value] [varchar](50) NOT NULL
	) ON [PRIMARY]
END