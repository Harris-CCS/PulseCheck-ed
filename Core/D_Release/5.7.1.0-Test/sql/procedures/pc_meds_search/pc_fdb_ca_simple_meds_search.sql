USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_fdb_ca_simple_meds_search') DROP PROCEDURE pc_fdb_ca_simple_meds_search;
GO

CREATE PROCEDURE dbo.pc_fdb_ca_simple_meds_search
  @limit          INT             = NULL
  ,@med_name      VARCHAR(MAX)    = NULL
AS
BEGIN
  SET NOCOUNT ON;

  SELECT
    DISTINCT TOP (@limit) med_name AS name,
    ( CHARINDEX(@med_name, med_name) - 1000 ) % 1000 AS ct
  FROM
    fdb_ca_allergy_name
  WHERE
    @med_name IS NULL
    OR med_name LIKE '%' + (SELECT * FROM escape_sql(@med_name)) + '%' ESCAPE '\' -- '
  ORDER BY
    ct
    ,name;

  RETURN;
END;
