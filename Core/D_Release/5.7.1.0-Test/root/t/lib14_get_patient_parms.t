#######################################################################
##                                                                   ##
##                                                                   ##
##                 lib14_get_patient_parms.t                         ##
##                                                                   ##
##       Tests the IBEX::HEADER::get_patient_parms routine           ##
##                                                                   ##
##         Checks for:                                               ##
##           -- returning empty string w/o required params           ##
##           -- returning patient_parms                              ##
##           -- returning patient_parms and extra cols               ##
##           -- returning name of table                              ##
##           -- generating wlr('K') when ibex # not found            ##
##                                                                   ##
##                                                                   ##
#######################################################################

use strict;

use Test::More tests => 17;
use TestMethods;

use_ok('IBEX::DB');

my $lib14 = get_root_root() . 'lib14.ibx';
require $lib14;

my $db = IBEX::DB->create();
my $patibex = '19760704120000';##PulseCheck wasn't around in '76, so having an ibex of that time is fine.
my $sql = qq[INSERT INTO pat(ibex,medrec,unit,age,ageunits,gender,admitcode,lname,fname,mname,
			bed,resident,drextender,doctor,firstdoctor,dob,complaint,cmt1,cmt2,cmt3,
			primarynurse,extender,triagenurse,chargenurse,
			eun,site,admitday,paycode,zip,language,race,ssn,acctnum,
			acuity,exitcode,concode,readytogo,admitarea,admitroom,weight,height,readmit,phone,
			vsuser,vsdate,vssys,vsdia,vspulse,vsresp,vstemp,vspain,
			rntimer,rntimerusr,roomtimer,admdoc,attdoc,refdoc,ward,ptrack,
			ord0,ord1,ord2,ord3,ord4,ord5,ord6,ord7,ord8,ord9,ord10,ord11,ord12,ord13,ord14,ord15,ord16,ord17,ord18,ord19,ord20,ord21,ord22,ord23,ord24,ord25,ord26,ord27,ord28,ord29,ord30,ord31,ord32,ord33,ord34,ord35,ord36,ord37,ord38,ord39,ord40,ord41,ord42,ord43,ord44,ord45,ord46,ord47,ord48,ord49,ord50,ord51,ord52,ord53,ord54,ord55,
			vso2,admid,attid,refid,flag,ttranscode,dtranscode,
			survey,person,withdraw,ward2,rntimerset,dept,broselow,
			anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,anycode7,anycode8,
			bilstatus,deptdate,dispo,naalert,follow,cbreason,prevcbstatus,prevcbreason,
			diagnosis,cms,tstatus,regperson,bilstatus2,facilitycoder,profeecoder,id_image)
 		 VALUES('$patibex','132321','',15,'O','','','Getpatparms','Testing','A',
			'testbed1',0,0,0,0,'','','','','',
			0,0,0,0,
			'',255,4,'','','E','','','',
			'','','','N','','','0','0','N','',
			0,'','','','','','','',
			1171549119,'',1171549119,'','','','testward','',
			'','','','','','','','','','',
			'','','','','','','','','','',
			'','','','','','','',
			'','','','','','','', '','','','','','','','','','',
			'','','','','','','','','','','','',
			'','','','','','','',
			'','','N','',0,'test','',
			'','','','','','','','',
			'','200702150818',0,'','','','','',
			'','','22',0,'',0,0,'')];
			
$db->execute($sql);

my $patref = IBEX::HEADER::get_patient_parms('', $patibex, 255);
ok(!$patref, "Returned nothing without passing in db");# 1

$patref = IBEX::HEADER::get_patient_parms($db, '', 255);
ok(!$patref, "Returned nothing without passing in ibex");# 2

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, '');
ok(!$patref, "Returned nothing without passing in site");# 3

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, 255);
ok($patref, "Got IBEX::HEADER::patient_parms from pat");# 4

my $table;
($patref, $table) = IBEX::HEADER::get_patient_parms($db, $patibex, 255);
ok($patref && $table eq 'pat', "Got IBEX::HEADER::patient_parms from pat and pat table name");# 5

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus');
ok($patref && exists($patref->{'bilstatus'}), "Got IBEX::HEADER::patient_parms and one extra col from pat");# 6

($patref, $table) = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus');
ok($patref && exists($patref->{'bilstatus'}) && $table eq 'pat', "Got IBEX::HEADER::patient_parms and one extra col from pat and pat table name");# 7

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus', 'bilstatus2');
ok($patref && exists($patref->{'bilstatus'}) && exists($patref->{'bilstatus2'}), "Got IBEX::HEADER::patient_parms and more than one extra col from pat");# 8

($patref, $table) = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus', 'bilstatus2');
ok($patref && exists($patref->{'bilstatus'}) && exists($patref->{'bilstatus2'}) && $table eq 'pat', "Got IBEX::HEADER::patient_parms and more than one extra col from pat and pat table name");# 9

