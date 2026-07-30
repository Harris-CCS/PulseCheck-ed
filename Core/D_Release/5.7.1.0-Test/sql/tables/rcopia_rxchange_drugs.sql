IF (not EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'dbo' AND  TABLE_NAME = 'rcopia_rxchange_drugs')) 
BEGIN
  CREATE TABLE [dbo].[rcopia_rxchange_drugs](
    [id] [int] IDENTITY(1,1) NOT NULL,
    [timestamp] [varchar](24) NULL,
    [change_type] [char](1) NULL,
    
    [rx_rcopia] [varchar](50) NULL,
    [rx_notification_id] [varchar](100) NULL,
    
    [drug_rcopia] [int] NULL,
    [drug_ndc] [varchar](20) NULL,
    [drug_source_ndc] [varchar](20) NULL,
    [drug_description] [varchar](210) NULL,
    [drug_brand] [varchar](100) NULL,
    [drug_form] [varchar](40) NULL,
    [drug_strength] [varchar](100) NULL,
    [drug_route] [varchar](20) NULL,
    [drug_brand_type] [varchar](20) NULL,
    [drug_schedule] [varchar](20) NULL,
    
    [sig_action] [varchar](30) NULL,
    [sig_dose] [varchar](30) NULL,
    [sig_dose_unit] [varchar](30) NULL,
    [sig_route] [varchar](20) NULL,
    [sig_dose_timing] [varchar](100) NULL,
    [sig_dose_other] [varchar](100) NULL,
    [sig_duration] [int] NULL,
    [sig_quantity] [varchar](35) NULL,
    [sig_quantity_unit] [varchar](25) NULL,
    [sig_refills] [char](1) NULL,
    [sig_substitution] [char](1) NULL,
    [sig_other_notes] [varchar](210) NULL,
    [sig_patient_notes] [varchar](2000) NULL,
    [sig_comments] [varchar](400) NULL,
    [sig_date_written] [varchar](32) NULL,
    [drug_id] [varchar](176) NULL,
   CONSTRAINT [PK_rcopia_rxchange_drugs] PRIMARY KEY CLUSTERED 
  (
    [id] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
  ) ON [PRIMARY]
  
  CREATE UNIQUE NONCLUSTERED INDEX [unique_rcopia_rxchange_drugs] ON [dbo].[rcopia_rxchange_drugs]
  (
    [change_type] ASC,
    [rx_rcopia] ASC,
    [rx_notification_id] ASC,
    [drug_rcopia] ASC
  )WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
END

IF NOT EXISTS(select * from information_schema.columns where table_name = 'rcopia_rxchange_drugs' and column_name = 'drug_id')
BEGIN
  ALTER TABLE rcopia_rxchange_drugs ADD drug_id VARCHAR(176) NULL
END
