USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_message_folders_FolderStatusUseridDirectaddress]    Script Date: 8/30/2018 2:23:33 PM ******/
CREATE NONCLUSTERED INDEX [IX_message_folders_FolderStatusUseridDirectaddress] ON [dbo].[message_folders]
(
	[folder] ASC,
	[status] ASC,
	[user_id] ASC,
	[direct_address] ASC
)
INCLUDE ( 	[id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

