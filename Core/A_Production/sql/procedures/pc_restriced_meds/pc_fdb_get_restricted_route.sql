USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_get_restricted_route') DROP PROCEDURE pc_fdb_get_restricted_route;
GO

CREATE PROCEDURE [dbo].pc_fdb_get_restricted_route
  @site tinyint = null,
  @ndc  varchar(11) = null,
  @age  numeric = 0
AS
BEGIN
  SET NOCOUNT ON;
    select idx.name, id, cast(misc4 as int) as mapped_id
    into #route
    from idx 
    left join org on idx.site = org.medroutecs
    where org.site = @site and idx.type = 'AC' and idx.status = 'A'

    select distinct
        isnull(#route.id, ord_med.DOSAGE_RT_QUALIFIER_SHORT) as route_id,
        isnull(#route.name, ord_med.DOSAGE_RT_QUALIFIER_LONG) as route_name
    from fdb..ORD_MED
        left join fdb..FULL_ORDER on FULL_ORDER.GENERIC_ORD_MED_ID = ord_med.GENERIC_ORD_MED_ID
        left join fdb..CLINICAL_RT on CLINICAL_RT.CLINICAL_RT_ID = ORD_MED.CLINICAL_RT_ID
        left join fdb..ORD_MED_GCN_SEQNO_LINK on ORD_MED_GCN_SEQNO_LINK.GENERIC_ORD_MED_ID = ord_med.GENERIC_ORD_MED_ID
        left join fdb..RMIID1_MED on ORD_MED_GCN_SEQNO_LINK.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
        left join fdb..RMINDC1_NDC_MEDID on RMINDC1_NDC_MEDID.MEDID = RMIID1_MED.MEDID
        left join #route on (#route.mapped_id = CLINICAL_RT.DRCM_RT_ID or #route.id = ORD_MED.DOSAGE_RT_QUALIFIER_SHORT or #route.name = ORD_MED.DOSAGE_RT_QUALIFIER_SHORT or #route.name = ORD_MED.DOSAGE_RT_QUALIFIER_LONG)
    where 
        RMINDC1_NDC_MEDID.NDC = @ndc and
        (@age = 0 or (FULL_ORDER.AGE_DAYS_LOW <= @age and FULL_ORDER.AGE_DAYS_HIGH >= @age))

    drop table #route;
  RETURN;
END;