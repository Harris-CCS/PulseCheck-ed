USE [IBEX]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[AddDevice]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[AddDevice] END
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 10/31/2017
-- Description:	Check a mobile device's activation code to see if it's valid
-- =============================================
CREATE PROCEDURE [api].[AddDevice]
	-- Add the parameters for the stored procedure here
	@device_id varchar(80),
	@os varchar(20),
	@os_version varchar(10),
	@manufacturer varchar(50),
	@model varchar(50),
	@friendly_name varchar(50)
AS
BEGIN
	insert into mobile_device(device_id, os, os_version, manufacturer, model, authorized, friendly_name)
	values(@device_id, @os, @os_version, @manufacturer, @model, 1, @friendly_name)

	select SCOPE_IDENTITY()
END
