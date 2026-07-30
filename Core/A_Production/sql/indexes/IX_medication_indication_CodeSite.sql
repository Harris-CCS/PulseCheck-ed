USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_medication_indication_CodeSite]    Script Date: 8/30/2018 11:56:10 AM ******/
CREATE NONCLUSTERED INDEX [IX_medication_indication_CodeSite] ON [dbo].[medication_indication]
(
	[code] ASC,
	[site] ASC
)
INCLUDE ( 	[description]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

