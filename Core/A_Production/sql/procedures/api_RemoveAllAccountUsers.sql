USE [ibex]
GO

IF EXISTS (SELECT * FROM sysobjects WHERE id = object_id(N'[api].[RemoveAllAccountUsers]') AND OBJECTPROPERTY(id, N'IsProcedure') = 1) BEGIN DROP PROCEDURE [api].[RemoveAllAccountUsers] END
GO

-- =============================================
-- Author:		gaugustine
-- Create date: 10/23/2017
-- Description:	Remove a mapped user from a master account
-- =============================================
CREATE PROCEDURE [api].[RemoveAllAccountUsers] 	
	@login varchar(100)
AS
BEGIN
	delete from master_login_map where login = @login

	select @@ROWCOUNT
END
