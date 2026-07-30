USE [ibex]

IF EXISTS(select * FROM sys.views where name = 'basic_user_vw') BEGIN DROP VIEW [api].[basic_user_vw] END
GO

CREATE VIEW [api].[basic_user_vw]
AS
SELECT     dbo.drs.num, dbo.drs.status, dbo.drs.type, dbo.drs.init, dbo.drs.first, dbo.drs.last, dbo.drs.hospid, dbo.drs.subord, dbo.drs.ordonly, dbo.drs.trackfilters, dbo.drs.deptview, dbo.org.site, dbo.org.name as [site_name]
FROM        dbo.drs INNER JOIN
                  dbo.org ON dbo.drs.site = dbo.org.site
