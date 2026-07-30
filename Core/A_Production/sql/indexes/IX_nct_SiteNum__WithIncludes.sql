USE [IBEX]
GO

SET ANSI_PADDING ON
GO

/****** Object:  Index [IX_nct_SiteNum__WithIncludes]    Script Date: 9/12/2018 9:16:24 AM ******/
CREATE NONCLUSTERED INDEX [IX_nct_SiteNum__WithIncludes] ON [dbo].[nct]
(
	[site] ASC,
	[num] ASC
)
INCLUDE ( 	[dseq],
	[hname],
	[doctype],
	[pseq],
	[aseq],
	[nseq],
	[sseq],
	[iseq],
	[rwx],
	[fseq],
	[p2seq],
	[p3seq],
	[triageview],
	[nopart],
	[i2seq],
	[p4seq],
	[p5seq],
	[i3seq],
	[i4seq],
	[lynxnote],
	[custom],
	[p6seq],
	[p7seq],
	[p8seq]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON) ON [PRIMARY]
GO

