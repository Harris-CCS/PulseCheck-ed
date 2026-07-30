USE [IBEX]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[CheckAuthorizationCode]') AND type IN (N'FN', N'IF', N'TF', N'FS', N'FT')) BEGIN DROP FUNCTION [api].[CheckAuthorizationCode] END
GO

-- =============================================
-- Author:		<Author,,Name>
-- Create date: <Create Date,,>
-- Description:	<Description,,>
-- =============================================
create FUNCTION [api].[CheckAuthorizationCode]
(	
	@authorization_code varchar(20)
)
RETURNS @Result table(IsActive bit, UserAccountId varchar(20))
AS
BEGIN
	insert into @Result
	select case when authorization_code_id is null then 0 else 1 end, user_account_id
	from authorization_codes
	where GETDATE() < expiration_date and authorization_code = @authorization_code

	RETURN;
END