$sql = "Delete from pat where ibex='$patibex' and site = 255";
$db->execute($sql);

$sql = qq[INSERT INTO hst(ibex,medrec,unit,age,ageunits,gender,admitcode,
          exitcode,exitdate,lname,fname,mname,resident,drextender,doctor,
			    dob,complaint,primarynurse,triagenurse,chargenurse,extender,eun,
			    acuity,site,admitday,losmins,exitday,paycode,concode,zip,language,
			    race,ssn,acctnum,admitarea,admitroom,soundex,weight,height,phone,
			    diagnosis,admid,attid,refid,flag,bill,ttranscode,dtranscode,survey,
			    person,withdraw,anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,anycode7,anycode8,
			    bilstatus,hstresult,extranet,gtime,follow,
			    admdoc,attdoc,refdoc,cms,regperson,firstdoctor,firstresident,
			    firstdrextender,bilstatus2,dept,ward,etlflag,facilitycoder,
			    profeecoder,patnotes,cbreason,bilstatusnotes,bilstatusnotes2,
			    id_image,feun) VALUES('$patibex','$patref->{medrec}','$patref->{unit}',$patref->{'age'},
			    '$patref->{ageunits}','$patref->{gender}','$patref->{admitcode}','',
			    '198303312238','$patref->{lname}','$patref->{fname}','$patref->{mname}',$patref->{'resident'},
			    $patref->{'drextender'},$patref->{'doctor'},'$patref->{dob}','',
			    '$patref->{'primarynurse'}','$patref->{'triagenurse'}','$patref->{'chargenurse'}',
			    $patref->{'extender'},'$patref->{eun}','',255,$patref->{'admitday'},
			    '',9,'$patref->{paycode}','','$patref->{zip}',
			    '$patref->{language}','$patref->{race}','$patref->{ssn}','$patref->{acctnum}',
			    '$patref->{admitarea}','$patref->{admitroom}','','$patref->{weight}',
			    $patref->{height},'$patref->{phone}','$patref->{diagnosis}','$patref->{admid}',
			    '$patref->{attid}','$patref->{refid}','$patref->{flag}','N','$patref->{ttranscode}',
			    '','$patref->{survey}','$patref->{person}','$patref->{withdraw}',
			    'any1','any2','any3','any4',
			    'any5','any6','any7','any8',
			    '$patref->{bilstatus}','','','','nof','$patref->{admdoc}',
			    '$patref->{attdoc}','$patref->{refdoc}','$patref->{cms}','$patref->{'regperson'}',1,2,
			    3,'$patref->{bilstatus2}','$patref->{dept}','$patref->{ward}','N',
			    '$patref->{'facilitycoder'}','$patref->{'profeecoder'}','$patref->{ord45}','nor',
			    '$patref->{bilstatusnotes}','$patref->{bilstatusnotes2}','$patref->{id_image}',
			    'CRIT')];
			    
$db->execute($sql);

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, 255);
ok($patref, "Got IBEX::HEADER::patient_parms from hst");# 10

($patref, $table) = IBEX::HEADER::get_patient_parms($db, $patibex, 255);
ok($patref && $table eq 'hst', "Got IBEX::HEADER::patient_parms from hstt and hst table name");# 11

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus');
ok($patref && exists($patref->{'bilstatus'}), "Got IBEX::HEADER::patient_parms and one extra col from hst");# 12

($patref, $table) = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus');
ok($patref && exists($patref->{'bilstatus'}) && $table eq 'hst', "Got IBEX::HEADER::patient_parms and one extra col from hst and hst table name");# 13

$patref = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus', 'bilstatus2');
ok($patref && exists($patref->{'bilstatus'}) && exists($patref->{'bilstatus2'}), "Got IBEX::HEADER::patient_parms and more than one extra col from hst");# 14

($patref, $table) = IBEX::HEADER::get_patient_parms($db, $patibex, 255, 'bilstatus', 'bilstatus2');
ok($patref && exists($patref->{'bilstatus'}) && exists($patref->{'bilstatus2'}) && $table eq 'hst', "Got IBEX::HEADER::patient_parms and more than one extra col from hst and hst table name");# 15

$sql = "Delete from hst where ibex='$patibex' and site = 255";
$db->execute($sql);

## Since wlr calls exit, I can't call get_patient_parms expecting a wlr('K') and have it work, 
## so I will have have a second script run and get the output there, and check that for the parameter fault
my $perlcall = `perl -e "use strict;use lib '..'; use IBEX::DB;use TestMethods;my \$lib14 = get_root_root() . 'lib14.ibx';require \$lib14;my \$db = IBEX::DB->create();my \$patibex='19760704120000';IBEX::HEADER::get_patient_parms(\$db, \$patibex, 255);"`;
ok($perlcall =~ /t=K/, "Parameter fault when patient not found in pat or hst");# 16
