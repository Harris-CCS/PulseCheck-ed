USE ibex;
GO

IF EXISTS(SELECT * FROM sys.procedures WHERE name = 'pc_meds_picklist_update') DROP PROCEDURE pc_meds_picklist_update;
GO

CREATE PROCEDURE [dbo].[pc_meds_picklist_update] 
       @picklist_id int,
       @site tinyint,
       @fields varchar(max) = null,
       @drug_id varchar(20),
       @alt_name varchar(100) = null,
       @picklist_type char(1),
	   @external_id varchar(max)
AS
BEGIN
		SET NOCOUNT ON;

		UPDATE [dbo].[picklist] SET primary_drug_id=@drug_id, alt_name=@alt_name WHERE external_id=@external_id AND site=@site AND type=@picklist_type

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

		UPDATE picklist_additional_value 
		SET field_value=OuterQuery.[additional_value]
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
		INNER JOIN picklist_additional_value c ON
			   b.picklist_additional_field_id = c.picklist_additional_field_id AND c.picklist_id = @picklist_id

       RETURN;
END;
