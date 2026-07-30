USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[AddAccountUser]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[AddAccountUser] END
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 10/23/2017
-- Description:	Remove a mapped user from a master account
-- =============================================
CREATE PROCEDURE [api].[AddAccountUser] 	
	@login varchar(100),
	@usernum int
AS
BEGIN
	insert into master_login_map(login, usernum)
	values(@login, @usernum)
	
	declare @mapId int = SCOPE_IDENTITY()
	select @mapId
END