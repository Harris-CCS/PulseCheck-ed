IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'indication')
	ALTER TABLE rx ADD indication VARCHAR(80)
else
	ALTER TABLE rx alter column indication VARCHAR(80)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'duration')
	ALTER TABLE rx ADD duration VARCHAR(80)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'daily_med_mme')
  ALTER TABLE rx ADD daily_med_mme VARCHAR(10)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'ctl_sub_indication')
  ALTER TABLE rx ADD ctl_sub_indication VARCHAR(10)
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'epcs_token')
  ALTER TABLE rx ADD epcs_token VARCHAR(32)
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_notification_id')
  ALTER TABLE rx ADD erx_notification_id VARCHAR(32)
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_deny_reason_code')
  ALTER TABLE rx ADD erx_deny_reason_code VARCHAR(2)
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_deny_note')
  ALTER TABLE rx ADD erx_deny_note VARCHAR(80)
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_pdmp_code')
  ALTER TABLE rx ADD erx_pdmp_code VARCHAR(30)
  
IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_state')
  ALTER TABLE rx ADD erx_state VARCHAR(32)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_fill')
  ALTER TABLE rx ADD erx_fill VARCHAR(16)

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rx' and column_name = 'erx_notification_sent')
	ALTER TABLE rx ADD erx_notification_sent VARCHAR(1)

IF NOT EXISTS(select COLUMN_NAME from information_schema.columns where table_name = 'rx' and column_name = 'from_erx_notification_id')
  ALTER TABLE rx ADD from_erx_notification_id VARCHAR(32)
		
IF (EXISTS(SELECT 1 FROM sysconstraints WHERE OBJECT_NAME(constid) = 'PK_rx_1' AND OBJECT_NAME(id) = 'rx'))
  ALTER TABLE [dbo].[rx] DROP CONSTRAINT [PK_rx_1]
ALTER TABLE rx ALTER COLUMN order_number BIGINT
ALTER TABLE [dbo].[rx] ADD CONSTRAINT [PK_rx_1] PRIMARY KEY CLUSTERED 
(
	[order_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]