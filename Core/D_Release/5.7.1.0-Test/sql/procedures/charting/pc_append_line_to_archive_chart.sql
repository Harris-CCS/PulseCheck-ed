USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_append_line_to_archive_chart') DROP PROCEDURE pc_append_line_to_archive_chart;
GO

CREATE PROCEDURE dbo.pc_append_line_to_archive_chart
    @ibex            CHAR(14)       = NULL
    ,@site           INT            = NULL
    ,@sys_time       CHAR(14)       = NULL
    ,@usr            INT            = NULL
    ,@losecs         VARCHAR(MAX)   = NULL
    ,@lvl            VARCHAR(10)    = NULL
    ,@status         VARCHAR(10)    = NULL
    ,@doc_id         VARCHAR(50)    = NULL
    ,@no_link        VARCHAR(10)    = NULL
    ,@inactive_time  CHAR(14)       = NULL
    ,@inactive_user  INT            = NULL
    ,@table_xref     INT            = NULL
    ,@audio          VARBINARY(MAX) = NULL
    ,@chart_xref     VARCHAR(50)    = NULL
    ,@user_time      CHAR(14)       = NULL
    ,@nct            INT            = NULL
    ,@section        VARCHAR(50)    = NULL
    ,@part           VARCHAR(256)   = NULL
    ,@data           NVARCHAR(MAX)  = NULL
	,@data_source	 char(1)		= NULL
AS
BEGIN
    INSERT INTO charting..archive_charts (ibex, site, sys_time, usr, losecs, lvl, status, doc_id, no_link, inactive_time, inactive_user, table_xref, audio, chart_xref, user_time, nct, section, part, data, data_source)
    VALUES (@ibex, @site, @sys_time, @usr, @losecs, @lvl, @status, @doc_id, @no_link, @inactive_time, @inactive_user, @table_xref, @audio, @chart_xref, @user_time, @nct, @section, @part, @data, @data_source)
END;
