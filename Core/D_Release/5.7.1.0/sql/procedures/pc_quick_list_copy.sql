IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_quick_list_copy') DROP PROCEDURE pc_quick_list_copy;
GO

CREATE PROCEDURE pc_quick_list_copy
	@site tinyint,
	@usr int,
	@nums varchar(max)
AS
BEGIN
	SET NOCOUNT ON;

	declare @mapping table (new_num int, old_num int)

	MERGE INTO rxl as target
	USING (
		SELECT num,source,multum,brand,reaction,listcat,strength,cat,interactions,dnum,dispense_unit,severity,drugcat,ndc,dispense,route,qty,schedule,obsolete,unit,doseform,notes,type,repeat,class,alt_name
		FROM rxl where num in(select * from split(@nums, ','))
	) as source(num,source,multum,brand,reaction,listcat,strength,cat,interactions,dnum,dispense_unit,severity,drugcat,ndc,dispense,route,qty,schedule,obsolete,unit,doseform,notes,type,repeat,class,alt_name) 
	ON 1 = 0
	WHEN NOT MATCHED THEN
	  INSERT(site,usr,source,multum,brand,reaction,listcat,strength,cat,interactions,dnum,dispense_unit,severity,drugcat,ndc,dispense,route,qty,schedule,obsolete,unit,doseform,notes,type,repeat,class,alt_name) 
	  Values(@site,@usr,source,multum,brand,reaction,listcat,strength,cat,interactions,dnum,dispense_unit,severity,drugcat,ndc,dispense,route,qty,schedule,obsolete,unit,doseform,notes,type,repeat,class,alt_name)
	Output inserted.num, source.num INTO 
	  @mapping(new_num, old_num);

	insert into rxl_qcpr(rxl_num, procedure_id, product_id)
	select new_num, procedure_id, product_id
	from @mapping m
	inner join rxl_qcpr r on r.rxl_num = m.old_num
END
