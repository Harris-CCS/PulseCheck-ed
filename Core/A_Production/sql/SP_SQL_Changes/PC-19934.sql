IF (OBJECT_ID('ibex..medication_indication_list','U') IS NULL)
BEGIN
  CREATE TABLE [dbo].medication_indication_list (
    id INT IDENTITY(1,1) NOT NULL,
    site TINYINT NOT NULL,
    sub_cat INT NOT NULL,
    modified_user INT NOT NULL,
    modified_date DATETIMEOFFSET NOT NULL DEFAULT SYSDATETIMEOFFSET()
  )
END;

IF EXISTS (SELECT name FROM sysindexes WHERE name='UQ_medication_indication_list') DROP INDEX UQ_medication_indication_list ON [dbo].medication_indication_list;
CREATE UNIQUE INDEX UQ_medication_indication_list ON [dbo].medication_indication_list(sub_cat, site);