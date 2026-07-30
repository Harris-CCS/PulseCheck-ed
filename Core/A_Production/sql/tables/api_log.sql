IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND  TABLE_NAME = 'api_log')) 
BEGIN
	CREATE TABLE [dbo].[api_log](
		[api_log_id] [int] IDENTITY(1,1) NOT NULL,
		[event_date] [datetime2](7) NOT NULL,
		[account_login] [varchar](100) NULL,
		[site] [tinyint] NULL,
		[event_code] [char](1) NOT NULL,
		[reason] [varchar](50) NULL,
		[data_source] [char](1) NULL,
		[ip] [varchar](20) NULL,
	 CONSTRAINT [PK_api_log] PRIMARY KEY CLUSTERED 
	(
		[api_log_id] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]
	
	ALTER TABLE [dbo].[api_log] ADD  CONSTRAINT [DF_api_log_event_date]  DEFAULT (getdate()) FOR [event_date]
END