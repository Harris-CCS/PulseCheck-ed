USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_med_details_IbexLosecsSite]    Script Date: 9/4/2018 3:25:54 PM ******/
CREATE NONCLUSTERED INDEX [IX_med_details_IbexLosecsSite] ON [dbo].[med_details]
(
	[ibex] ASC,
	[losecs] ASC,
	[site] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

