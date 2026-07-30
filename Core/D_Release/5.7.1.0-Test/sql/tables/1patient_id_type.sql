/****** Object:  Table [dbo].[patient_id_type]    Script Date: 4/27/2017 11:04:09 AM ******/
IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'patient_id_type')
BEGIN

CREATE TABLE [dbo].[patient_id_type](
	[patient_id_type_id] [int] IDENTITY(1,1) NOT NULL,
	[type] [varchar](10) NOT NULL,
	[type_desc] [varchar](80) NOT NULL,
	[type_desc_short] [varchar](10) NULL,
	[status] [char](1) NOT NULL,
 CONSTRAINT [PK_patient_id_type] PRIMARY KEY CLUSTERED 
(
	[patient_id_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY],
 CONSTRAINT [type_id_type] UNIQUE NONCLUSTERED 
(
	[patient_id_type_id] ASC,
	[type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
) ON [PRIMARY]

END;
