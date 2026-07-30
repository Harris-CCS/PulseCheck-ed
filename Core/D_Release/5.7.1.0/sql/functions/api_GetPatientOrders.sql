USE [IBEX]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetPatientOrders]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetPatientOrders] END
GO

CREATE FUNCTION [api].[GetPatientOrders] 
(      
       @siteId TINYINT,
	   @ibex CHAR(14)
)
RETURNS @Result TABLE (
	   id INT,
	   losecs INT,
	   name VARCHAR(80),
	   servicecode VARCHAR(20),
	   statuscode CHAR(2),	  
	   orderer INT,
	   ordererinit CHAR(4),
	   orderingphysician INT,
	   orderdate VARCHAR(14),
	   [type] CHAR(1)
) 
AS
BEGIN  
	INSERT INTO @Result
	SELECT 
	    o.[order_number],
		o.[losecs],
		o.[name],
		o.[alienkey],
		o.[status],						
		o.[usrorder],
		d.[init] AS [usrorderinit],
		o.[doctor],
		o.[dteorder],
		o.[face]
	FROM 
			 ord_info o 
		JOIN org og ON o.[site] = og.[site]
		LEFT JOIN drs d ON o.[usrorder] = d.[num]
	WHERE
			o.[site] = @siteId
		AND o.[ibex] = @ibex

    RETURN;
END; 