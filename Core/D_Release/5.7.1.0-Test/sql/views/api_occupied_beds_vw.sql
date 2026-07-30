USE [ibex]
GO

IF EXISTS(select * FROM sys.views where name = 'occupied_beds_vw') BEGIN DROP VIEW [api].[occupied_beds_vw] END
GO

/****** Object:  View [api].[occupied_beds_vw]    Script Date: 7/10/2017 11:21:23 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO



CREATE VIEW [api].[occupied_beds_vw] AS
	SELECT site, dept, ward, bed, ibex FROM pat



