/****** Object:  View [api].[master_login_vw]    Script Date: 8/26/2017 10:00:00 AM ******/
IF EXISTS(select * FROM sys.views where name = 'master_login_vw') BEGIN DROP VIEW [api].[master_login_vw] END
GO

CREATE VIEW [api].[master_login_vw] AS
	SELECT
		m.id,
		m.login,
		d.init,
		d.windowsdomainuser as [domainlogin],
		d.last + ', ' + d.first as [user_full_name],
		m.usernum,
		d.site AS [siteid],
		d.ctr,
		o.retry,
		o.windowsdomains,
		o.name as [site_name],
		cast(case when SUBSTRING(o.opts, oo.position, 1) = 'Y' then 1 else 0 end as bit) as [site_has_mobile]
	FROM
			 [dbo].[master_login_map] m
		JOIN [dbo].[drs] d ON m.usernum = d.num
		JOIN [dbo].[org] o ON d.[site] = o.[site] AND o.[status] = 'A'
		left join org_option oo on oo.name = 'HANDHELD'
	WHERE
			d.[status] = 'A'
