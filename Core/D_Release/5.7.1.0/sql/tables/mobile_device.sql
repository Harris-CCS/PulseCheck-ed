
IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'mobile_device'))
BEGIN
	CREATE TABLE [dbo].[mobile_device](
		[mobile_device_id] [int] IDENTITY(1,1) NOT NULL,
		[device_id] [varchar](50) NULL,
		[os] [varchar](20) NOT NULL,
		[os_version] [varchar](10) NOT NULL,
		[manufacturer] [varchar](50) NOT NULL,
		[model] [varchar](50) NOT NULL,
		[authorized] [bit] NOT NULL,
		[friendly_name] [varchar](50) NULL,
	 CONSTRAINT [PK_mobile_device] PRIMARY KEY CLUSTERED 
	(
		[mobile_device_id] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]


	SET ANSI_PADDING OFF

	ALTER TABLE [dbo].[mobile_device] ADD  CONSTRAINT [DF_mobile_device_authorized]  DEFAULT ((0)) FOR [authorized]
END