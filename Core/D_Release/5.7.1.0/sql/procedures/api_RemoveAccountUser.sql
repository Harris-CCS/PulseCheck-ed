USE [ibex]
GO


IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[RemoveAccountUser]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[RemoveAccountUser] END
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 10/23/2017
-- Description:	Remove a mapped user from a master account
-- =============================================
CREATE PROCEDURE [api].[RemoveAccountUser] 	
	@login varchar(100),
	@usernum int
AS
BEGIN
	delete from master_login_map where login = @login and usernum = @usernum

	select @@ROWCOUNT as deleted
END
