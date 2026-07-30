USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_get_restricted_info') DROP PROCEDURE pc_fdb_ca_get_restricted_info;
GO

CREATE PROCEDURE [dbo].pc_fdb_ca_get_restricted_info
  @drug varchar(max) = null,
  @site varchar(3) = null,
  @age  numeric = 0
AS
BEGIN
  SET NOCOUNT ON;
    
    select idx.name, id, org.site
    into #unit
    from idx 
    left join org on idx.site = org.medunitcs
    where org.site = @site and idx.type = 'BE'

    select idx.name, id, org.site, misc4 as mapped_id
    into #route
    from idx 
    left join org on idx.site = org.medroutecs
    where org.site = @site and idx.type = 'AC'

    select idx.name, id, org.site
    into #freq
    from idx 
    left join org on idx.site = org.medschdcs
    where org.site = @site and idx.type = 'BS'

    select distinct dose_amount,
        isnull(#route.id, ord_med.DOSAGE_RT_QUALIFIER_LONG) as route_id,
        isnull(#route.name, ord_med.DOSAGE_RT_QUALIFIER_LONG) as route_name,
        isnull(#unit.id, UOM_ABBR) as unit_id,
        isnull(#unit.name, UOM_ABBR) as unit_name,
        isnull(#freq.id, FREQ_INT_TEXT_SHORT) as freq_id,
        isnull(#freq.name, FREQ_INT_TEXT_LONG) as freq_name,
        #unit.id,
        #freq.id,
        #route.id
    from fdb_ca..ORD_MED_MEDID_LINK 
        left join fdb_ca..ORD_MED on ORD_MED.ORD_MED_ID = ORD_MED_MEDID_LINK.ORD_MED_ID
        left join fdb_ca..FULL_ORDER on FULL_ORDER.GENERIC_ORD_MED_ID = ord_med.GENERIC_ORD_MED_ID
        left join fdb_ca..UNIT_OF_MEASURE on UNIT_OF_MEASURE.UOM_ID = FULL_ORDER.DOSE_UOM_ID
        left join fdb_ca..FREQ_INT on FREQ_INT.FREQ_INT_ID = FULL_ORDER.FREQ_INT_ID
        left join fdb_ca..CLINICAL_RT on CLINICAL_RT.CLINICAL_RT_ID = ORD_MED.CLINICAL_RT_ID
        full outer join #unit on ((#unit.id = UNIT_OF_MEASURE.UOM_ABBR or #unit.name = UNIT_OF_MEASURE.UOM_ABBR) and #unit.site = @site)
        full outer join #route on ((#route.mapped_id = RIGHT('000'+CAST(CLINICAL_RT.DRCM_RT_ID AS VARCHAR(3)),3) or #route.id = ORD_MED.DOSAGE_RT_QUALIFIER_SHORT or #route.name = ORD_MED.DOSAGE_RT_QUALIFIER_SHORT) and #route.site = @site)
        full outer join #freq on ((#freq.id = FREQ_INT_TEXT_SHORT or #freq.name = FREQ_INT_TEXT_LONG) and #freq.site = @site)
    where ord_med.ORD_MED_DESC_LONG_TM = @drug and
        (@age = 0 or (FULL_ORDER.AGE_DAYS_LOW <= @age and FULL_ORDER.AGE_DAYS_HIGH >= @age))

  --  select * from #route
    drop table #unit;
    drop table #route;
    drop table #freq;
  RETURN;
END;