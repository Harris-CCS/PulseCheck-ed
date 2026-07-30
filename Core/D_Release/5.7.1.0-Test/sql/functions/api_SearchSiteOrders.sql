USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[SearchSiteOrders]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[SearchSiteOrders] END
GO

create FUNCTION [api].[SearchSiteOrders]
(
  @site TINYINT	  = NULL	
  ,@name VARCHAR(MAX) = NULL
  ,@limit INT         = NULL
  ,@user int          = NULL
)
RETURNS @Result TABLE (
	number int,
	code varchar(20),
	svctype int,
	name varchar(80),
	face char(1),
	maxqty int,
	isuserfavorite bit
)
AS
BEGIN
	insert into @Result
	SELECT svc.svc, svc.code, case when svc.checkde = 'Y' then 0 else svc.svctype end, svc.name, svc.face, svc.maxqty,
		case when f.favoritenum is null then 0 else 1 end
    FROM svc
	inner join org on svc.site = org.svccs
	INNER JOIN cde ON cde.num = svc.svctype
	left join favorites f on f.favoritenum = svc.svc and f.type = 'O' and f.drsnum = @user
    WHERE svc.status = 'A'
            and svc.name LIKE @name + '%'
			and face NOT IN ('S', '')
            and searchable = 'Y'
			and org.site = @site
	order by
		checkde desc, altcode, svc.name

	RETURN;
END