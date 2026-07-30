/****** Object:  Table [dbo].[site_patient_id_map]    Script Date: 4/27/2017 11:03:10 AM ******/
IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'site_patient_id_map')
BEGIN

CREATE TABLE [dbo].[site_patient_id_map](
	[site] [tinyint] NOT NULL,
	[patient_id_type_id] [int] NOT NULL,
 CONSTRAINT [type_id_site] UNIQUE NONCLUSTERED 
(
	[patient_id_type_id] ASC,
	[site] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

ALTER TABLE [dbo].[site_patient_id_map]  WITH CHECK ADD  CONSTRAINT [FK_site_patient_id_map_patient_id_type] FOREIGN KEY([patient_id_type_id])
REFERENCES [dbo].[patient_id_type] ([patient_id_type_id])
ON DELETE CASCADE;

ALTER TABLE [dbo].[site_patient_id_map] CHECK CONSTRAINT [FK_site_patient_id_map_patient_id_type];

END;