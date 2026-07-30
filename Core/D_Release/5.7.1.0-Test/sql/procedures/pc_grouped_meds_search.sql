USE [ibex]
GO
/****** Object:  StoredProcedure [dbo].[pc_meds_load_group_data]    Script Date: 2/6/2017 12:56:11 PM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_grouped_meds_search') DROP PROCEDURE pc_grouped_meds_search;
GO

create PROCEDURE [dbo].[pc_grouped_meds_search]
  @med_name VARCHAR(MAX) = NULL
  ,@limit   INT          = NULL
  ,@site    TINYINT      = NULL           
AS
BEGIN
  SET NOCOUNT ON;

  select cde.num 
  into #orderable_med_groups
  from cde 
    inner join org on cde.site=org.svccs and org.site = @site
  where altcode IN ('M','C') AND type='T' AND cde.status='A'

  SELECT
    TOP (@limit)
    grp.name AS med_name,
    grp.dose,
    idx.name as unit,
    cde.name as group_name,
    CHARINDEX(@med_name, grp.name) AS ct,
    grp.num as group_num,
    grp.id as group_id

	FROM
	  grp      
      inner join cde on grp.num = cde.num and cde.type ='G' and grp.site=cde.site
      inner join #orderable_med_groups on cde.grptype = #orderable_med_groups.num
      inner join org on cde.site = org.svccs and org.site = @site
      left join idx on idx.site = org.medunitcs and idx.type = 'BE' and idx.status='A' and idx.id=grp.unit
      left join formulary_match on formulary_match.ndc = grp.code
	WHERE
      grp.name LIKE '%' + (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\'
      and grp.type in('M', 'X', 'V')
      and cde.status = 'A'
      and (
        (grp.type = 'X' or grp.type = 'V') or
        (org.medinpat = 'N' and org.medoutpat = 'N' and org.medpyxis = 'N') or
        (org.medinpat = 'Y' and ((org.medexactmatch = 'N' and formulary_match.inpat > 0) or formulary_match.inpat >= 3)) or
        (org.medoutpat = 'Y' and ((org.medexactmatch = 'N' and formulary_match.outpat > 0) or formulary_match.outpat >= 3)) or
        (org.medpyxis = 'Y' and ((org.medexactmatch = 'N' and formulary_match.pyxis > 0) or formulary_match.pyxis >= 3))
      )
  ORDER BY
    ct
    ,med_name;

  delete #orderable_med_groups

  RETURN;
END;
