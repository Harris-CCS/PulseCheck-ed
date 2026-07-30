USE [ibex]
GO

IF EXISTS(select * FROM sys.views where name = 'basic_user_vw') BEGIN DROP VIEW [api].[holding_areas_vw] END
GO

CREATE VIEW [api].[holding_areas_vw] AS
	SELECT site, dept, ward, name FROM ward WHERE status IN ('A', 'D') AND type = 'H'


