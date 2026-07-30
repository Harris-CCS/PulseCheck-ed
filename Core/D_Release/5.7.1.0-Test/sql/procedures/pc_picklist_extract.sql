USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_picklist_extract') DROP PROCEDURE pc_picklist_extract;
GO

CREATE PROCEDURE [dbo].[pc_picklist_extract] 
       @site tinyint,
       @type char
AS
BEGIN

	DECLARE @columns NVARCHAR(MAX)

	SELECT   
	   @columns= COALESCE(@columns + ',','') + QUOTENAME(picklist_additional_field_id)
	FROM 
	(
	   SELECT DISTINCT picklist_additional_field_id FROM picklist_additional_field WHERE site = @site and type = @type
	) AdditionalFields

	DECLARE @cmd NVARCHAR(MAX)
	SET @cmd = 'SELECT *
	FROM
	(
	   SELECT a.primary_drug_id, a.site, a.alt_name, b.picklist_additional_field_id, c.field_value 
	   FROM picklist a
			 INNER JOIN  picklist_additional_value c ON a.picklist_id = c.picklist_id
			 INNER JOIN  picklist_additional_field b ON 
					a.site = b.site AND
					c.picklist_additional_field_id = b.picklist_additional_field_id
	) src 
	PIVOT
	(
	   MAX(field_value)
	   FOR [picklist_additional_field_id] IN (' + @columns + ')
	) pvt';

	--Execute dynamic query
	EXEC sp_executesql @cmd
	
END;