USE [IBEX]
GO

/****** Object:  Index [IX_drug_code_systems_Codesystemid]    Script Date: 9/7/2018 11:38:33 AM ******/
CREATE NONCLUSTERED INDEX [IX_drug_code_systems_Codesystemid] ON [dbo].[drug_code_systems]
(
	[code_system_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

