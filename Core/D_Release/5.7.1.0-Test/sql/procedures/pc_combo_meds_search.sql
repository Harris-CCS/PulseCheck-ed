USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_combo_meds_search') DROP PROCEDURE pc_combo_meds_search;
GO

create PROCEDURE [dbo].[pc_combo_meds_search]
  @med_name VARCHAR(MAX) = NULL
  ,@limit   INT          = NULL
  ,@site    TINYINT      = NULL           
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @search_name VARCHAR(MAX)
  SET @search_name = '%' + (SELECT * FROM escape_sql(@med_name)) + '%'

  SELECT DISTINCT TOP (@limit)
    c2.name AS med_name,
    CHARINDEX(@med_name, c2.name + @med_name) AS ct,
    c2.num AS code,
    CASE
      WHEN c1.altcode = 'X' THEN SUBSTRING(g1.name, 1, CHARINDEX(' : ', g1.name))
      ELSE g1.name
    END AS drug_name,
    g1.dose,
    g1.unit,
    idx.name as unit_name
  FROM cde c1
    left join cde c2 on c2.grptype = c1.num
    left join grp g1 on g1.num = c2.num AND ( g1.type = 'M' OR g1.type = 'B' OR g1.type = 'A' )
    left join grp g2 on g2.num = g1.code
    left join org on org.site = @site
    left join idx on idx.site = org.medunitcs and idx.type = 'BE' and idx.status='A' and idx.id=g1.unit
  WHERE c1.site=@site AND c1.type='T' AND (c1.altcode='I' OR c1.altcode='X')
    AND c2.name LIKE @search_name
  ORDER BY
    ct
    ,med_name
    
  RETURN;
END;
