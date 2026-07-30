USE [IBEX]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[DeleteDevice]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[DeleteDevice] END
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 10/31/2017
-- Description:	Check a mobile device's activation code to see if it's valid
-- =============================================
CREATE PROCEDURE [api].[DeleteDevice]
	-- Add the parameters for the stored procedure here
	@device_id varchar(80)
AS
BEGIN
	set nocount off;

	delete from mobile_device 
	where device_id = @device_id

	select @@ROWCOUNT
END
