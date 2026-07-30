IF (OBJECT_ID('ibex..duration_override','U') IS NULL)
BEGIN
  CREATE TABLE duration_override (
    id INT IDENTITY(1,1) NOT NULL,
    site TINYINT NOT NULL,
    code VARCHAR(10) NOT NULL,
    description VARCHAR(80) NOT NULL,
    status CHAR(1) NOT NULL,
    position INT NOT NULL,
    modified_user INT NOT NULL,
    modified_date DATETIMEOFFSET NOT NULL DEFAULT SYSDATETIMEOFFSET()
  )
END;

IF (OBJECT_ID('ibex..duration_override_history','U') IS NULL)
BEGIN
  CREATE TABLE duration_override_history (
    id INT IDENTITY(1,1) NOT NULL,
    status_id INT NOT NULL,
    site TINYINT NOT NULL,
    code VARCHAR(10) NOT NULL,
    description VARCHAR(80) NOT NULL,
    status CHAR(1) NOT NULL,
    position INT NOT NULL,
    modified_user INT NOT NULL,
    modified_date DATETIMEOFFSET NOT NULL
  )
END;

IF EXISTS (SELECT name FROM sysindexes WHERE name='UQ_duration_override') DROP INDEX UQ_duration_override ON duration_override;
CREATE UNIQUE INDEX UQ_duration_override ON duration_override(code, site);
IF EXISTS (SELECT name FROM sys.triggers WHERE name='TR_duration_override_U') DROP TRIGGER TR_duration_override_U;