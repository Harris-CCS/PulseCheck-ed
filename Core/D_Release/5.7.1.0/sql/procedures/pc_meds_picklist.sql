USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_picklist') DROP PROCEDURE pc_meds_picklist;
GO

CREATE PROCEDURE [dbo].[pc_meds_picklist] 
       @fields varchar(max) = null,
       @site tinyint,
       @drug_id varchar(20),
       @alt_name varchar(100) = null,
       @picklist_type char(1),
	   @external_id varchar(max),
       @status char(1) = 'A'
AS
BEGIN
       SET NOCOUNT ON;

       INSERT INTO [dbo].[picklist](site, type, primary_drug_id, alt_name, external_id, status)
       VALUES(@site, @picklist_type, @drug_id, @alt_name, @external_id, @status)
       
       DECLARE @picklist_id int = SCOPE_IDENTITY()
       
       DECLARE @FieldValues TABLE(
             [group] INT,
             [id] INT,
             [value] VARCHAR(MAX)
       )

       INSERT INTO @FieldValues
       SELECT 
             grp.uniq_id as 'group', 
             item.uniq_id as 'item_id', 
             item.id as 'value'
       FROM [dbo].[split_multiple] (@fields,'|') grp
       CROSS APPLY [dbo].[split_multiple] (grp.id, '=') item

       INSERT INTO picklist_additional_value(picklist_id, picklist_additional_field_id, field_value)
       SELECT 
             @picklist_id,
             [additional_field_id],
             [additional_value]
       FROM 
       (
             SELECT
                    MAX(CASE WHEN InnerQuery.[id]=1 THEN InnerQuery.value END) AS 'additional_field_id',
                    MAX(CASE WHEN InnerQuery.[id]=2 THEN InnerQuery.value END) AS 'additional_value'
             FROM
             (
                    SELECT 
                           [group],
                           [id],
                           [value]
                    FROM @FieldValues
             ) InnerQuery
             GROUP BY InnerQuery.[group]
       ) OuterQuery 
       INNER JOIN picklist_additional_field b ON 
             OuterQuery.additional_field_id = b.picklist_additional_field_id

       RETURN;
END;
