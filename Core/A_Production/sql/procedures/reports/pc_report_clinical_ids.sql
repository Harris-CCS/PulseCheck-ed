USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_report_clinical_ids') DROP PROCEDURE pc_report_clinical_ids;
GO

CREATE PROCEDURE [dbo].[pc_report_clinical_ids]
  @site             tinyint
  ,@clinical_ids	varchar(max)
  ,@from		    varchar(12)
  ,@to				varchar(12)
  ,@have_clinical_ids	tinyint = 0
AS
BEGIN
  SET NOCOUNT ON;
	DECLARE @cols AS NVARCHAR(MAX),
    @query AS NVARCHAR(MAX),
	@clinical_id_vals nvarchar(max)

	select @cols = STUFF((SELECT ',' + QUOTENAME(id) 
                    from split(@clinical_ids, ',')
            FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)') 
        ,1,1,'')

	if (@have_clinical_ids = 0)
	BEGIN
		-- Get all patients for the time range
		set @query = N'SELECT * from 
			(
				select h.ibex, h.lname, h.fname, h.mname, h.gender, h.gender_system, h.dob, h.exitcode, h.medrec, h.acctnum, h.diagnosis, h.exitdate,ci.value,ci.id
				from hst h 
				left join clinical_id ci on ci.ibex=h.ibex
				where h.site = ' + convert(varchar, @site) + ' and h.ibex between ''' + @from + ''' and ''' + @to + '''
			) x
			pivot 
			(
				max(value)
				for id in (' + @cols + N')
			) p '
	END
	else if (@have_clinical_ids = 1)
	BEGIN 
		-- Get patients with at least one of the clinical IDs
		set @clinical_id_vals =  STUFF((SELECT ',' + '''' + id + ''''
                    from split(@clinical_ids, ',')
            FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)') 
        ,1,1,'')
		set @query = N'SELECT * from 
            (
                select h.ibex, h.lname, h.fname, h.mname, h.gender, h.gender_system, h.dob, h.exitcode, h.medrec, h.acctnum, h.diagnosis, h.exitdate,ci.value,ci.id
                from hst h 
				inner join clinical_id ci on ci.ibex=h.ibex
				where h.site = ' + convert(varchar, @site) + ' and h.ibex between ''' + @from + ''' and ''' + @to + '''
					and	ci.id in (' + @clinical_id_vals + N')
            ) x
            pivot 
            (
                max(value)
                for id in (' + @cols + N')
            ) p '
	end
	else
	begin
		-- Get patients who have all of the clinical IDs.  We'll base it off them having a matching count of entries
		declare @split_ids table (id VARCHAR(MAX))
		insert into @split_ids(id)
		select id 
		from split(@clinical_ids, ',')

		declare @clinical_ids_count int;
		select @clinical_ids_count = count(*) from @split_ids

		set @clinical_id_vals = STUFF(
			(SELECT ',' + '''' + id + ''''
                from @split_ids
				FOR XML PATH(''), TYPE
			).value('.', 'NVARCHAR(MAX)') 
        ,1,1,'')
		set @query = N'
			declare @all_clinical_id_patients table(ibex char(14), clinical_id_count tinyint)
			insert into @all_clinical_id_patients(ibex, clinical_id_count)
			select ibex, count(distinct(id))
			from clinical_id
			where site = ' + convert(varchar, @site) + ' and ibex between ''' + @from + ''' and ''' + @to + ''' and	id in (' + @clinical_id_vals + N')
			group by ibex
			having count(distinct id) = ' + convert(varchar, @clinical_ids_count) + N'

			SELECT * from 
            (
                select h.ibex, h.lname, h.fname, h.mname, h.gender, h.gender_system, h.dob, h.exitcode, h.medrec, h.acctnum, h.diagnosis, h.exitdate,ci.value,ci.id
                from hst h 
				inner join @all_clinical_id_patients acip on acip.ibex=h.ibex
				inner join clinical_id ci on ci.ibex=h.ibex
				where h.site = ' + convert(varchar, @site) + ' and h.ibex between ''' + @from + ''' and ''' + @to + '''
					and	ci.id in (' + @clinical_id_vals + N')
            ) x
            pivot 
            (
                max(value)
                for id in (' + @cols + N')
            ) p '
	end

	exec sp_executesql @query;
END
