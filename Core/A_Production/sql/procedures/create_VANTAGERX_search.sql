USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'create_VANTAGERX_search') DROP PROCEDURE create_VANTAGERX_search;
GO

CREATE PROCEDURE dbo.create_VANTAGERX_search
AS
BEGIN
  -- SET NOCOUNT ON added to prevent extra result sets from
  -- interfering with SELECT statements.
  SET NOCOUNT ON;

  IF OBJECT_ID('vantagerx_ndc_info', 'U') IS NOT NULL
    DROP TABLE vantagerx_ndc_info
  IF OBJECT_ID('vantagerx_brand_info', 'U') IS NOT NULL
    DROP TABLE vantagerx_brand_info

  -- Create a table with NDC codes we want to make the primary selectons
  SELECT DISTINCT
    -- fields associated with the NDC that are to be stored
    ndc_code AS ndc,
    repackaged,
    CASE WHEN
     (route_description='intravenous' OR route_description='intraperitoneal' OR route_description='injectable' OR route_description='suspension')
      AND inner_package_description = 'milliliter(s)'
      THEN cast(cast(cast(inner_package_size as DECIMAL(9,3)) as float) as varchar(20)) + ' mL(s)'
      ELSE ''
    END AS packaging,
    CASE WHEN
     (route_description='intravenous' OR route_description='intraperitoneal' OR route_description='injectable' OR route_description='suspension')
      AND inner_package_description = 'milliliter(s)'
      THEN product_strength_description + ' : [' + cast(cast(cast(inner_package_size as DECIMAL(9,3)) as float) as varchar(20)) + ' mL(s)]'
      ELSE product_strength_description
    END AS strength,
    -- fields used to identify the NDC to identify as the base NDC
    brand_description as brand,
    main_multum_drug_code AS form_id,
    CASE
      WHEN
       (route_description='intravenous' OR route_description='intraperitoneal' OR route_description='injectable' OR route_description='suspension')
        AND inner_package_description = 'milliliter(s)'
      THEN cast(inner_package_size as DECIMAL(9,3))
      ELSE 0.0
    END AS size,
    CASE WHEN DateDiff(day,ndc_denorm.obsolete_date,GETDATE()) > 0
      THEN DateDiff(day,ndc_denorm.obsolete_date,GETDATE())
      ELSE 0
    END AS days_obsolete
  INTO #base
  FROM vantagerx..ndc_denorm

  -- Make a copy with info needed for 'base_ndc' creation
  SELECT
    brand,
    form_id,
    size,
    ndc,
    repackaged,
    days_obsolete
  INTO #sorter
  FROM #base

  -- generate the active name list for each ndc
  SELECT
    ndc_code,
    SUBSTRING( STUFF((
      SELECT ' / ' + cast(active_ingredient as nvarchar(max))
    FROM vantagerx..ndc_denorm nd2
    WHERE nd2.ndc_code = nd1.ndc_code
    FOR XML PATH ('')), 1, 1, ''
    ), 3, 1000) AS active
  INTO #active
  FROM vantagerx..ndc_denorm nd1
  GROUP BY ndc_code

  -- Create a table with info generated from other info for improved performance
  SELECT DISTINCT
    ndc,
    ( SELECT TOP 1 ndc FROM #sorter WHERE brand = #base.brand AND form_id = #base.form_id AND size = #base.size ORDER BY repackaged, days_obsolete, ndc  ) AS base_ndc,
    repackaged,
    brand,
    packaging,
    strength,
    days_obsolete
  INTO vantagerx_ndc_info
  FROM #base
  ORDER BY base_ndc, ndc, days_obsolete, repackaged


  CREATE CLUSTERED INDEX [ndc-base_ndc] ON [dbo].[vantagerx_ndc_info]
  (
    [ndc] ASC,
    [base_ndc] ASC
  ) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

  CREATE NONCLUSTERED INDEX [ndc] ON [dbo].[vantagerx_ndc_info]
  (
    [ndc] ASC
  ) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]

  -- gather an ndc / active ingredient cross reference
  SELECT DISTINCT
    ndc_code,
    STUFF((
      SELECT ' / ' + active_ingredient
      FROM vantagerx..ndc_denorm nd2
      WHERE nd2.ndc_code=nd1.ndc_code
      FOR XML PATH('')
  ), 1, 3, '') as active
  INTO #active_names
  FROM vantagerx..ndc_denorm nd1

  -- build the brand name info table
  SELECT DISTINCT
    base_ndc,
    ( nd.brand_description + ' ' + nd.product_strength_description + ' ' + nd.dose_form_description ) as long_brand,
    nd.brand_description AS brand,
    nd.dose_form_description AS dose_form,
    nd.route_description AS route,
    nd.main_multum_drug_code as multum,
    nd.drug_id as drug,
    an.active,
    mcdx.multum_category_id AS drugcat,
    mcsx.multum_category_id AS druggroup,
    nd.gbo as generic,
    nd.csa_schedule AS dea_schedule,
    CASE WHEN otc_status = 'T' THEN 'O' ELSE 'R' END AS rx_otc

  INTO ibex..vantagerx_brand_info
  FROM vantagerx_ndc_info vnd
  LEFT JOIN vantagerx..ndc_denorm nd ON nd.ndc_code = vnd.base_ndc
  LEFT JOIN vantagerx..multum_category_drug_xref mcdx ON mcdx.drug_id = nd.drug_id
  LEFT JOIN vantagerx..multum_category_sub_xref mcsx ON mcsx.sub_category_id = mcdx.multum_category_id
  LEFT JOIN #active_names an ON an.ndc_code = vnd.base_ndc

END;
