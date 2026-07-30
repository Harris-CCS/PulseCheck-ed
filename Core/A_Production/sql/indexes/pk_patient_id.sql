USE [IBEX]
GO

/****** Object:  Index [PK_patient_id_type]    Script Date: 8/27/2018 2:49:11 PM ******/
ALTER TABLE [dbo].[patient_id_type] ADD  CONSTRAINT [PK_patient_id_type] PRIMARY KEY CLUSTERED 
(
	[patient_id_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

