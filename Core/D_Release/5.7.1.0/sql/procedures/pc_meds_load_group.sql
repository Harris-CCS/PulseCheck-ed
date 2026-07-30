USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_load_group') DROP PROCEDURE pc_meds_load_group;
GO

CREATE PROCEDURE [dbo].[pc_meds_load_group] 
	@group_id int
AS
BEGIN
    
	SET NOCOUNT ON;
	DECLARE @TypeA char(1) = 'A'
	DECLARE @TypeB char(1) = 'B'
	DECLARE @TypeM char(1) = 'M'

	SELECT TOP 1
		grp.name,
		grp.svctype,
		grp.type,
		grp.dose,
		grp.unit,
		grp.route,
		isnull(qprod.DDID, grp.code) as code,
		qprod.ProcedureCode AS procedure_code,
		qprod.ProductCode AS product_code
	FROM grp
	left join ibex_archive.dbo.QcprProcedureToProducts qprod on ((grp.type = @TypeA or grp.type = @TypeB) and grp.code = convert(varchar, qprod.QcprProductId)) or (grp.type = @TypeM and grp.svctype = qprod.QcprProductId)
	WHERE /*(type=@TypeM OR type=@TypeB OR type=@TypeA) AND*/ grp.id=@group_id
END;
