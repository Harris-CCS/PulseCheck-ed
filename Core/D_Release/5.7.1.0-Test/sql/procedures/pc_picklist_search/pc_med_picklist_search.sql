USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_med_picklist_search') DROP PROCEDURE pc_med_picklist_search;
GO

CREATE PROCEDURE dbo.pc_med_picklist_search
  @site       TINYINT       = NULL
  ,@limit     INT           = NULL
  ,@name      VARCHAR(MAX)  = NULL
AS
BEGIN
  SET NOCOUNT ON;
  
  SELECT
    TOP (@limit)
    start.med_name AS name
    ,start.alt_name
    ,0 AS temp
  FROM
    (
		  SELECT
        DISTINCT TOP (@limit) med_name
        ,alt_name
      FROM
        ibex..med_picklist
		  WHERE
        site = @site
        AND
          (
            @name IS NULL
            OR
              (
                med_name LIKE (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
                OR alt_name LIKE (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
              )
          )
      ORDER BY
        med_name
    ) AS start
		  
    UNION
      
    SELECT
      TOP (@limit) middle.med_name AS name
      ,middle.alt_name
      ,1 AS temp
    FROM
      (
		    SELECT
          DISTINCT TOP (@limit) med_name
          ,alt_name
        FROM
          ibex..med_picklist
		    WHERE
          site = @site
          AND
          (
            @name IS NULL
            OR
            (
              med_name LIKE '%' + (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
              AND med_name NOT LIKE (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
            )
          )
        ORDER BY
          med_name
      ) AS middle
    ORDER BY
      temp

  RETURN;
END;