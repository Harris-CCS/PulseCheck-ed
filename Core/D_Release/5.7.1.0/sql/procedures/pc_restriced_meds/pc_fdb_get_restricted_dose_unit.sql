USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_get_restricted_dose_unit') DROP PROCEDURE pc_fdb_get_restricted_dose_unit;
GO

CREATE PROCEDURE [dbo].pc_fdb_get_restricted_dose_unit
  @site tinyint = null,
  @freq varchar(20) = null,
  @ndc  varchar(11) = null,
  @age  numeric = 0
AS
BEGIN
  SET NOCOUNT ON;
    
    select idx.name, id
    into #unit
    from idx 
    left join org on idx.site = org.medunitcs
    where org.site = @site and idx.type = 'BE' and idx.status = 'A'

    select idx.name, id
    into #freq
    from idx 
    left join org on idx.site = org.medschdcs
    where org.site = @site and idx.type = 'BS' and idx.status = 'A'

    select distinct dose_amount,
        isnull(#unit.id, UOM_ABBR) as unit_id,
        isnull(#unit.name, UOM_DESC) as unit_name
    from fdb..ORD_MED
        left join fdb..FULL_ORDER on FULL_ORDER.GENERIC_ORD_MED_ID = ord_med.GENERIC_ORD_MED_ID
        left join fdb..UNIT_OF_MEASURE on UNIT_OF_MEASURE.UOM_ID = FULL_ORDER.DOSE_UOM_ID
        left join fdb..FREQ_INT on FREQ_INT.FREQ_INT_ID = FULL_ORDER.FREQ_INT_ID
        left join fdb..ORD_MED_GCN_SEQNO_LINK on ORD_MED_GCN_SEQNO_LINK.GENERIC_ORD_MED_ID = ord_med.GENERIC_ORD_MED_ID
        left join fdb..RMIID1_MED on ORD_MED_GCN_SEQNO_LINK.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
        left join fdb..RMINDC1_NDC_MEDID on RMINDC1_NDC_MEDID.MEDID = RMIID1_MED.MEDID
        left join #unit on (#unit.id = UNIT_OF_MEASURE.UOM_ABBR or #unit.name = UNIT_OF_MEASURE.UOM_ABBR)
        left join #freq on (#freq.id = FREQ_INT_TEXT_SHORT or #freq.name = FREQ_INT_TEXT_LONG)
    where  
        RMINDC1_NDC_MEDID.NDC = @ndc and
        (@freq is null or @freq = '' or (FREQ_INT.FREQ_INT_TEXT_SHORT = @freq or #freq.id = @freq)) and
        (@age = 0 or (FULL_ORDER.AGE_DAYS_LOW <= @age and FULL_ORDER.AGE_DAYS_HIGH >= @age))

    drop table #unit;
    drop table #freq;
  RETURN;
END;