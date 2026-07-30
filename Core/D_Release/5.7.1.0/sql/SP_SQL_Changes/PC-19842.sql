IF (OBJECT_ID('ibex..medication_indication','U') IS NULL)
BEGIN
  CREATE TABLE medication_indication (
    id INT IDENTITY(1,1) NOT NULL,
    site TINYINT NOT NULL,
    code VARCHAR(10) NOT NULL,
    description VARCHAR(255) NOT NULL,
    status CHAR(1) NOT NULL,
    position INT NOT NULL,
    modified_user INT NOT NULL,
    modified_date DATETIMEOFFSET NOT NULL DEFAULT SYSDATETIMEOFFSET()
  )
END;

IF (OBJECT_ID('ibex..medication_indication_history','U') IS NULL)
BEGIN
  CREATE TABLE medication_indication_history (
    id INT IDENTITY(1,1) NOT NULL,
    status_id INT NOT NULL,
    site TINYINT NOT NULL,
    code VARCHAR(10) NOT NULL,
    description VARCHAR(255) NOT NULL,
    status CHAR(1) NOT NULL,
    position INT NOT NULL,
    modified_user INT NOT NULL,
    modified_date DATETIMEOFFSET NOT NULL
  )
END;

IF EXISTS (SELECT name FROM sysindexes WHERE name='UQ_medication_indication') DROP INDEX UQ_medication_indication ON medication_indication;
CREATE UNIQUE INDEX UQ_medication_indication ON medication_indication(code, site);
IF OBJECT_ID('dbo.TR_medication_indication_U','TR') IS NOT NULL DROP TRIGGER dbo.TR_medication_indication_U;