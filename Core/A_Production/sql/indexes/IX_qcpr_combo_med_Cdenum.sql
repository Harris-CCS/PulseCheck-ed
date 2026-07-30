USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_qcpr_combo_med_Cdenum]    Script Date: 8/30/2018 12:54:02 PM ******/
CREATE NONCLUSTERED INDEX [IX_qcpr_combo_med_Cdenum] ON [dbo].[QCPR_combo_med]
(
	[cde_num] ASC
)
INCLUDE ( 	[QCPR_product_code],
	[QCPR_procedure_code]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

