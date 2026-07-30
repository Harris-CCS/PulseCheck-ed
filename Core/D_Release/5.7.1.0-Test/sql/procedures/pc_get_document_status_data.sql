USE IBEX;
GO

IF OBJECT_ID(N'dbo.pc_get_document_status_data', N'P') IS NOT NULL DROP PROCEDURE dbo.pc_get_document_status_data;
GO
-- Checkout #9
CREATE PROCEDURE [dbo].[pc_get_document_status_data]
	
	@SITE tinyint = null,
	@FROMDATE_DT varchar(25) = null,
	@THRUDATE_DT varchar(25) = null,
	
	@ALL char(1) = null,  --Y or N
	@TYPE char(1) = null, --N=NURSE, D=DOCTOR, ...
	
	@DOCTOR int = null,
	@NURSE int = null,
	@OTHER int = null,
	
	@USER_SIGNCLAUSE as varchar(1000) = '',
	@TIME_COL as varchar(200) = ''

AS
BEGIN
	SET NOCOUNT ON;
	
	declare @ibexListSQL as nvarchar(max) = ''
	declare @reportDataSQL as nvarchar(max) = ''
	
	declare @CLAUSE_TRX as varchar(1000) = ''
	declare @CLAUSE_HST as varchar(1000) = ''
	
	declare @orders_query as varchar(1000) = ''
	declare @hst_clause as varchar(1000) = ''
	declare @trx_service_type as varchar(1000) = ''


	IF (@TYPE = 'D')
		BEGIN
		--Time to doctor, Time to Resident, Charting (w/o procedures), and final diagnosis
		SET @trx_service_type = '(trx.type = ''S'' and trx.service in (20,22)) OR ' +
								'(trx.type = ''I'' and trx.service < 1000) OR ' +
								'(trx.type = ''Q'' AND trx.service = 201) OR ' 
		IF (@ALL != 'Y')
			set @CLAUSE_TRX = ' AND (usr = @_DOCTOR OR doctor = @_DOCTOR OR resident = @_DOCTOR OR drextender = @_DOCTOR) '
			set @CLAUSE_HST = '(hst.doctor = @_DOCTOR OR hst.resident = @_DOCTOR OR hst.drextender = @_DOCTOR) '
		END

	IF (@TYPE = 'N') 
		BEGIN
		--Time to Nurse, Charting (w/o HPIs)
		SET @trx_service_type = '(trx.type = ''S'' and trx.service = 24) OR ' +
								'(trx.type = ''I'' and trx.service not between 400 and 999 and trx.service < 2001) OR '
	
		IF (@ALL != 'Y')
			set @CLAUSE_TRX = ' AND (usr = @_NURSE OR nurse = @_NURSE OR extender = @_NURSE) '
			set @CLAUSE_HST = '(hst.extender = @_NURSE OR hst.primarynurse = @_NURSE) '
		END

	IF (@TYPE != 'N' AND @TYPE != 'D')
		BEGIN
		--Time to doctor, Time to Resident, Time to Nurse, Charting, and final diagnosis
		SET @trx_service_type = '(trx.type = ''S'' and trx.service in (20,22,24)) OR ' +
								'(trx.type = ''I'' and service < 2001) OR ' +
								'(trx.type = ''Q'' AND trx.service = 201) OR '

		IF (@ALL != 'Y')
			set @CLAUSE_TRX = ' AND (usr = @_OTHER) '
		END

	SET @trx_service_type = @trx_service_type + 
							'(trx.type = ''B'' and trx.service in (10, 30)) OR ' +  --triaged the patient or discharged them (in case they did more than a "Remove from ED")
							'(trx.type = ''Q'') '
  

	SET @ibexListSQL = 'SELECT DISTINCT ibex_dt FROM trx
           WHERE site = @_SITE
             AND status <> ''I''
			 AND trx.ibex_dt BETWEEN @_FROMDATE_DT AND @_THRUDATE_DT '


	IF LEN(@CLAUSE_TRX) > 0
		SET @ibexListSQL = @ibexListSQL + @CLAUSE_TRX

	IF LEN(@USER_SIGNCLAUSE) > 0
		SET @ibexListSQL = @ibexListSQL + @USER_SIGNCLAUSE

	IF LEN(@trx_service_type) > 0
		SET @ibexListSQL = @ibexListSQL + ' AND (' + @trx_service_type + ')'


	DECLARE @temp TABLE (ibex_dt datetime NOT NULL PRIMARY KEY NONCLUSTERED);
	

	INSERT INTO @temp
	EXEC sp_executesql @ibexListSQL, 
		N'@_site tinyint, @_FROMDATE_DT varchar(25), @_THRUDATE_DT varchar(25), @_DOCTOR int, @_NURSE int, @_OTHER int', 
		@_SITE = @SITE, @_FROMDATE_DT = @FROMDATE_DT, @_THRUDATE_DT = @THRUDATE_DT, @_DOCTOR = @DOCTOR, @_NURSE = @NURSE, @_OTHER = @OTHER
	

	DECLARE @ibexList VARCHAR(max)
	SELECT @ibexList = CONCAT(COALESCE(@ibexList + ''',''', ''), CONVERT(VARCHAR(25), ibex_dt, 121))
	FROM @temp
	WHERE ibex_dt IS NOT NULL
	

	IF LEN(@CLAUSE_HST) > 0
		SET @hst_clause = ' OR ' + @CLAUSE_HST


	--type O is non-interface orders, type Q is Charge codes where 210=svc, 220=cpt, 230=custom nurse order
        --Don't include the visit levels for the orders
	SET @orders_query = '((trx.type= ''O'' AND (drs.num = trx.doctor OR drs.num = trx.usrchg))
                    OR (trx.type= ''Q'' AND service IN (210, 220, 230) AND (drs.num = trx.doctor OR drs.num = trx.usrchg)))'

	SET @reportDataSQL = 'SELECT hst.lname, hst.fname, hst.mname, hst.suffix, hst.phone, ' + @TIME_COL + ', hst.age,
             hst.ageunits, hst.ibex, hst.gender, hst.complaint, hst.cms, hst.doctor as hstdoc,
             hst.resident as hstres, hst.primarynurse, hst.drextender as hstdrext,
             hst.extender as hstrnext, hst.firstdoctor, hst.diagnosis, hst.scribe,
             hst.scribe_status, hst.care_coordinator,
             trx.doctor as trxdoctor, trx.resident as trxres, trx.drextender as trxdrext,
             trx.nurse, trx.extender as trxext, trx.usr, trx.service, trx.type, trx.alienkey,
             trx.usrchg, trx.face,
             drs.type as drstype

      FROM trx
      JOIN hst ON hst.ibex_dt = trx.ibex_dt
      JOIN drs ON drs.num = trx.usr OR drs.num = trx.doctor OR drs.num = trx.usrchg
      left join org on org.site = hst.site and (org.visitsvc != '''' or org.mdvisitsvc != '''')
      WHERE
            trx.site = @_SITE
			AND trx.ibex_dt BETWEEN @_FROMDATE_DT AND @_THRUDATE_DT
            AND trx.status <> ''I''
            AND (' + @trx_service_type + ')
            AND (trx.ibex_dt IN (''' + @ibexList + '''))
			AND (trx.svctype = 0 OR (trx.svctype != org.mdvisitsvc AND trx.svctype != org.visitsvc))
            AND (
                  (drs.num = trx.usr)
                  OR (' + @orders_query + ') '
                 + @hst_clause + 
                ')
      ORDER BY hst.lname,hst.fname,hst.mname,hst.suffix,hst.ibex_dt'


	EXEC sp_executesql @reportDataSQL, 
		N'@_site tinyint, @_FROMDATE_DT varchar(25), @_THRUDATE_DT varchar(25), @_DOCTOR int, @_NURSE int, @_OTHER int', 
		@_SITE = @SITE, @_FROMDATE_DT = @FROMDATE_DT, @_THRUDATE_DT = @THRUDATE_DT, @_DOCTOR = @DOCTOR, @_NURSE = @NURSE, @_OTHER = @OTHER
	


  RETURN;
END;