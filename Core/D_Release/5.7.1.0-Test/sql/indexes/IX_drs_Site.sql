USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_drs_Site]    Script Date: 8/30/2018 8:37:16 AM ******/
CREATE NONCLUSTERED INDEX [IX_drs_Site] ON [dbo].[drs]
(
	[site] ASC
)
INCLUDE ( 	[num],
	[status],
	[init],
	[first],
	[last]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

