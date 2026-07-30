USE [ibex]
GO

/****** Object:  View [api].[share_beds_vw]    Script Date: 7/17/2017 1:19:22 PM ******/
IF EXISTS(select * FROM sys.views where name = 'share_beds_vw') BEGIN DROP VIEW [api].[share_beds_vw] END
GO

/****** Object:  View [api].[share_beds_vw]    Script Date: 7/17/2017 1:19:22 PM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO

CREATE VIEW [api].[share_beds_vw] AS
SELECT
	v.*,
	p.lname,
	p.fname,
	p.mname,
	p.suffix,
	-- Double pipes here had 'name' between them in the Perl code, which doesn't appear to be populated and is definitely not a bed column.
	RTRIM(v.dept) + '|' + RTRIM(v.ward) + '|' + RTRIM(ISNULL(v.bed, '')) + '|' + ISNULL(b.monitor, '') + '||' + ISNULL(b.comment, '') + '|' + ISNULL(b.url, '') AS [id]
FROM 
		 api.occupied_beds_vw v
	JOIN bed b ON v.dept = b.dept AND v.ward = b.ward AND v.bed = b.bed AND b.[site] = v.[site] AND b.[status] <> 'I'
	JOIN ward w ON v.dept = w.dept AND v.ward = w.ward AND w.[site] = v.[site] AND w.[status] <> 'I'
	JOIN api.patient_vw p ON v.ibex = p.ibex AND v.site = p.site