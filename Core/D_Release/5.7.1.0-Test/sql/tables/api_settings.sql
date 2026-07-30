IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'api_settings'))
BEGIN
	CREATE TABLE [dbo].[api_settings](
		[id] [int] IDENTITY(1,1) NOT NULL,
		[api_major_version] [int] NOT NULL,
		[api_minor_version] [int] NOT NULL,
		[id_server_base_address] [varchar](255) NOT NULL,
		[api_base_address] [varchar](255) NOT NULL,
		[active] [bit] NOT NULL,
	 CONSTRAINT [PK_api_settings] PRIMARY KEY CLUSTERED 
	(
		[id] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]


	SET ANSI_PADDING OFF

	ALTER TABLE [dbo].[api_settings] ADD  CONSTRAINT [DF_api_settings_active]  DEFAULT ((1)) FOR [active]
END