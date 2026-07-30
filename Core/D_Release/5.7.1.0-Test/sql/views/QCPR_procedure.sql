USE [ibex]
GO

/****** Object:  View [dbo].[QCPR_procedure]    Script Date: 10/19/2016 9:48:49 AM ******/
IF EXISTS(SELECT * FROM sys.views WHERE name = 'QCPR_procedure')  DROP VIEW [dbo].[QCPR_procedure]
GO

/****** Object:  View [dbo].[QCPR_procedure]    Script Date: 10/19/2016 9:48:49 AM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO


CREATE VIEW [dbo].[QCPR_procedure]
AS
SELECT DISTINCT proc_name.field_value AS [procedure_name], proc_code.field_value AS [procedure_code], p.[site]
FROM        picklist p
           INNER JOIN dbo.picklist_additional_value AS proc_code ON proc_code.picklist_id = p.picklist_id 
          INNER JOIN  dbo.picklist_additional_value AS proc_name ON proc_name.picklist_id = p.picklist_id
		  inner join picklist_additional_field as paf_name on paf_name.picklist_additional_field_id = proc_name.picklist_additional_field_id and paf_name.interface_field = 'procedure_name'
          inner join picklist_additional_field as paf_code on paf_code.picklist_additional_field_id = proc_code.picklist_additional_field_id and paf_code.interface_field = 'procedure_code'
