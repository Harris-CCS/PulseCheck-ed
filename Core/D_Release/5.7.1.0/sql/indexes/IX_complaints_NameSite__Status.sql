USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_complaints_NameSite]    Script Date: 9/5/2018 11:14:59 AM ******/
CREATE NONCLUSTERED INDEX [IX_complaints_NameSite] ON [dbo].[complaints]
(
	[name] ASC,
	[site] ASC
)
INCLUDE ( 	[status]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

