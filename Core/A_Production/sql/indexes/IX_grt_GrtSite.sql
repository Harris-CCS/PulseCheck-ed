USE [IBEX]
GO

/****** Object:  Index [IX_grt_GrtSite]    Script Date: 8/30/2018 3:25:02 PM ******/
DROP INDEX [IX_grt_GrtSite] ON [dbo].[grt]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_grt_GrtSite]    Script Date: 8/30/2018 3:25:02 PM ******/
CREATE NONCLUSTERED INDEX [IX_grt_GrtSite] ON [dbo].[grt]
(
	[grt] ASC,
	[site] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

