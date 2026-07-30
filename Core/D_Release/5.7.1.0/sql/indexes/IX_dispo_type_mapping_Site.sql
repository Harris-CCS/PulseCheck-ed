USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_dispo_type_mapping_Site]    Script Date: 8/29/2018 4:27:29 PM ******/
CREATE NONCLUSTERED INDEX [IX_dispo_type_mapping_Site] ON [dbo].[dispo_type_mapping]
(
	[site] ASC
)
INCLUDE ( 	[dispo_type],
	[dispo]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

