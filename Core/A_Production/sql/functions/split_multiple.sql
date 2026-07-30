USE ibex;
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = OBJECT_ID(N'split_multiple') AND xtype IN (N'TF')) DROP FUNCTION split_multiple;
GO

-- @ids is the string that returns multiple column values in a table after parsing 
CREATE FUNCTION split_multiple(@ids VARCHAR(MAX), @delimiter CHAR(1))
  RETURNS @table_ids TABLE (uniq_id int identity(1,1), id VARCHAR(MAX))
AS
BEGIN
  -- Append delimiter
  SET @ids = @ids + @delimiter;

  -- Indexes to keep the position of searching. Start from first character.
  DECLARE
    @loc_start INT = 1
    ,@loc_end INT = 1;

  WHILE @loc_end <= LEN(@ids)
  BEGIN
    SET @loc_end = CHARINDEX(@delimiter, @ids, @loc_end);
    
    -- Substring the next id, cast it to int, and store it in the return table.
    INSERT @table_ids
    SELECT SUBSTRING(@ids, @loc_start, @loc_end - @loc_start);
    
    -- Go to next non comma character.
    SET @loc_start = @loc_end + 1;
    -- Search from the next character.
    SET @loc_end = @loc_end + 1;
  END;
  RETURN;
END;