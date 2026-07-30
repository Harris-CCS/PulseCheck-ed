IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'vantagerx_rcopia_mapping')
BEGIN

USE [ibex]

/****** Object:  Table [dbo].[vantagerx_rcopia_mapping]    Script Date: 9/21/2017 10:24:09 AM ******/
SET ANSI_NULLS ON

SET QUOTED_IDENTIFIER ON

SET ANSI_PADDING ON

CREATE TABLE [dbo].[vantagerx_rcopia_mapping](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[ndc] [varchar](11) NOT NULL,
	[rcopia] [varchar](50) NOT NULL,
 CONSTRAINT [PK_vantagerx_rcopia_mapping] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

SET ANSI_PADDING OFF

/****** Object:  Index [NPK_vantagerx_ndc_unique]    Script Date: 9/21/2017 10:24:22 AM ******/
CREATE UNIQUE NONCLUSTERED INDEX [NPK_vantagerx_ndc_unique] ON [dbo].[vantagerx_rcopia_mapping]
(
	[ndc] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

END;
