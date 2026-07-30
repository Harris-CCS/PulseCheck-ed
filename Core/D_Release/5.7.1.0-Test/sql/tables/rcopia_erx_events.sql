IF NOT EXISTS(select * from information_schema.columns where table_name = 'rcopia_erx_events' and column_name = 'event_type')
BEGIN
  ALTER TABLE rcopia_erx_events ADD event_type CHAR(1)
END

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rcopia_erx_events' and column_name = 'action')
BEGIN
   ALTER TABLE rcopia_erx_events ADD action VARCHAR(30)
END
ELSE IF EXISTS(select * from information_schema.columns where table_name = 'rcopia_erx_events' and column_name = 'action')
BEGIN
  ALTER TABLE rcopia_erx_events ALTER COLUMN action VARCHAR (30)
END

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rcopia_erx_events' and column_name = 'reason')
BEGIN
  ALTER TABLE rcopia_erx_events ADD reason VARCHAR(255)
END

IF NOT EXISTS(select COLUMN_NAME from information_schema.columns where table_name = 'rcopia_erx_events' and column_name = 'last_update_date')
BEGIN
  ALTER TABLE rcopia_erx_events ADD last_update_date VARCHAR(24)
END

IF NOT EXISTS (SELECT name FROM sysindexes WHERE name='IX_rcopia_erx_events_RcopiaAction_Event_date') 
BEGIN
CREATE NONCLUSTERED INDEX [IX_rcopia_erx_events_RcopiaAction_Event_date] ON [dbo].[rcopia_erx_events]
(
	[rcopia] DESC,
	[action] ASC
)
INCLUDE ( 	[event_date]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END