IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND  TABLE_NAME = 'rcopia_erx_log')) 
BEGIN
  CREATE TABLE [dbo].[rcopia_erx_log](
    [id] [int] IDENTITY(1,1) NOT NULL,
    [timestamp] [datetime2](7) NOT NULL CONSTRAINT [DF_log_event_date]  DEFAULT (getdate()),
    [ibex] [char](14) NOT NULL,
    [rcopia] [varchar](20) NOT NULL,
    [command] [varchar](100) NOT NULL,
    [status] [char](1) NOT NULL,
    [xml_sent] [varchar](max) NOT NULL,
    [xml_received] [varchar](max) NOT NULL,
   CONSTRAINT [PK_rcopia_erx_log] PRIMARY KEY CLUSTERED 
  (
    [id] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
  ) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
