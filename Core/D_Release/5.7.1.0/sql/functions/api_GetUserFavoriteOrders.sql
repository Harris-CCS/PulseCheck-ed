USE [IBEX]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[GetUserFavoriteOrders]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[GetUserFavoriteOrders] END
GO

-- =============================================
-- Author:          <Author,,Name>
-- Create date: <Create Date,,>
-- Description:     <Description,,>
-- =============================================
CREATE FUNCTION [api].[GetUserFavoriteOrders] 
(      
	   @user INT
)
RETURNS @Result TABLE (
	code varchar(20),
	number int,
	svctype int,
	name varchar(80),
	face char(1),
	maxqty int,
	isuserfavorite bit
)
AS
BEGIN
	INSERT INTO @Result
	SELECT svc.code, svc.svc, svc.svctype, svc.name, svc.face, svc.maxqty, 1
    FROM 
		svc
		INNER JOIN cde ON cde.num = svc.svctype
		inner join favorites f on f.favoritenum = svc.svc
		inner join drs on drs.num = f.drsnum
		inner join org on svc.site = org.svccs and org.site = drs.site
    WHERE 
		svc.status = 'A'
		and f.type = 'O'
		and f.drsnum = @user

	RETURN;
END; 
