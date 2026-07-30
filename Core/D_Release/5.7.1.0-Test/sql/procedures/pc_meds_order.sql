USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_order') DROP PROCEDURE pc_meds_order;
GO

CREATE PROCEDURE [dbo].[pc_meds_order] 
	@site smallint, 
	@ibex char(14),
	@type char(1) = 'M', 
	@status char(1) = 'A',
	@name varchar(80) = '',  
	@route varchar(20) = '', 
	@unit varchar(160) = '', 
	@schedule char(10) = '', 
	@dose varchar(160) = '', 
	@iv_type varchar(25) = null, 
	@iv_site int = null, 
	@iv_location varchar(255) = null, 
	@exclude_usr int = null, 
	@stop_date char(14) = null, 
	@stop_sysdate char(14) = null, 
	@stop_usr int = null, 	 
	@med_time varchar(160) = '', 
	@med_repeat varchar(160) = '',
	@med_notes varchar(max) = null, 
	@order_date char(14) = null, 
	@ack_date char(14) = null, 
	@hold_date char(14) = null, 
	@hold_sysdate char(14) = null, 
	@unhold_date char(14) = null, 
	@unhold_sysdate char(14) = null, 
	@cancel_date char(14) = null, 
	@cancel_sysdate char(14) = null, 
	@delete_date char(14) = null, 
	@give_date char(14) = null, 
	@give_sysdate char(14) = null,
	@order_for_usr int = 0, 
	@order_usr int = 0,
	@ack_usr int = null, 	
	@hold_usr int = null, 
	@unhold_usr int = null, 
	@cancel_usr int = null, 
	@delete_usr int = null, 
	@give_usr int = null, 
	@med_barcode varchar(40) = '', 
	@authentication char(1) = null, 
	@discontinue_date char(14) = null, 
	@discontinue_sysdate char(14) = null, 
	@discontinue_usr int = null, 
	@discontinued_date char(14) = null, 
	@discontinued_sysdate char(14) = null, 
	@discontinued_usr int = null,
	@rate varchar(20) = null,
	@rate_unit varchar(20) = null,
	@product_code int = null,
	@procedure_code int = null,
  @indication varchar(80) = null,
  @combo varchar(20) = null
AS
BEGIN
	SET NOCOUNT ON;

	create table #temp (losecs int)

	insert into #temp(losecs)
	select isnull(max(losecs), 0) as los from trx where ibex = @ibex and site = @site
	union all
	select isnull(max(losecs), 0) as los from med where ibex = @ibex and site = @site

	declare @losecs int = 1
	select @losecs = (max(losecs) + 1) from #temp
	drop table #temp

	insert into med(ibex, site, losecs, type, status, name, route, unit, schedule, dose, iv_type, iv_site, iv_location, exclude_usr, stop_date, stop_sysdate, stop_usr, med_time, med_repeat, med_notes, order_date, ack_date, hold_date, hold_sysdate, unhold_date, unhold_sysdate, cancel_date, cancel_sysdate, delete_date, give_date, give_sysdate, order_for_usr, order_usr, ack_usr, hold_usr, unhold_usr, cancel_usr, delete_usr, give_usr, med_barcode, authentication, discontinue_date, discontinue_sysdate, discontinue_usr, discontinued_date, discontinued_sysdate, discontinued_usr, rate, rate_unit, indication, combo)
	Values(@ibex, @site, @losecs, @type, @status, @name, @route, @unit, @schedule, @dose, @iv_type, @iv_site, @iv_location, @exclude_usr, @stop_date, @stop_sysdate, @stop_usr, @med_time, @med_repeat, @med_notes, @order_date, @ack_date, @hold_date, @hold_sysdate, @unhold_date, @unhold_sysdate, @cancel_date, @cancel_sysdate, @delete_date, @give_date, @give_sysdate, @order_for_usr, @order_usr, @ack_usr, @hold_usr, @unhold_usr, @cancel_usr, @delete_usr, @give_usr, @med_barcode, @authentication, @discontinue_date, @discontinue_sysdate, @discontinue_usr, @discontinued_date, @discontinued_sysdate, @discontinued_usr, @rate, @rate_unit, @indication, @combo)

	if @procedure_code is not null begin
		declare @med_id int
		set @med_id = SCOPE_IDENTITY()

		insert into QCPR_med(med_id, product_code, procedure_code)
		Values(@med_id, @product_code, @procedure_code)
	end

	select @losecs as losecs
END


