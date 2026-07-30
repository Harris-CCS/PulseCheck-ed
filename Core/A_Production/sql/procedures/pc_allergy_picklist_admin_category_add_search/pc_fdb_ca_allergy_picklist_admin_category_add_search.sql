USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_allergy_picklist_admin_category_add_search') DROP PROCEDURE pc_fdb_ca_allergy_picklist_admin_category_add_search;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_allergy_picklist_admin_category_add_search
  @limit           INT             = NULL,
  @category        VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT
    TOP (@limit)
    (SELECT DAM_ALRGN_GRP FROM fdb_ca..RDAMAGD1_ALRGN_GRP_DESC WHERE DAM_ALRGN_GRP_DESC = tbl.name) AS cat,
    (SELECT DAM_ALRGN_XSENSE FROM fdb_ca..RDAMCSD1_XSENSIT_ALLERGY_DESC WHERE DAM_ALRGN_XSENSE_DESC = tbl.name) AS class,
    tbl.name 
  FROM
    (SELECT ctg.DAM_ALRGN_GRP_DESC AS name FROM fdb_ca..RDAMAGD1_ALRGN_GRP_DESC ctg WHERE @category IS NULL OR ctg.DAM_ALRGN_GRP_DESC LIKE '%' + (SELECT * FROM escape_sql(@category)) + '%' ESCAPE '\'
    UNION
    SELECT cls.DAM_ALRGN_XSENSE_DESC AS name FROM fdb_ca..RDAMCSD1_XSENSIT_ALLERGY_DESC cls WHERE @category IS NULL OR cls.DAM_ALRGN_XSENSE_DESC LIKE '%' + (SELECT * FROM escape_sql(@category)) + '%' ESCAPE '\')
    AS tbl
  ORDER BY tbl.name

  RETURN;
END;