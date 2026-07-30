USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_order_details') DROP PROCEDURE pc_meds_order_details;
GO

CREATE PROCEDURE [dbo].[pc_meds_order_details] 
	@ibex char(14), 
	@site smallint,
	@losecs int,
	@brand_name varchar(255) = null,
	@active_name varchar(255) = null,
	@drug_route varchar(255) = null,
	@drug_form varchar(255) = null,
	@drug_form_id varchar(10) = null,
	@drug_strength varchar(255) = null,	
	@drug_db_type varchar(1) = null,
	@active_id varchar(9) = null,
	@drug_id varchar(32) = null, 
	@packaging_id varchar(20),
	@drug_category_id varchar(8) = null,
	@entered_dose varchar(40) = null,
	@entered_unit varchar(20) = null,
	@product_code int = null,
	@procedure_code int = null,
  @rxcui int = null,
	@type char(1) = 'D'
AS
BEGIN
	SET NOCOUNT ON;

  insert into med_details(ibex, site, losecs, brand_name, active_name, drug_route, drug_form, drug_form_id, drug_strength, drug_db_type, active_id, drug_id, packaging_id, drug_category_id, entered_dose, entered_unit, rxcui, type)
	values(@ibex, @site, @losecs, @brand_name, @active_name, @drug_route, @drug_form, @drug_form_id, @drug_strength, @drug_db_type, @active_id, @drug_id, @packaging_id, @drug_category_id, @entered_dose, @entered_unit, @rxcui, @type)

	declare @med_details_id int = SCOPE_IDENTITY()

	if (@product_code is not null) begin
		insert into QCPR_med_details(med_details_id, product_code, procedure_code)
		values(@med_details_id, @product_code, @procedure_code)
	end

	/*
		create an entry in the medord_details table
		when a record is entered in the med_details table;
		we need this so that we have a place to relate a
		hospital order number to our order number, if necessary
	*/
	if not exists (SELECT 1 FROM medord_details WHERE ibex = @ibex AND site = @site AND losecs = @losecs)
	begin
		INSERT INTO medord_details (ibex, site, losecs, status, alienkey, name, flag)
		Values(@ibex, @site, @losecs, 'A', @drug_id, @brand_name, 'O')
	end 

	select @med_details_id as med_details_id
END
