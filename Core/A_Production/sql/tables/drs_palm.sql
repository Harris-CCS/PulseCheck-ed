IF COL_LENGTH('drs', 'palm') IS NOT NULL
BEGIN
    alter table drs drop column palm
END

IF COL_LENGTH('drs', 'palmtime') IS NOT NULL
BEGIN
    alter table drs drop column palmtime
END
