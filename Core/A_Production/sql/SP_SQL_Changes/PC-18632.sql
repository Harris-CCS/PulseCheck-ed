IF  NOT EXISTS (
  SELECT * 
  FROM   sys.columns 
  WHERE  object_id = OBJECT_ID(N'[dbo].[rcopia_drug_history]') 
         AND name = 'ndc'
) BEGIN
	ALTER TABLE rcopia_drug_history ADD ndc VARCHAR(32) NULL
END

IF  NOT EXISTS (
  SELECT * 
  FROM   sys.columns 
  WHERE  object_id = OBJECT_ID(N'[dbo].[rcopia_drug_history]') 
         AND name = 'drug'
) BEGIN
	ALTER TABLE rcopia_drug_history ADD drug VARCHAR(9) NULL
END

DELETE FROM rcopia_drug_history
UPDATE pat SET rcopia_drug_history=''
UPDATE hst SET rcopia_drug_history=''
