IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND  TABLE_NAME = 'rcopia_refill')) 
BEGIN
  CREATE TABLE [dbo].[rcopia_refill](
    [rcopia_refill_id]   [int] IDENTITY(1,1) NOT NULL,
    [timestamp]          [varchar](24) NULL,
	
	[type]               [varchar](35) NULL,
	[status]             [varchar](35) NULL,
	[notification_id]    [varchar](50) NULL,
	[sysdate]            [char](14) NULL,
	
	[rx_order_number]    [varchar](35) NULL,
	[erx_status]         [varchar](35) NULL,
	[erx_notification_sent] [varchar](1) NULL,
	[site]               [tinyint] NULL,
	[ibex]               [char](14) NULL,
	
	[drs_num]            [int] NULL,
	[drs_status]         [char](1) NULL,
	[provider_rcopia]    [varchar](50) NULL,
	[provider_lname]     [varchar](35) NULL,
	[provider_fname]     [varchar](35) NULL,
	[provider_username]  [varchar](35) NULL,
	[provider_address1]  [varchar](100) NULL,
    [provider_address2]  [varchar](100) NULL,
    [provider_city]      [varchar](100) NULL,
    [provider_state]     [varchar](2) NULL,
    [provider_zip]       [varchar](9) NULL,
    [provider_phone]     [varchar](35)NULL,
    
    [pat_rcopia]         [varchar](50) NULL,
    [pat_prefix]         [varchar](10) NULL,
	[pat_last_name]      [varchar](35) NULL,
    [pat_first_name]     [varchar](35) NULL,
    [pat_middle_name]    [varchar](35) NULL,
    [pat_suffix]         [varchar](10) NULL,
    [pat_sex]            [varchar](10) NULL,
    [pat_dob]            [varchar](10) NULL,
    [pat_address1]       [varchar](100) NULL,
    [pat_address2]       [varchar](100) NULL,
    [pat_city]           [varchar](100) NULL,
    [pat_state]          [varchar](2) NULL,
    [pat_zip]            [varchar](9) NULL,
    [pat_home_phone]     [varchar](35)NULL,
	[pat_work_phone]     [varchar](35)NULL,
    
    [pharmacy_rcopia]    [varchar](50) NULL,
	
	[refill_text]        [varchar](2000) NULL,
	
    [sig_source_ndc]    [varchar](20) NULL,
    [sig_source_description]   [varchar](210) NULL,
	[sig_action]         [varchar](30) NULL,
    [sig_dose]           [varchar](30) NULL,
    [sig_dose_unit]      [varchar](30) NULL,
    [sig_route2]         [varchar](20) NULL,
    [sig_dose_timing]    [varchar](100) NULL,
    [sig_dose_other]     [varchar](100) NULL,
    [sig_duration]       [varchar](35) NULL,
    [sig_quantity]       [varchar](35) NULL,
    [sig_quantity_unit]  [varchar](25) NULL,
    [sig_refills]        [char](1) NULL,
    [sig_substitution]   [char](1) NULL,
    [sig_other_notes]    [varchar](210) NULL,
    [sig_patient_notes]  [varchar](2000) NULL,
    [sig_comments]       [varchar](400) NULL,
    [sig_date_written]   [varchar](32) NULL,
	[sig_date_last_filled] [varchar](32) NULL,
	
	[sig_strength]       [varchar](30) NULL,
    [sig_schedule]       [varchar](30) NULL,
    [sig_form]           [varchar](30) NULL,
	[sig_route]          [varchar](30) NULL,
    [sig_rcopia]         [varchar](30) NULL,
    [sig_ndc]            [varchar](30) NULL,
    [sig_brand_type]     [varchar](30) NULL,
    [sig_brand]          [varchar](30) NULL,
	
	[sigdisp_source_ndc]    [varchar](20) NULL,
    [sigdisp_source_description]   [varchar](210) NULL,
	[sigdisp_action]         [varchar](30) NULL,
    [sigdisp_dose]           [varchar](30) NULL,
    [sigdisp_dose_unit]      [varchar](30) NULL,
    [sigdisp_route2]         [varchar](20) NULL,
    [sigdisp_dose_timing]    [varchar](100) NULL,
    [sigdisp_dose_other]     [varchar](100) NULL,
    [sigdisp_duration]       [varchar](35) NULL,
    [sigdisp_quantity]       [varchar](35) NULL,
    [sigdisp_quantity_unit]  [varchar](25) NULL,
    [sigdisp_refills]        [char](1) NULL,
    [sigdisp_substitution]   [char](1) NULL,
    [sigdisp_other_notes]    [varchar](210) NULL,
    [sigdisp_patient_notes]  [varchar](2000) NULL,
    [sigdisp_comments]       [varchar](400) NULL,
    [sigdisp_date_written]   [varchar](32) NULL,
	[sigdisp_date_last_filled] [varchar](32) NULL,
	
	[sigdisp_strength]       [varchar](30) NULL,
    [sigdisp_schedule]       [varchar](30) NULL,
    [sigdisp_form]           [varchar](30) NULL,
	[sigdisp_route]          [varchar](30) NULL,
    [sigdisp_rcopia]         [varchar](30) NULL,
    [sigdisp_ndc]            [varchar](30) NULL,
    [sigdisp_brand_type]     [varchar](30) NULL,
    [sigdisp_brand]          [varchar](30) NULL,

   CONSTRAINT [PK_rcopia_refill] PRIMARY KEY CLUSTERED 
  (
    [rcopia_refill_id] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
  ) ON [PRIMARY]
  
  CREATE NONCLUSTERED INDEX [IX_rcopia_refill_Notification_id] ON [dbo].[rcopia_refill]
  (
	[notification_id] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

  CREATE NONCLUSTERED INDEX [IX_rcopia_refill_IbexDrsnumStatusTimestamp__Covered] ON [dbo].[rcopia_refill]
  (
	[ibex] ASC,
	[drs_num] ASC,
	[status] ASC,
	[timestamp] DESC
  ) INCLUDE ( [rcopia_refill_id],[type],[notification_id],[sysdate],[rx_order_number],[erx_status],[erx_notification_sent],[site],[drs_status],[provider_rcopia],
	[provider_lname],[provider_fname],[provider_username],[provider_address1],[provider_address2],[provider_city],[provider_state],[provider_zip],[provider_phone],
	[pat_rcopia],[pat_prefix],[pat_last_name],[pat_first_name],[pat_middle_name],[pat_suffix],[pat_sex],[pat_dob],[pat_address1],[pat_address2],[pat_city],
	[pat_state],[pat_zip],[pat_home_phone],[pat_work_phone],[pharmacy_rcopia],[refill_text],[sig_source_ndc],[sig_source_description],[sig_action],[sig_dose],
	[sig_dose_unit],[sig_route2],[sig_dose_timing],[sig_dose_other],[sig_duration],[sig_quantity],[sig_quantity_unit],[sig_refills],[sig_substitution],
	[sig_strength],[sig_schedule],[sig_form],[sig_route],[sig_rcopia],[sig_ndc],[sig_brand_type],[sig_brand],
	[sig_other_notes],[sig_patient_notes],[sig_comments],[sig_date_written],[sig_date_last_filled],[sigdisp_source_ndc],[sigdisp_source_description],
	[sigdisp_action],[sigdisp_dose],[sigdisp_dose_unit],[sigdisp_route2],[sigdisp_dose_timing],[sigdisp_dose_other],[sigdisp_duration],[sigdisp_quantity],
	[sigdisp_quantity_unit],[sigdisp_refills],[sigdisp_substitution],[sigdisp_other_notes],[sigdisp_patient_notes],[sigdisp_comments],[sigdisp_date_written],
	[sigdisp_strength],[sigdisp_schedule],[sigdisp_form],[sigdisp_route],[sigdisp_rcopia],[sigdisp_ndc],[sigdisp_brand_type],[sigdisp_brand],
	[sigdisp_date_last_filled]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

  CREATE NONCLUSTERED INDEX [IX_rcopia_refill_TimestampErxstatusDrsnumPatlastnamePatfirstname__Covered] ON [dbo].[rcopia_refill]
  (
	[timestamp] ASC,
	[erx_status] ASC,
	[drs_num] ASC,
	[pat_last_name] ASC,
	[pat_first_name] ASC
  ) INCLUDE ( [rcopia_refill_id],[type],[status],[notification_id],[sysdate],[rx_order_number],[erx_notification_sent],[site],[ibex],[drs_status],[provider_rcopia],
	[provider_lname],[provider_fname],[provider_username],[provider_address1],[provider_address2],[provider_city],[provider_state],[provider_zip],[provider_phone],
	[pat_rcopia],[pat_prefix],[pat_middle_name],[pat_suffix],[pat_sex],[pat_dob],[pat_address1],[pat_address2],[pat_city],[pat_state],[pat_zip],
	[pat_home_phone],[pat_work_phone],[pharmacy_rcopia],[refill_text],[sig_source_ndc],[sig_source_description],[sig_action],[sig_dose],[sig_dose_unit],[sig_route2],
	[sig_dose_timing],[sig_dose_other],[sig_duration],[sig_quantity],[sig_quantity_unit],[sig_refills],[sig_substitution],[sig_other_notes],[sig_patient_notes],
	[sig_strength],[sig_schedule],[sig_form],[sig_route],[sig_rcopia],[sig_ndc],[sig_brand_type],[sig_brand],
	[sig_comments],[sig_date_written],[sig_date_last_filled],[sigdisp_source_ndc],[sigdisp_source_description],[sigdisp_action],[sigdisp_dose],[sigdisp_dose_unit],
	[sigdisp_route2],[sigdisp_dose_timing],[sigdisp_dose_other],[sigdisp_duration],[sigdisp_quantity],[sigdisp_quantity_unit],[sigdisp_refills],[sigdisp_substitution],
	[sigdisp_strength],[sigdisp_schedule],[sigdisp_form],[sigdisp_route],[sigdisp_rcopia],[sigdisp_ndc],[sigdisp_brand_type],[sigdisp_brand],
	[sigdisp_other_notes],[sigdisp_patient_notes],[sigdisp_comments],[sigdisp_date_written],
	[sigdisp_date_last_filled]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

  END
