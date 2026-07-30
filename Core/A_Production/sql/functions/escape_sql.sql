USE ibex;
GO

IF EXISTS(SELECT * FROM INFORMATION_SCHEMA.ROUTINES WHERE ROUTINE_NAME = 'escape_sql') DROP FUNCTION escape_sql;
GO

CREATE FUNCTION dbo.escape_sql
(
	@value VARCHAR(MAX)
)
RETURNS TABLE 
AS
RETURN 
(
	SELECT
    REPLACE(
      REPLACE(
        REPLACE(
          REPLACE(
            REPLACE(
              @value, '%', '\%'
            ), '_', '\_'
          ), '^', '\^'
        ), '[', '\['
      ), ']', '\]'
    )
    AS escaped
);