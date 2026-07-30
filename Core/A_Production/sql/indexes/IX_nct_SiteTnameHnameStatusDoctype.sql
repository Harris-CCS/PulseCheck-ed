USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_nct_SiteTnameHnameStatusDoctype]    Script Date: 8/30/2018 8:48:53 AM ******/
CREATE NONCLUSTERED INDEX [IX_nct_DoctypeHnameTnameStatusSite] ON [dbo].[nct]
(
	[doctype] ASC,
	[hname] ASC,
	[tname] ASC,
	[status] ASC,
	[site] ASC
)
INCLUDE ( 	[num]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO


