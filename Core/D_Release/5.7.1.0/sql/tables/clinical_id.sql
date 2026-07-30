IF (not EXISTS
    (SELECT *
    FROM    sys.columns c
    WHERE   c.object_id = OBJECT_ID('clinical_id')
    AND c.name = 'value'
    AND c.system_type_id = 231 /*231 == NVARCHAR*/
    ))
BEGIN
    ALTER table clinical_id alter COLUMN value NVARCHAR(max) NULL; /*or NOT NULL and/or DEFAULT ...*/
END