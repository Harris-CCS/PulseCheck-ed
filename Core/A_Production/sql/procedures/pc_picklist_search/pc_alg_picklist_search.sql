USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_alg_picklist_search') DROP PROCEDURE pc_alg_picklist_search;
GO

CREATE PROCEDURE dbo.pc_alg_picklist_search
  @site       TINYINT       = NULL
  ,@limit     INT           = NULL
  ,@name      VARCHAR(MAX)  = NULL
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @max INT
  SET @max = @limit
  
  SELECT DISTINCT TOP (@max) 
    alg_name AS name
    , '' AS alt_name
    , 0 AS temp
  INTO #info
  FROM ibex..alg_picklist
  WHERE site = @site
    AND  ( alg_name LIKE (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\' OR
           alt_name LIKE (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\' )
  SET @max -= @@ROWCOUNT

  IF ( @max > 0 ) BEGIN
    INSERT INTO #info
    SELECT DISTINCT TOP (@max)
      alt_name AS name
      , '' AS alg_name
      , 0 AS temp
    FROM ibex..alg_picklist
    WHERE site = @site AND alt_name LIKE (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
	SET @max -= @@ROWCOUNT
  END

  IF ( @max > 0 ) BEGIN
    INSERT INTO #info
    SELECT DISTINCT TOP (@max) 
      alg_name AS name
      , '' AS alt_name
      , 1 AS temp
    FROM ibex..alg_picklist
    WHERE site = @site
      AND  ( alg_name LIKE '%' + (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\' OR
             alt_name LIKE '%' + (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\' )
      AND alg_name NOT IN (SELECT name FROM #info)
    SET @max -= @@ROWCOUNT
  END

  IF ( @max > 0 ) BEGIN
    INSERT INTO #info
    SELECT DISTINCT TOP (@max)
      alt_name AS name
      , '' AS alg_name
      ,1 AS temp
    FROM ibex..alg_picklist
    WHERE site = @site AND alt_name LIKE '%' + (SELECT * FROM escape_sql(@name)) + '%' ESCAPE '\'
      AND alt_name NOT IN (SELECT name FROM #info)
	SET @max -= @@ROWCOUNT
  END
  
  SELECT * FROM #info ORDER BY temp, name
  
  RETURN;
END;
