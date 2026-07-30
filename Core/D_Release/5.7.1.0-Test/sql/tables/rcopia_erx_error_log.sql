IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'rcopia_erx_error_log')
BEGIN
USE [ibex]

SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

SET ANSI_PADDING ON

CREATE TABLE [dbo].[rcopia_erx_error_log](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[order_number] [int] NOT NULL,
	[status] [char](1) NOT NULL,
	[step] [varchar](10) NULL,
	[message] [varchar](max) NULL,
	[stack_trace] [varchar](max) NULL,
 CONSTRAINT [PK_rcopia_erx_error_log] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

SET ANSI_PADDING OFF

END;

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rcopia_erx_error_log' and column_name = 'command')
	ALTER TABLE rcopia_erx_error_log ADD command VARCHAR(100)
