USE [IBEX]
GO


IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[CreateAuthorizationCode]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[CreateAuthorizationCode] END
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 10/31/2017
-- Description:	Check a mobile device's activation code to see if it's valid
-- =============================================
CREATE PROCEDURE [api].[CreateAuthorizationCode]
	@codeLength int = 6
AS
BEGIN
	declare @random varchar(20) = right('000000' + left(rand()*1000000, @codeLength), @codeLength) 
	declare @tomorrow datetime2 = dateadd(day, 1, getdate())

	insert into authorization_codes(authorization_code, expiration_date)
	values(@random, @tomorrow)

	select @random
END