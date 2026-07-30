USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_load_group_data') DROP PROCEDURE pc_meds_load_group_data;
GO

CREATE PROCEDURE [dbo].[pc_meds_load_group_data]
        @grp_num int,
        @site tinyint
AS
BEGIN
        SET NOCOUNT ON;

        declare @group_drugs table (
                id int,
                site tinyint,
                name varchar(255),
                type char(1),
                dose varchar(40),
                unit varchar(20),
                route varchar(20),
                code varchar(20),
                notes varchar(max),
                svctype int,
                indication varchar(10),
                code_int bigint,
				schedule varchar(40)
        )

        insert into @group_drugs
        SELECT id, site, name, type, dose, unit, route, rtrim(code), notes, svctype, indication, code, schedule
        FROM grp
        WHERE type IN ('M', 'X', 'B', 'V') AND num=@grp_num AND site=@site

        declare @meds_in_group table (
                id int,
                name varchar(255),
                type char(1),
                unit varchar(20),
                dose varchar(40),
                route varchar(20),
                product_code int,
                procedure_code int,
                num int,
                code varchar(20),
                combo bit,
				schedule varchar(40)
        )

        insert into @meds_in_group
        SELECT grp.id, grp.name, grp.type, grp.unit, grp.dose, grp.route, qcpr_product_code, qcpr_procedure_code, num, rtrim(grp.code), grp.schedule, 1
        FROM grp
        inner join @group_drugs gd on grp.num = gd.code_int
        left join QCPR_combo_med qcm on qcm.cde_num = grp.num
        WHERE grp.type in('M','A','B') AND gd.type='X' and grp.site=@site order by grp.name

        insert into @meds_in_group
        select distinct
                grp.id,
                grp.name,
                grp.type,
                grp.unit,
                grp.dose,
                grp.route,
                qprod.Code as product_code,
                null,
                grp.num,
                qprod.DDID as primary_drug_id,
				grp.schedule,
                1
        from grp
        inner join @group_drugs gd on grp.num=gd.code_int
		left join ibex_archive.dbo.QcprProduct qprod on grp.type='A' and grp.code=qprod.QcprProductId
        where grp.type = 'A' 
          and gd.type  = 'V' 
          and grp.site = @site

        insert into @meds_in_group
        select distinct
                grp.id,
                grp.name,
                grp.type,
                grp.unit,
                grp.dose,
                grp.route,
                q.ProductCode as product_code,
                q.ProcedureCode as procedure_code,
                grp.num,
                q.DDID as primary_drug_id,
				grp.schedule,
                1
        from grp
        inner join @group_drugs gd on grp.num=gd.code_int
		left join ibex_archive.dbo.QcprProcedureToProducts q on q.SiteId = grp.site and grp.type='B' and grp.code=q.QcprProductId
        where grp.type = 'B' 
          and gd.type  = 'V' 
          and grp.site = @site

        insert into @meds_in_group(id, name, type, product_code, procedure_code, num, code, schedule)
        select id, name, type, q.ProductCode as product_code, q.ProcedureCode as procedure_code, null, code, schedule
        from @group_drugs gd
		left join ibex_archive.dbo.QcprProcedureToProducts q on gd.svctype <> 0 and gd.svctype=q.QcprProductId
        where type = 'M'

        SELECT
                gd.id,
                gd.name as medication_name,
                gd.type as medication_type,
                gd.dose as medication_dose,
                gd.unit as medication_unit,
                gd.route as medication_route,
                case when mig.combo = 1 then null else gd.code end as medication_primary_drug_id,
                gd.notes as medication_notes,
                gd.indication as medication_indication,
                mig.name as component_name,
                mig.type as component_type,
                mig.dose as component_dose,
                mig.unit as component_unit,
                mig.route as component_route,
                mig.code as component_primary_drug_id,
                mig.procedure_code,
                mig.product_code,
				gd.schedule
        FROM @group_drugs gd
        left join @meds_in_group mig on (mig.num=gd.code_int and gd.type in('X', 'V')) or (gd.type = 'M' and mig.id=gd.id)
        order by gd.name, mig.name

END;

