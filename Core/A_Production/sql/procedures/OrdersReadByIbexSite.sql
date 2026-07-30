create PROCEDURE OrdersReadByIbexSite
	@ibex varchar(14),
	@site tinyint
AS
BEGIN
	SET NOCOUNT ON;

	declare @orders table(
		ibex char(14), [status] char(1), credit char(1), ord_status int, [name] varchar(250), losecs int, face char(1), usr int, doctor int, usrchg int, datechg char(12), thrudate varchar(12), usrsend int, dtesend varchar(12),
		usrorder int, usrdone int, trxdate varchar(12), riskgreen varchar(250), riskred varchar(250), qty int, [service] int, cancelreason varchar(75)
	)

	insert into @orders
	select trx.ibex, trx.status, trx.cr, ord_info.status, trx.name, trx.losecs, trx.face, trx.usr, trx.doctor, trx.usrchg, trx.datechg, trx.thrudate, ord_info.usrsend, ord_info.dtesend,
		ord_info.usrorder, ord_info.usrdone, trx.trxdate, trx.riskgreen, trx.riskred, trx.qty, trx.service, ord_info.cancelreason 
	FROM dbo.trx
        LEFT JOIN dbo.ord_info ON trx.ibex = ord_info.ibex AND trx.losecs = ord_info.losecs
		-- Don't get the trx entries that are actually visit level charges
		inner join dbo.org on org.site = trx.site and org.visitsvc != trx.svctype and org.mdvisitsvc != trx.svctype
	WHERE trx.ibex = @ibex
		and trx.site = @site
		and trx.type = 'Q'
		and trx.service IN (210, 220, 230)
		

	declare @queries table(
		losecs int, display_on_chart char(1), [description] varchar(80), mnemonic varchar(75), [value] varchar(75), display_value varchar(max), usr int, query_ts char(14), [status] char(1), [sequence] smallint
	)

	insert into @queries
	select q.losecs, q.display_on_chart, q.mnemonic, q.description, q.value, q.display_value, q.usr, q.query_ts, q.status, q.sequence
	FROM ord_queries q
		inner join @orders o on q.ibex = o.ibex and q.losecs = o.losecs
	where q.ibex = @ibex

	select ibex, losecs, [status], credit, ord_status, [name], face, usr, doctor, usrchg, datechg, thrudate, usrsend, dtesend,
		usrorder, usrdone, trxdate, riskgreen, riskred, qty, [service], cancelreason
	from @orders

	select losecs, display_on_chart, [description], mnemonic, [value], display_value, usr, query_ts, [status], [sequence]
	from @queries
END
