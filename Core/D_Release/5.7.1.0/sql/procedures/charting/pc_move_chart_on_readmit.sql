USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_move_chart_on_readmit') DROP PROCEDURE pc_move_chart_on_readmit;
GO

CREATE PROCEDURE dbo.pc_move_chart_on_readmit
    @ibex        CHAR(14)       = NULL
    ,@site       INT            = NULL
AS
BEGIN
    INSERT INTO charting..active_charts
          (ibex, site, sys_time, usr, losecs, lvl, status, doc_id, no_link, inactive_time, inactive_user, table_xref, audio, chart_xref, user_time, nct, section, part, data)
    SELECT ibex, site, sys_time, usr, losecs, lvl, status, doc_id, no_link, inactive_time, inactive_user, table_xref, audio, chart_xref, user_time, nct, section, part, data
    FROM charting..archive_charts WHERE ibex=@ibex AND site=@site ORDER BY id ASC

    DELETE FROM charting..archive_charts WHERE ibex=@ibex AND site=@site
END;
