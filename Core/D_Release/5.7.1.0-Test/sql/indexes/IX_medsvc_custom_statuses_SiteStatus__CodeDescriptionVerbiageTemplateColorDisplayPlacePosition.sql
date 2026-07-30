USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_medsvc_custom_statuses_SiteStatus__CodeDescriptionVerbiageTemplateColorDisplayPlacePosition]    Script Date: 8/31/2018 8:36:09 AM ******/
CREATE NONCLUSTERED INDEX [IX_medsvc_custom_statuses_SiteStatus__CodeDescriptionVerbiageTemplateColorDisplayPlacePosition] ON [dbo].[medsvc_custom_statuses]
(
	[site] ASC,
	[status] ASC
)
INCLUDE ( 	[code],
	[description],
	[verbiage],
	[template],
	[color],
	[display],
	[place],
	[position]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

