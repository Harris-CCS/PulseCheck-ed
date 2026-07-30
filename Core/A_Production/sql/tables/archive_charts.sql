IF (not EXISTS
    (SELECT *
    FROM    charting.sys.columns c
    WHERE   c.object_id = OBJECT_ID('archive_charts')
    AND c.name = 'data'
    AND c.system_type_id = 231 /*231 == NVARCHAR*/
    ))
BEGIN
    ALTER table charting..archive_charts alter COLUMN data NVARCHAR(max) NULL; /*or NOT NULL and/or DEFAULT ...*/
END

IF EXISTS (SELECT name FROM charting.sys.sysindexes WHERE name='Archive_Charts_Index') DROP INDEX Archive_Charts_Index ON charting..archive_charts;
CREATE NONCLUSTERED INDEX [Archive_Charts_Index] ON charting.[dbo].[archive_charts]( [ibex] ASC, [site] ASC)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]


IF NOT EXISTS(select * from charting.information_schema.columns where table_name = 'archive_charts' and column_name = 'data_source') begin
        alter table charting..archive_charts add data_source char(1)
end

IF (EXISTS(SELECT * FROM charting.information_schema.columns WHERE table_name = 'archive_charts' AND column_name = 'no_link')) BEGIN
   IF (NOT EXISTS(SELECT * FROM charting.information_schema.columns WHERE table_name = 'archive_charts' AND column_name = 'no_link' AND data_type = 'varchar' AND character_maximum_length=10)) BEGIN
      ALTER TABLE charting..archive_charts ALTER COLUMN no_link VARCHAR(10) NULL;
   END
END
ELSE BEGIN
     ALTER TABLE charting..archive_charts ADD no_link VARCHAR(10) NULL;
END
