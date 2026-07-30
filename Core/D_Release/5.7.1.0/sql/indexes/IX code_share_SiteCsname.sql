USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX code_share_SiteCsname]    Script Date: 9/6/2018 2:42:54 PM ******/
CREATE NONCLUSTERED INDEX [IX code_share_SiteCsname] ON [dbo].[code_share]
(
	[site] ASC,
	[cs_name] ASC
)
INCLUDE ( 	[cs_site]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

