USE [ibex_archive]
IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND TABLE_NAME = 'QcprProduct'))
BEGIN
	CREATE TABLE [dbo].[QcprProduct](
	[QcprProductId] [bigint] IDENTITY(1,1) NOT NULL,
	[QcprProcedureId] [bigint] NOT NULL,
	[Code] [varchar](250) NULL,
	[Name] [varchar](250) NULL,
	[DDID] [varchar](250) NULL,
	[GPI] [varchar](250) NULL,
	[Form] [varchar](250) NULL,
	[FormInterface] [varchar](250) NULL,
	[Strength] [varchar](250) NULL,
	[Interface] [varchar](250) NULL,
	[ConcentrationName] [varchar](250) NULL,
	 CONSTRAINT [PK_QcprProduct] PRIMARY KEY CLUSTERED 
	(
		[QcprProductId] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
	) ON [PRIMARY]
END
