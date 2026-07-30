USE
[ibex]
/****** separate line for USE to make patcher happy ******/

/****** Object:  Index [idx_cde]    Script Date: 1/8/2018 3:09:58 PM ******/
DROP INDEX [idx_cde] ON [dbo].[cde]


/****** Fix cde's name column ******/
alter table cde alter column name nvarchar(80) not null;


/****** Object:  Index [idx_cde]    Script Date: 1/8/2018 3:09:58 PM ******/
CREATE NONCLUSTERED INDEX [idx_cde] ON [dbo].[cde]
(
	[grptype] ASC,
	[site] ASC,
	[type] ASC,
	[status] ASC,
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
