-- =============================================
-- Author:		gaugustine
-- Create date: 9/20/2017
-- Description:	Get the RcopiaIDs for a given set of NDCs
-- =============================================
CREATE PROCEDURE [dbo].[pc_vantagerx_get_rcopia_mapping] 
	-- Add the parameters for the stored procedure here
	@ndcs varchar(max)
AS
BEGIN
	SET NOCOUNT ON;

	declare @ndc_list table(ndc varchar(11))
	insert into @ndc_list
    SELECT id 
	FROM split(@ndcs, ',') 

	select n.ndc, rcopia 
	from vantagerx_rcopia_mapping f
	inner join @ndc_list n on n.ndc = f.ndc  
END
