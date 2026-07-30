if not exists (select num from drs where num = -2)
begin
declare @now char(14)

select @now = convert(char(14), GETDATE(), 112)

set identity_insert drs on
INSERT INTO drs(num, type,status,init,first,last,password,grid,site,
                  addr1,addr2,addr3,city,
                  state,zip,phone,fax,email,direct_address,
                  usradd,usrchg,dateadd,datechg,usrsec,datesec,shw,ibex,home,license,
                  ip,ctr,hospid,apager,dea,ldapdn,msthome,datestamp,prn,sess,
                  bedcol,patcol,agecol,compcol,mdcol,rncol,ordcol,donecol,comcol,dispocol,
                  loscol,rtimecol,pmdadmcol,pmdattcol,pmdrefcol,ward,ptrack,bed,
                  mln,frmprn,disprn,frames,ordprn,scroll,role,autoscroll,labprn,forcepw,rxprn,scan,
                  dept,deptview,tb,timeout,hospid2,lastlogin,penuser,rxcustom,
                  dispotimercol,handhome,hosppass,indcol,roomcol,callbackcol,licnotify,windowsdomainuser,
                  medreccol,subord,broselowcol,ordonly,medprn,loginid)
Values(-2, 'A', 'A', 'INED', 'Insight ED', 'System', '', '', 0,
	'','','','',
	'','','','','','',
	0,0,@now, @now, '', '', '', '', '', '',
	'', 0, '', '', '', '', '', '', '', '',
	'', '', '', '', '', '', '', '', '', '',
	'','','','','','','','',
	'','','','','','','','','','','','',
	'','','','','','','','',
	'','','','','','','','',
	'','N','','N','','INED'
)
set identity_insert drs off
end
