USE IBEX;
GO

IF OBJECT_ID(N'dbo.pc_get_ql_tabs', N'P') IS NOT NULL DROP PROCEDURE dbo.pc_get_ql_tabs;
GO

CREATE PROCEDURE dbo.pc_get_ql_tabs
  @site INT = NULL,
  @user INT = NULL,
  @type CHAR(1) = NULL
AS
BEGIN
  -- Stat variables for tracking tab limits and counts.
  DECLARE @rxl_count INT = 0; -- Total rxl row count.
  DECLARE @tab_limit INT = 0; -- Max number of items per tab.
  DECLARE @tab_count INT = 0; -- Number of tabs to generate
  DECLARE @remainder INT = 0; -- Remainder of items after divison.

  -- Variables used by the rxl_cursor.
  DECLARE @tab_item_counter INT;
  DECLARE @start_brand VARCHAR(255);
  DECLARE @end_brand VARCHAR(255);
  DECLARE @rxl_brand VARCHAR(255);

  -- Variables used by the ql_tabs_cursor.
  DECLARE @ql_id INT;
  DECLARE @ql_start_brand VARCHAR(255);
  DECLARE @ql_end_brand VARCHAR(255);

  -- Formulary settings
  DECLARE @rxexact CHAR(1);
  DECLARE @rxinpat CHAR(1);
  DECLARE @rxoutpat CHAR(1);
  DECLARE @rxpyxis CHAR(1);
  DECLARE @frmcs TINYINT;

  SELECT @tab_limit = CASE @type WHEN 'P' THEN rx_ql_user_limit WHEN 'M' THEN ms_ql_user_limit END
  FROM drs
  WHERE site = @site AND num = @user;

  SELECT
    @rxexact = rxexactmatch,
    @rxinpat = rxinpat,
    @rxoutpat = rxoutpat,
    @rxpyxis = rxpyxis,
    @frmcs = frmcs
  FROM ibex.dbo.org
  WHERE site = @site

  -- Populate temp table with minimum data needed to calculate the tabs.
  SELECT DISTINCT brand
  INTO #usr_rxl
  FROM rxl
    LEFT JOIN formulary_match fm ON fm.ndc = rxl.ndc
  WHERE
    rxl.site = @site
    AND rxl.usr = @user
    AND rxl.type = @type
    AND (
      (
        @type = 'P'
        AND (rxl.ndc IS NOT NULL AND rxl.ndc <> '')
        AND (
          'Y' NOT IN(@rxinpat, @rxoutpat, @rxpyxis, @rxexact)
          OR (
            @rxexact = 'Y'
            AND (
              fm.site = @frmcs
              AND ((@rxinpat = 'Y' AND fm.inpat > 2) OR (@rxoutpat = 'Y' AND fm.outpat > 2) OR (@rxpyxis = 'Y' AND fm.pyxis > 2))
            )
          )
          OR (
            (@rxinpat = 'Y' OR @rxoutpat = 'Y' OR @rxpyxis = 'Y')
            AND (
              fm.site = @frmcs
              AND ((@rxinpat = 'Y' AND fm.inpat > 0) OR (@rxoutpat = 'Y' AND fm.outpat > 0) OR (@rxpyxis = 'Y' AND fm.pyxis > 0))
            )
          )
        )
      )
      OR (@type = 'M')
    )
  ORDER BY
    brand ASC;

  -- Stats on the tabs
  SET @rxl_count = @@ROWCOUNT;
  SET @tab_count = @rxl_count / @tab_limit; -- Get the number of tabs based on the number of items and the tab size limit.
  SET @remainder = @rxl_count % @tab_limit;
  IF @remainder > 0 SET @tab_count = @tab_count + 1; -- If there's a remainder, add another tab.

  -- Temp table to hold the quicklist tabs.
  -- Once this is generated, the user's rxl entries need to be deleted, then these temp entries entered into the table for the user.
  IF OBJECT_ID('#ql_tabs') IS NOT NULL DROP TABLE #ql_tabs;
  CREATE TABLE #ql_tabs (
    id INT IDENTITY(1, 1) PRIMARY KEY,
    start_brand VARCHAR(200),
    end_brand VARCHAR(200)
  );

  DECLARE rxl_cursor CURSOR LOCAL FAST_FORWARD
    FOR SELECT brand FROM #usr_rxl;
  OPEN rxl_cursor;
  FETCH NEXT FROM rxl_cursor INTO @rxl_brand;
  SET @tab_item_counter = 1;
  DECLARE @cursor_idx INT = 1;
  WHILE (@cursor_idx <= @rxl_count)
  BEGIN
    IF @tab_item_counter <= @tab_limit
    BEGIN
      -- If this is the first entry for the tab, get the brand.
      IF @tab_item_counter = 1
      BEGIN
        SET @start_brand = @rxl_brand;
      END
      -- If this is the last item in the tab or the last item in the list, get the brand.
      ELSE IF @tab_item_counter = @tab_limit
      BEGIN
        SET @end_brand = @rxl_brand;
        INSERT INTO #ql_tabs (start_brand, end_brand) VALUES (@start_brand, @end_brand);
      END

      IF @cursor_idx = @rxl_count
      BEGIN
        SET @end_brand = @rxl_brand;
        INSERT INTO #ql_tabs (start_brand, end_brand) VALUES (@start_brand, @end_brand);
      END
      SET @tab_item_counter = @tab_item_counter + 1;
    END
    ELSE
    BEGIN
      SET @tab_item_counter = 1;
      CONTINUE;
    END

    SET @cursor_idx = @cursor_idx + 1;
    FETCH NEXT FROM rxl_cursor INTO @rxl_brand;
  END;
  CLOSE rxl_cursor;
  DEALLOCATE rxl_cursor;

  -- SHORTEN TAB NAMES: Iterate through each tab and shorten the start and end of the name based on the previous and next tabs.
  DECLARE ql_tabs_cursor CURSOR LOCAL FAST_FORWARD
    FOR SELECT id, start_brand, end_brand FROM #ql_tabs;
  OPEN ql_tabs_cursor;
  FETCH NEXT FROM ql_tabs_cursor INTO @ql_id, @ql_start_brand, @ql_end_brand;
  WHILE @@FETCH_STATUS = 0
  BEGIN
    DECLARE @prev_end_brand VARCHAR(255) = (SELECT end_brand FROM #ql_tabs WHERE id = @ql_id - 1);
    DECLARE @next_start_brand VARCHAR(255) = (SELECT start_brand FROM #ql_tabs WHERE id = @ql_id + 1);
    DECLARE @new_start_brand VARCHAR(255) = @ql_start_brand;
    DECLARE @new_end_brand VARCHAR(255) = @ql_end_brand;

    -- Get lowest common substring of the brand name for current start from the previous end.
    IF LEN(@prev_end_brand) > 0
    BEGIN
      -- Go through each character and get the index where they diverge.
      DECLARE @idx INT = 1;
      WHILE (@idx <= LEN(@prev_end_brand))
      BEGIN
        IF SUBSTRING(@prev_end_brand, @idx, 1) <> SUBSTRING(@ql_start_brand, @idx, 1)
        BEGIN
          SET @new_start_brand = SUBSTRING(@new_start_brand, 1, @idx);
          BREAK;
        END
        SET @idx = @idx + 1;
      END
    END
    ELSE
      SET @new_start_brand = SUBSTRING(@new_start_brand, 1, 1);

    -- Get lowest common substring of the brand name for the current end to the next start.
    IF LEN(@next_start_brand) > 0
    BEGIN
      -- Go through each character and get the index where they diverge.
      SET @idx = 1;
      WHILE (@idx <= LEN(@next_start_brand))
      BEGIN
        IF SUBSTRING(@next_start_brand, @idx, 1) <> SUBSTRING(@ql_end_brand, @idx, 1)
        BEGIN
          SET @new_end_brand = SUBSTRING(@new_end_brand, 1, @idx);
          BREAK;
        END
        SET @idx = @idx + 1;
      END
    END
    ELSE
      SET @new_end_brand = SUBSTRING(@new_end_brand, 1, 1);

    UPDATE #ql_tabs SET start_brand = @new_start_brand, end_brand = @new_end_brand WHERE id = @ql_id;
    FETCH NEXT FROM ql_tabs_cursor INTO @ql_id, @ql_start_brand, @ql_end_brand;
  END;

  SELECT start_brand, end_brand FROM #ql_tabs;
  RETURN;
END;