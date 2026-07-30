USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_auth_failures_IbexUsrSignatureoverrideType]    Script Date: 8/31/2018 9:29:05 AM ******/
CREATE NONCLUSTERED INDEX [IX_auth_failures_IbexUsrSignatureoverrideType] ON [dbo].[auth_failures]
(
	[ibex] ASC,
	[usr] ASC,
	[signature_override] ASC,
	[type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

