USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_retrieve_lines_from_archive_chart') DROP PROCEDURE pc_retrieve_lines_from_archive_chart;
GO

CREATE PROCEDURE dbo.pc_retrieve_lines_from_archive_chart
    @ibex            CHAR(14)       = NULL
    ,@site           INT            = NULL
AS
BEGIN
    SELECT sys_time, usr, losecs, lvl, status, doc_id, no_link, inactive_time, inactive_user, table_xref, audio, chart_xref, user_time, nct, section, part, data
    FROM charting..archive_charts WHERE ibex=@ibex AND site=@site ORDER BY id ASC
END;
