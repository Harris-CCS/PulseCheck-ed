USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_idx_TypeStatusSite]    Script Date: 8/30/2018 10:59:19 AM ******/
CREATE NONCLUSTERED INDEX [IX_idx_TypeStatusSite] ON [dbo].[idx]
(
	[type] ASC,
	[status] ASC,
	[site] ASC
)
INCLUDE ( 	[id],
	[name],
	[misc]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

