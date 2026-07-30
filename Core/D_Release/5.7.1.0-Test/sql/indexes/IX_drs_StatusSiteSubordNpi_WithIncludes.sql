USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_drs_StatusSiteSubordNpi_WithIncludes]    Script Date: 9/4/2018 12:25:21 PM ******/
CREATE NONCLUSTERED INDEX [IX_drs_StatusSiteSubordNpi_WithIncludes] ON [dbo].[drs]
(
	[status] ASC,
	[site] ASC,
	[subord] ASC,
	[npi] ASC
)
INCLUDE ( 	[num],
	[first],
	[last]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

