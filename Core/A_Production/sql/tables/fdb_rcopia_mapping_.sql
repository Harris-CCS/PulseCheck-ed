IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'fdb_rcopia_mapping')
BEGIN

USE [ibex]

/****** Object:  Table [dbo].[fdb_rcopia_mapping]    Script Date: 9/21/2017 10:23:26 AM ******/
SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

SET ANSI_PADDING ON

CREATE TABLE [dbo].[fdb_rcopia_mapping](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[ndc] [varchar](11) NOT NULL,
	[rcopia] [varchar](50) NOT NULL,
 CONSTRAINT [PK_fdb_rcopia_mapping] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

SET ANSI_PADDING OFF

/****** Object:  Index [NPK_fdb_ndc_unique]    Script Date: 9/21/2017 10:23:46 AM ******/
CREATE UNIQUE NONCLUSTERED INDEX [NPK_fdb_ndc_unique] ON [dbo].[fdb_rcopia_mapping]
(
	[ndc] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

END;

