USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_drs_Rcopiausername__Site]    Script Date: 9/13/2018 12:39:42 PM ******/
CREATE NONCLUSTERED INDEX [IX_drs_Rcopiausername__Site] ON [dbo].[drs]
(
	[rcopia_username] ASC
)
INCLUDE ( 	[site]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

