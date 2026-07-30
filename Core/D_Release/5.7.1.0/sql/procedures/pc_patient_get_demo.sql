USE [ibex]
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_patient_get_demo') DROP PROCEDURE pc_patient_get_demo;
GO

create PROCEDURE pc_patient_get_demo
    @ibex varchar(14),
	@site tinyint
AS
BEGIN
    SET NOCOUNT ON;
	declare @codeshare table(ethnicity tinyint, race tinyint, gender_identity tinyint, sexual_orientation tinyint)

	insert into @codeshare(ethnicity, race, gender_identity, sexual_orientation)
	select ethnicitycs, racecs,
	(select cs_site from code_share where cs_name='gender_identity' and site=@site) as 'gender_identity',
	(select cs_site from code_share where cs_name='sexual_orientation' and site=@site) as 'sexual_orientation'
	from org
	where site = @site

	SELECT idx.id,rtrim(name) AS [name],ds.[description] AS standard_description,d.type,d.other_text
	FROM demographics d
	LEFT JOIN idx ON d.id=idx.id AND d.type = idx.type
	LEFT JOIN demographics_admin_map dam ON idx.type=dam.type AND idx.id=dam.code AND idx.site=dam.site
	LEFT JOIN demographics_standards ds ON ds.type=dam.type AND ds.code=dam.standard_code AND ds.site=dam.site
	WHERE d.ibex = @ibex
	AND (
	(idx.type='R' AND idx.site=(SELECT race FROM @codeshare)) OR
	(idx.type='EC' AND idx.site=(SELECT ethnicity FROM @codeshare)) OR
	(idx.type='GI' AND idx.site=(SELECT gender_identity FROM @codeshare)) OR
	(idx.type='SX' AND idx.site=(SELECT sexual_orientation FROM @codeshare)) OR
    (idx.type IS NULL)
	)
END
