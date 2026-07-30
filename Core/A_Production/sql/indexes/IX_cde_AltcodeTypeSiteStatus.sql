USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_cde_AltcodeTypeSiteStatus]    Script Date: 8/31/2018 10:21:53 AM ******/
CREATE NONCLUSTERED INDEX [IX_cde_AltcodeTypeSiteStatus] ON [dbo].[cde]
(
	[altcode] ASC,
	[type] ASC,
	[site] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

