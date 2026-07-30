USE IBEX;
GO

IF OBJECT_ID(N'dbo.pc_interface_trigger_create', N'P') IS NOT NULL DROP PROCEDURE dbo.pc_interface_trigger_create;
GO

CREATE PROCEDURE pc_interface_trigger_create
	@status varchar(20), 
	@ibex char(14), 
	@site tinyint, 
	@interface_type varchar(20), 
	@event_action varchar(30), 
	@event_type varchar(30), 
	@complete_trigger xml, 
	@mime_type varchar(20), 
	@event_user int, 
	@tped_message_id int
AS
BEGIN
	SET NOCOUNT ON;

    INSERT INTO ibex.dbo.interface_events (status, ibex, site, interface_type, event_action, event_type, complete_trigger, mime_type, event_user, tped_message_id) 
	VALUES (@status, @ibex, @site, @interface_type, @event_action, @event_type, @complete_trigger, @mime_type, @event_user, @tped_message_id)
END
