USE [ibex]
GO

/****** Object:  View [dbo].[QCPR_product]    Script Date: 10/19/2016 9:51:07 AM ******/
IF EXISTS(SELECT * FROM sys.views WHERE name = 'QCPR_product')  DROP VIEW [dbo].[QCPR_product]
GO

/****** Object:  View [dbo].[QCPR_product]    Script Date: 10/19/2016 9:51:07 AM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW [dbo].[QCPR_product]
AS
SELECT picklist_id, site, primary_drug_id, [Procedure Code] as procedure_code, [Procedure Name] as procedure_name, [Product Code] as product_code, [Product Name] as product_name
	FROM
	(
	   SELECT a.picklist_id, a.site, a.primary_drug_id, b.field, c.field_value 
	   FROM picklist a
			 INNER JOIN  picklist_additional_value c ON a.picklist_id = c.picklist_id
			 INNER JOIN  picklist_additional_field b ON 
					a.site = b.site AND
					c.picklist_additional_field_id = b.picklist_additional_field_id
	) src 
	PIVOT
	(
		MAX(field_value)
		FOR [field] IN ([Procedure Code], [Procedure Name], [Product Code], [Product Name])
	) pvt
