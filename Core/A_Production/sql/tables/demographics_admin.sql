IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'demographics_standards')
BEGIN
CREATE TABLE [dbo].[demographics_standards](
  [id] [int] IDENTITY(1,1) NOT NULL,
  [type] [varchar](2) NOT NULL,
  [code] [varchar](10) NOT NULL,
  [description] [varchar](80) NOT NULL,
  [altcode] [varchar](10) NULL,
  [site] [tinyint] NOT NULL,
  [status] [char](1) NOT NULL DEFAULT ('A'),
  CONSTRAINT Demographics_Standards_UC UNIQUE(type,code,site)
) ON [PRIMARY]
END;

IF NOT EXISTS(SELECT * FROM sys.tables WHERE name = 'demographics_admin_map')
BEGIN
CREATE TABLE [dbo].[demographics_admin_map](
  [id] [int] IDENTITY(1,1) NOT NULL,
  [type] [varchar](2) NOT NULL,
  [code] [varchar](10) NOT NULL,
  [standard_code] [varchar](10) NOT NULL,
  [site] [tinyint] NOT NULL,
  CONSTRAINT Demographics_Map_UC UNIQUE(type,code,site)
) ON [PRIMARY]
END;
