USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_restricted_order_check') DROP PROCEDURE pc_fdb_restricted_order_check;
GO

CREATE PROCEDURE [dbo].pc_fdb_restricted_order_check
  @site  varchar(3) = null,
  @age   numeric = 0,
  @dose  numeric = null,
  @unit  varchar(max) = null,
  @route varchar(max) = null,
  @freq  varchar(max) = null,
  @ndc   varchar(11) = null
AS
BEGIN
  select top 1 1 as is_valid
    from fdb..ORD_MED
        inner join fdb..FULL_ORDER on FULL_ORDER.GENERIC_ORD_MED_ID = ord_med.GENERIC_ORD_MED_ID
        inner join fdb..UNIT_OF_MEASURE on UNIT_OF_MEASURE.UOM_ID = FULL_ORDER.DOSE_UOM_ID
        inner join fdb..FREQ_INT on FREQ_INT.FREQ_INT_ID = FULL_ORDER.FREQ_INT_ID
        left join fdb..CLINICAL_RT on CLINICAL_RT.CLINICAL_RT_ID = ORD_MED.CLINICAL_RT_ID
        left join fdb..ORD_MED_GCN_SEQNO_LINK on ORD_MED_GCN_SEQNO_LINK.GENERIC_ORD_MED_ID = ORD_MED.GENERIC_ORD_MED_ID
        left join fdb..RMIID1_MED on ORD_MED_GCN_SEQNO_LINK.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
        left join fdb..RMINDC1_NDC_MEDID on RMINDC1_NDC_MEDID.MEDID = RMIID1_MED.MEDID
        left join idx as unit_idx on (
            (unit_idx.id = UNIT_OF_MEASURE.UOM_ABBR or unit_idx.name = UNIT_OF_MEASURE.UOM_ABBR) and
            unit_idx.site = @site and unit_idx.status = 'A' and unit_idx.type='BE'
        )
        left join idx as route_idx on (
            (   
                route_idx.id = ORD_MED.DOSAGE_RT_QUALIFIER_SHORT or 
                route_idx.name = ORD_MED.DOSAGE_RT_QUALIFIER_SHORT or
                case when route_idx.misc4 = '' then 0 else cast(route_idx.misc4 as int) end = CLINICAL_RT.DRCM_RT_ID
            ) and 
            route_idx.site = @site and route_idx.status = 'A' and route_idx.type='AC'
        )
        left join idx as freq_idx on (
            (freq_idx.id = FREQ_INT_TEXT_SHORT or freq_idx.name = FREQ_INT_TEXT_LONG) and
            freq_idx.site = @site and freq_idx.status = 'A' and freq_idx.type='BS' and freq_idx.status = 'A'
        )
    where
        RMINDC1_NDC_MEDID.NDC = @ndc and
        (@age = 0 or (FULL_ORDER.AGE_DAYS_LOW <= @age and FULL_ORDER.AGE_DAYS_HIGH >= @age)) and
        (@dose is null or @dose = DOSE_AMOUNT) and
        (@unit is null or @unit = unit_idx.id or @unit = UOM_ABBR) and
        (@route is null or @route = route_idx.id or @route = DOSAGE_RT_QUALIFIER_SHORT) and
        (@freq is null or @freq = freq_idx.id or @freq = FREQ_INT_TEXT_SHORT)

  RETURN;
END;