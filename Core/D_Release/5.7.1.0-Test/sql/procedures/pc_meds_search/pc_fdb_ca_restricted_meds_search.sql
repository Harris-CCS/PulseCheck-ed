USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_restricted_meds_search') DROP PROCEDURE pc_fdb_ca_restricted_meds_search;
GO

CREATE PROCEDURE [dbo].[pc_fdb_ca_restricted_meds_search]
  @limit INT              = NULL
  ,@med_name VARCHAR(MAX) = NULL
AS
BEGIN
  SET NOCOUNT ON;
  SELECT DISTINCT TOP (@limit) ORD_MED_DESC_LONG_TM AS name,
    (
      CHARINDEX(@med_name, ORD_MED_DESC_LONG_TM) - 1000
    ) % 1000 AS ct,
    ORD_MED_SORT_ORDER
  FROM
    fdb_ca..ord_med
  WHERE
    ORD_MED_DESC_LONG_TM LIKE '%' + (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\'
  ORDER BY    
    ct, 
    ORD_MED_SORT_ORDER
  RETURN;
END;