IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND  TABLE_NAME = 'rcopia_rxchange_base')) 
BEGIN
  CREATE TABLE [dbo].[rcopia_rxchange_base](
    [id]                 [int] IDENTITY(1,1) NOT NULL,
    [timestamp]          [varchar](24) NOT NULL,
    
    [rx_notification_id] [varchar](100) NOT NULL,
    [rx_rcopia]          [varchar](50) NOT NULL,
    [rx_order_number]    [varchar](100) NOT NULL,
    
    [change_type]        [char](1) NOT NULL,
    [auth_id]            [varchar](50) NOT NULL,
    
    [pat_prefix]         [varchar](10) NOT NULL,
    [pat_first_name]     [varchar](35) NOT NULL,
    [pat_middle_name]    [varchar](35) NOT NULL,
    [pat_last_name]      [varchar](35) NOT NULL,
    [pat_suffix]         [varchar](10) NOT NULL,
    [pat_sex]            [varchar](10) NOT NULL,
    [pat_dob]            [varchar](10) NOT NULL,
    [pat_address1]       [varchar](100) NOT NULL,
    [pat_address2]       [varchar](100) NOT NULL,
    [pat_city]           [varchar](100) NOT NULL,
    [pat_state]          [varchar](2) NOT NULL,
    [pat_zip]            [varchar](9) NOT NULL,
    [pat_phone]          [varchar](200)NOT NULL,
    
    [pharmacy]           [varchar](50) NOT NULL,

   CONSTRAINT [PK_rcopia_rxchange_base] PRIMARY KEY CLUSTERED 
  (
    [id] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
  ) ON [PRIMARY]
  
  CREATE UNIQUE NONCLUSTERED INDEX [unique_rcopia_rxchange_base] ON [dbo].[rcopia_rxchange_base]
  (
    [rx_rcopia] ASC,
    [rx_notification_id] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END
