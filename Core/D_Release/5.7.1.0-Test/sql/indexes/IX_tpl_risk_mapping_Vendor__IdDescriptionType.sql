USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_tpl_risk_mapping_Vendor__IdDescriptionType]    Script Date: 9/11/2018 9:51:42 AM ******/
CREATE NONCLUSTERED INDEX [IX_tpl_risk_mapping_Vendor__IdDescriptionType] ON [dbo].[tpl_risk_mapping]
(
	[vendor] ASC
)
INCLUDE ( 	[id],
	[description],
	[type]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

