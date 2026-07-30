USE [ibex_archive]
IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'QcprProcedure'))
BEGIN
	CREATE TABLE [dbo].[QcprProcedure](
	[QcprProcedureId] [bigint] IDENTITY(1,1) NOT NULL,
	[QcprImportId] [bigint] NULL,
	[SiteId] [tinyint] NULL,
	[Code] [varchar](250) NULL,
	[Name] [varchar](250) NULL,
	[Facility] [varchar](250) NULL,
	[Interface] [varchar](250) NULL,
	 CONSTRAINT [PK_QcprImportData] PRIMARY KEY CLUSTERED 
	(
		[QcprProcedureId] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]
END
