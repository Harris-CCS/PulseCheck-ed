/****** Object:  Table [dbo].[patient_id]    Script Date: 4/27/2017 11:05:14 AM ******/
IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'patient_id')
BEGIN

CREATE TABLE [dbo].[patient_id](
	[patient_id_id] [int] IDENTITY(1,1) NOT NULL,
	[ibex] [char](14) NOT NULL,
	[site] [tinyint] NOT NULL,
	[patient_id_type_id] [int] NOT NULL,
	[patient_id] [varchar](80) NOT NULL,
 CONSTRAINT [type_id_ibex] UNIQUE NONCLUSTERED 
(
	[patient_id_type_id] ASC,
	[ibex] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

ALTER TABLE [dbo].[patient_id]  WITH CHECK ADD  CONSTRAINT [FK_patient_id_patient_id_type] FOREIGN KEY([patient_id_type_id])
REFERENCES [dbo].[patient_id_type] ([patient_id_type_id])
ON DELETE CASCADE;

ALTER TABLE [dbo].[patient_id] CHECK CONSTRAINT [FK_patient_id_patient_id_type];

END;
