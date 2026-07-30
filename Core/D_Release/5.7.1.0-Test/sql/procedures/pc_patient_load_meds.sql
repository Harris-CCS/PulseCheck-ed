USE IBEX;
GO

IF OBJECT_ID(N'dbo.pc_patient_load_meds', N'P') IS NOT NULL DROP PROCEDURE dbo.pc_patient_load_meds;
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 8/14/2018
-- Description:	Get the information about medication services a patient currently has
-- =============================================
CREATE PROCEDURE [dbo].[pc_patient_load_meds] 
	-- Add the parameters for the stored procedure here
	@ibex char(14),
	@site tinyint,
	@include_details bit = 0,
	@include_actions bit = 0
AS
BEGIN
  SET NOCOUNT ON

  declare @med_info table(
    [id] [int],
	[ibex] [char](14),
	[site] [smallint],
	[losecs] [int],
	[status] [char](1),
	[type] [char](1),
	[name] [varchar](80),
	[route] [varchar](20),
	[unit] [varchar](160),
	[schedule] [char](10),
	[dose] [varchar](160),
	[med_time] [varchar](160),
	[med_repeat] [varchar](160),
	[med_notes] [text],
	[med_barcode] [varchar](40),
	[order_date] [char](14),
	[ack_date] [char](14),
	[hold_date] [char](14),
	[hold_sysdate] [char](14),
	[unhold_date] [char](14),
	[unhold_sysdate] [char](14),
	[cancel_date] [char](14),
	[cancel_sysdate] [char](14),
	[delete_date] [char](14),
	[give_date] [char](14),
	[give_sysdate] [char](14),
	[order_for_usr] [int],
	[order_usr] [int],
	[ack_usr] [int],
	[hold_usr] [int],
	[unhold_usr] [int],
	[cancel_usr] [int],
	[delete_usr] [int],
	[give_usr] [int],
	[iv_type] [varchar](25),
	[iv_site] [int],
	[iv_location] [varchar](255),
	[stop_usr] [int],
	[stop_date] [char](12),
	[stop_sysdate] [char](14),
	[exclude_usr] [int],
	[cpt_losecslink] [int],
	[authentication] [char](1),
	[discontinued_usr] [int],
	[discontinue_sysdate] [char](14),
	[discontinued_sysdate] [char](14),
	[discontinue_date] [char](14),
	[discontinued_date] [char](14),
	[discontinue_usr] [int],
	[rate] [varchar](20),
	[rate_unit] [varchar](20),
	[indication] [varchar](80),
	[data_source] [char](1),
	[iv_edit] [char](1),
	[combo] [varchar](20)
  )

  INSERT into @med_info
  select 	
    [id], 
	[ibex],
	[site],
	[losecs],
	[status],
	[type],
	[name],
	[route],
	[unit],
	[schedule],
	[dose],
	[med_time],
	[med_repeat],
	[med_notes],
	[med_barcode],
	[order_date],
	[ack_date],
	[hold_date],
	[hold_sysdate],
	[unhold_date],
	[unhold_sysdate],
	[cancel_date],
	[cancel_sysdate],
	[delete_date],
	[give_date],
	[give_sysdate],
	[order_for_usr],
	[order_usr],
	[ack_usr],
	[hold_usr],
	[unhold_usr],
	[cancel_usr],
	[delete_usr],
	[give_usr],
	[iv_type],
	[iv_site],
	[iv_location],
	[stop_usr],
	[stop_date],
	[stop_sysdate],
	[exclude_usr],
	[cpt_losecslink],
	[authentication],
	[discontinued_usr],
	[discontinue_sysdate],
	[discontinued_sysdate],
	[discontinue_date],
	[discontinued_date],
	[discontinue_usr],
	[rate],
	[rate_unit],
	[indication],
	[data_source],
	[iv_edit],
	[combo]  
  FROM med
  WHERE ibex=@ibex and site=@site

  SELECT m.[id]
      ,m.[ibex]
      ,m.[site]
      ,m.[losecs]
      ,m.[status]
      ,m.[type]
      ,m.[name]
      ,m.[route]
      ,m.[unit]
      ,m.[schedule]
      ,m.[dose]
      ,m.[med_time]
      ,m.[med_repeat]
      ,m.[med_notes]
      ,m.[med_barcode]
      ,m.[order_date]
      ,m.[ack_date]
      ,m.[hold_date]
      ,m.[hold_sysdate]
      ,m.[unhold_date]
      ,m.[unhold_sysdate]
      ,m.[cancel_date]
      ,m.[cancel_sysdate]
      ,m.[delete_date]
      ,m.[give_date]
      ,m.[give_sysdate]
      ,m.[order_for_usr]
      ,m.[order_usr]
      ,m.[ack_usr]
      ,m.[hold_usr]
      ,m.[unhold_usr]
      ,m.[cancel_usr]
      ,m.[delete_usr]
      ,m.[give_usr]
      ,m.[iv_type]
      ,m.[iv_site]
      ,m.[iv_location]
      ,m.[stop_usr]
      ,m.[stop_date]
      ,m.[stop_sysdate]
      ,m.[exclude_usr]
      ,m.[cpt_losecslink]
      ,m.[authentication]
      ,m.[discontinued_usr]
      ,m.[discontinue_sysdate]
      ,m.[discontinued_sysdate]
      ,m.[discontinue_date]
      ,m.[discontinued_date]
      ,m.[discontinue_usr]
      ,m.[rate]
      ,m.[rate_unit]
      ,m.[indication]
      ,m.[data_source]
      ,m.[iv_edit]
      ,m.[combo]
	  ,qm.[QCPR_med_id]
      ,qm.[product_code]
      ,qm.[procedure_code]	  
	  ,mo.unit as [order_number]
  FROM @med_info m
	left join medord_details mo on mo.ibex = m.ibex and mo.losecs = m.losecs
	left join QCPR_med qm on qm.med_id = m.id

  if @include_details <> 0 begin
	declare @details table([id] [int],
		[losecs] [int],
		[brand_name] [varchar](255),
		[active_name] [varchar](255),
		[drug_route] [varchar](255),
		[drug_form] [varchar](255),
		[drug_strength] [varchar](255),
		[entered_dose] [varchar](40),
		[entered_unit] [varchar](20),
		[drug_db_type] [varchar](1),
		[active_id] [varchar](9),
		[drug_id] [varchar](32),
		[packaging_id] [varchar](32),
		[drug_category_id] [varchar](8),
		[type] [char](1),
		[drug_form_id] [varchar](32),
		[rxcui] [int],
		[procedure_code] [int],
		[product_code] [int],
		[svc] [char](20)
	)

	insert into @details
	SELECT md.[id]
		  ,m.losecs
		  ,md.[brand_name]
		  ,md.[active_name]
		  ,md.[drug_route]
		  ,md.[drug_form]
		  ,md.[drug_strength]
		  ,md.[entered_dose]
		  ,md.[entered_unit]
		  ,md.[drug_db_type]
		  ,md.[active_id]
		  ,md.[drug_id]
		  ,md.[packaging_id]
		  ,md.[drug_category_id]
		  ,md.[type]
		  ,md.[drug_form_id]
		  ,md.[rxcui]
		  ,qmd.procedure_code
		  ,qmd.product_code
		  ,frm.svc as [service]
	FROM @med_info m
		inner join [med_details] md on m.ibex = md.ibex and m.site = md.site and m.losecs = md.losecs
		left join QCPR_med_details qmd on qmd.med_details_id = md.id
		left join frm on frm.ndc = md.packaging_id and frm.site = md.site

	declare @drug_vendor char(1)
	set @drug_vendor = (select substring(o.opts,55,1) from org o where site=@site)

	declare @cvx_mapping table(id int, cvx_code int, rn int)
	if (@drug_vendor = 'M') begin
		insert into @cvx_mapping
		select d.id, c.cvx_code, ROW_NUMBER() over(partition by d.id, c.cvx_code order by c.cvx_code) as rn
		from @details d
		left join vantagerx_ndc_info n on n.ndc=d.packaging_id or n.base_ndc=d.packaging_id
		left join cvx_link c on c.ndc = n.ndc
	end
	else if (@drug_vendor = 'F') begin
		insert into @cvx_mapping
		select d.id, c.cvx_code, ROW_NUMBER() over(partition by d.id, c.cvx_code order by c.cvx_code) as rn
		from @details d
		left join fdb_ndc_info n on n.ndc=d.packaging_id or n.base_ndc=d.packaging_id
		left join cvx_link c on c.ndc = n.ndc
	end

	select d.*, c.cvx_code
	from @details d
	left join @cvx_mapping c on c.id = d.id and c.rn=1 and c.cvx_code is not null
  END
 
  if @include_actions <> 0 begin
	  SELECT ma.[id]
		  ,ma.[losecs]
		  ,ma.[code]
		  ,ma.[description]
		  ,ma.[verbiage]
		  ,ma.[color]
		  ,ma.[entry_user]
		  ,ma.[entry_date]
		  ,ma.[sysdate]
	  FROM @med_info m
		inner join [med_actions] ma on m.ibex = ma.ibex and m.site = ma.site and m.losecs = ma.losecs
	  ORDER BY entry_date
  END

END;



