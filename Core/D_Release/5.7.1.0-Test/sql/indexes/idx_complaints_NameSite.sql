USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [idx_complaints_NameSite]    Script Date: 8/27/2018 4:07:53 PM ******/
CREATE NONCLUSTERED INDEX [idx_complaints_NameSite] ON [dbo].[complaints]
(
	[name] ASC,
	[site] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

