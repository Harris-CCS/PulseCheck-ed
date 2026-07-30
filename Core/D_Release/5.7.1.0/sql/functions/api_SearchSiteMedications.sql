USE ibex;
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = OBJECT_ID(N'SearchSiteMedications') AND xtype IN (N'TF')) DROP FUNCTION api.SearchSiteMedications;
GO

CREATE FUNCTION api.SearchSiteMedications
(
  @site TINYINT	  = NULL	
  ,@brand VARCHAR(MAX) = NULL
  ,@limit INT          = NULL
)
RETURNS @Result TABLE (
	brand varchar(255)
)
AS
BEGIN
	declare @exact_match char(1)
	,@formulary_cs tinyint
	,@drug_vendor char(1)
	,@inpat char(1)
	,@outpat char(1)
	,@pyxis char(1)

	declare @routed_generic table(routed_generic_id varchar(20))

	select @exact_match = medexactmatch, @formulary_cs = frmcs, @inpat = medinpat, @outpat = medoutpat, @pyxis = medpyxis, @drug_vendor = substring(opts, 55, 1) 
	from org 
	where site = @site

	IF (@exact_match = 'Y') BEGIN
		insert into @routed_generic
		SELECT
		DISTINCT dnum
		FROM frm
		WHERE
			frm.site = @formulary_cs and brand like @brand + '%' and (
				(@inpat = 'N' and @outpat = 'N' and @pyxis = 'N') or
				((@inpat = 'Y' and frm.inpat = 'Y') or (@outpat = 'Y' and frm.outpat = 'Y') or (@pyxis = 'Y' and frm.pyxis = 'Y'))
			)

		insert into @Result
		select distinct frm.brand
		from frm
		inner join @routed_generic rg on rg.routed_generic_id=frm.dnum
		where frm.site=@formulary_cs and (
			(@inpat = 'Y' and frm.inpat = 'Y') or (@outpat = 'Y' and frm.outpat = 'Y') or (@pyxis = 'Y' and frm.pyxis = 'Y')
		)
	  END
	  ELSE BEGIN
		IF (@inpat = 'N' and @outpat = 'N' and @pyxis = 'N') BEGIN
			insert into @routed_generic
			SELECT DISTINCT dnum
			FROM frm
			WHERE
				frm.site = @formulary_cs and brand like @brand + '%' and (
					(@inpat = 'N' and @outpat = 'N' and @pyxis = 'N') or
					((@inpat = 'Y' and frm.inpat = 'Y') or (@outpat = 'Y' and frm.outpat = 'Y') or (@pyxis = 'Y' and frm.pyxis = 'Y'))
				)
		END
		ELSE BEGIN
			IF (@drug_vendor = 'M') BEGIN
				insert into @routed_generic
				SELECT DISTINCT drug_id
				FROM vantagerx..ndc_denorm 
				WHERE brand_description like @brand + '%'
			END
			ELSE IF (@drug_vendor = 'F') BEGIN
				insert into @routed_generic
				SELECT DISTINCT PC_ROUTED_GEN_ID
				FROM fdb_brand_name
				WHERE brand_name like @brand + '%'
			END
			ELSE IF (@drug_vendor = '1') BEGIN
				insert into @routed_generic
				SELECT DISTINCT PC_ROUTED_GEN_ID
				FROM fdb_ca_brand_name
				WHERE brand_name like @brand + '%'
			END
			ELSE IF (@drug_vendor = '2') BEGIN
				insert into @routed_generic
				SELECT DISTINCT drug_id
				FROM vantagerx_ca..ndc_denorm 
				WHERE brand_description like @brand + '%'
			END
		END

		IF (@drug_vendor = 'M') BEGIN 
			insert into @Result
			select distinct nd.brand_description as brand
			from vantagerx..ndc_denorm nd
			inner join @routed_generic rg ON nd.drug_id = rg.routed_generic_id 
		END
		ELSE IF (@drug_vendor = 'F') BEGIN			
			insert into @Result
			select distinct bn.brand_name as brand
			from fdb_brand_name bn
			inner join @routed_generic rg ON bn.PC_ROUTED_GEN_ID = rg.routed_generic_id 
		END
		ELSE IF (@drug_vendor = '1') BEGIN
			insert into @Result
			select distinct bn.brand_name as brand
			from fdb_ca_brand_name bn
			inner join @routed_generic rg ON bn.PC_ROUTED_GEN_ID = rg.routed_generic_id 
		END
		ELSE IF (@drug_vendor = '2') BEGIN
			insert into @Result
			select distinct nd.brand_description as brand
			from vantagerx_ca..ndc_denorm nd
			inner join @routed_generic rg ON nd.drug_id = rg.routed_generic_id 
		END
	END

	RETURN;
END
