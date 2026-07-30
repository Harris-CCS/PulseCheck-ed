USE [ibex]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_barcode_search') DROP PROCEDURE pc_barcode_search;
GO

create PROCEDURE [dbo].pc_barcode_search
  @search VARCHAR(MAX) = NULL
  ,@limit INT          = NULL
  ,@site  TINYINT      = NULL    
  ,@type  CHAR(4)      = NULL
AS
BEGIN
  SET NOCOUNT ON;

  DECLARE @searcher VARCHAR(MAX)
  SET @searcher = (SELECT * FROM escape_sql(@search)) + '%' 

  SELECT TOP (@limit)
    brand,
    barcode
	FROM bcm
	WHERE site = @site
    AND ( (@type = 'code' AND barcode LIKE @searcher) OR (@type = 'name' AND brand LIKE @searcher) )
    
  RETURN;
END;
