USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_drc_results_IbexTypeSiteNum]    Script Date: 9/4/2018 9:30:25 AM ******/
CREATE NONCLUSTERED INDEX [IX_drc_results_IbexTypeSiteNum] ON [dbo].[drc_results]
(
	[ibex] ASC,
	[site] ASC,
	[num] ASC,
	[type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

