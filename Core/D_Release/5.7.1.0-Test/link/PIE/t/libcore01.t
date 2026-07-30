# verify access to the program and all modules for libcore01.pm

use strict; 
use warnings;
use Test::More 'no_plan';

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot;
 
our %interfaces = (
   adt => 'adt_',
   monitors => 'mon_',
   order => 'order_num_',
   results => 'results_',
   stats => 'status_',
   mfu => 'mfu_', 
   rcr => 'rcr_',     
   ecd => 'lynx_outbound_',
   bil => 'physician_billing_', 
   chg => 'facility_billing_',     
   txt => 'emr_text_',
   lynxinbound => 'lynxinbound_',   
);     

my @msh_segment = qw( event facility controlid fieldseparator delimiters
                      sendapp receivefacility datetime type source 
                      processid versionid ackcode textmsg );
                      
my $msh_fields = join ( ',', @msh_segment ); 

use constant SITE_CONFIG => {
	'adt' => {  
		'fields' => [  
		  'anyname1','anyname2','anyname3','anyname4','anyname5','anyname6','anyname7', 
		  'anyname8','admdoc','attdoc','refdoc','langcs','paycs','racecs','ttrancs',
		  'admitcs','anycs1','anycs2','anycs3','anycs4','anycs5','anycs6','anycs7',
		  'anycs8','gottriadt','opts','name','pedage','frmcs'
		],
	},
	'mfu' => {  
		'fields' => [  'orderentry', 'frmcs', 'name' ],
	},
	'order' => {  
		'fields' => [  'svccs', 'orderentry', 'gotord', 'gotrad', 'name' ],
	},
	'results' => {  
		'fields' => [ 'svccs','opts','orderentry','gotord','gotrad',
		              'mailroot','smtpserver','smtpport','name' 
		            ],
	},
	'stats' => {  
		'fields' => [ 'svccs','opts','orderentry','gotord','gotrad','frmcs',
		              'mailroot','smtpserver','smtpport','name' 
		            ],
	},	
	'rcr' => {  
		'fields' => [ 'opts' ],
	},	
	'lynxinbound' => {  
		'fields' => [ 'mailroot', 'smtpserver', 'smtpport','name' ],
	},
	'chg' => {  
		'fields' => [ 'gotchg','name'],
	},
	'bil' => {  
		'fields' => [ 'gotbil','name'],
	},	
	'txt' => {  
		'fields' => [ 'gottxt','name'],
	},		
};
		
use constant HL7_SEGMENT_FIELDS => {
	'adt' => {  # missing message.event
		'message' => [ 'facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','source','processid','versionid','ackcode','textmsg' 
		             ],
		'event' => [ 'type' ],
		'patient' => [ 'regtime','class','dob','fname','lname','mname','suffix','acctnum','medrec','person','assignauthority','race',
                   'ethnicity','gender','language','addr1','addr2','city','state','zip','county','homephone','workphone','ssn',
                   'admitarea','admitroom','admitcode','attdrid','attdrfirst','attdrlast','admdrid','admdrfirst','admdrlast',
                   'refdrid','refdrfirst','refdrlast','complaint','ttranscode','withdraw','mergeacctnum','mergemedrec',
                   'unit','anotes','anycode1','anycode2','anycode3','anycode4','anycode5','anycode6','anycode7','anycode8',
                 ],
		'@allergy' => [ 'type_code','code','name','reaction','severity','cmt','source','action','cat_type' ],
		'@medication' => [ 'cat_type','type_code','code','name','reaction','route','dose','units','schedule',
                      'last_taken' ],
		'guarantor' => [ 'name','address','homephone','relation','ssn','employer','empaddress','empphone' ],
		'nextofkin' => [ 'name','relation','address','homephone','workphone' ],
		'insurance' => [ 'planid','companyname','companyaddress','companyphone','groupnumber','authorization','name',
                     'relation','policynumber','planexpiration','planeffective'
                   ],
	},
		'problemlist' => {  
		'message' => [ 'facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','event','source','processid','versionid','ackcode','textmsg' 
		             ],
		'patient' => [ 'medrec','fname','lname','acctnum','attdrid','attdrfirst','attdrlast','admdrid','admdrfirst','admdrlast',
		               'refdrid','refdrfirst','refdrlast','class'
                 ],
		'@problem' => [	'actioncode', 'actiondate', 'code', 'description', 'codesource', 'instanceid', 'episodeid',
				            'resolutiondate', 'statuscode', 'statusdesc', 'statussource', 'onsetdate', 'comment'
				          ],
    'linked' => [	'problemcomments'],				 
	},
	'monitors' => {
		'message' => [ 'event','facility','controlid','fieldseparator','delimiters','sendapp','receivefacility','datetime','type','source','processid','versionid','ackcode','textmsg' ],
		'monitor' => [ 'medrec','lastname','firstname','account','dept','bed','ward','time','monitor' ],
		'@vitals' => [ 'type','code','name','vendor','bpcode','value','units'],
		'patient' => [ 'class' ], 
	},
	'mfu' => {
		'message' => [ 'event','facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','source','processid','versionid','ackcode','textmsg' 
		             ],
		'patient' => [ 'class' ], 
		'masterfile' => [ 'event' ], 		
		'entry' => [ 'primaryid' ], 
		'svc' => [ 'code','department','department_name','chgcode','name','cpt','status','amt','maxqty' ], 
		'@query' => [ 'screen','mnemonic','description','required','type','maxlength','value' ], 	
		'ordcodes' => [ 'typename' ], 			
		'@ordcode' => [ 'id','name' ], 	
		'fax' => [ 'hospid','last','first','status','email','phone','fax','page','apager',
               'addr1','addr2','city','state','zip','faxtype'
             ], 			
		'frm' => [ 'ndc','drugname','alienkey','type' ],          							
	},
	'order' => {
		'message' => [ 'event','facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','source','processid','versionid','ackcode','textmsg'
		             ],
		'patient' => [ 'class' ], 	
		'order' => [ 'acctnum','errormessage','HISordernumber','ibexordernumber' ], 
	},
	'results' => {
		'message' => [ 'event','facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','source','processid','versionid','ackcode','textmsg'
		             ],
		'patient' => [ 'class' ], 
		'result' => [ 'message type','facility','medrec','lastname','firstname','account number' ], 
		'@results' => [ 'source','status','status description','order number','code','name','department',
		                'observation date','specimen date','ordering provider ID', 'ordering provider lname',
		                'ordering provider fname'
		              ],
		'@tests' => [ 'name','range','result','status','units','text','flag','date','comment' ], 
	},
	'stats' => {
		'message' => [ 'event','facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','source','processid','versionid','ackcode','textmsg'
		             ],
		'patient' => [ 'class' ], 
		'result' => [ 'medrec','lastname','firstname','account number' ], 
		'@results' => [ 'source','status','status description','order number','code','name','department',
		               'specimen date','order date','ordering provider ID','cancelreason',
		                'ordering provider lname','ordering provider fname'
		              ],
		'@medications' => [ 'order number','name','code','department','specimen date','ordering provider ID',
		                    'ordering provider lname','ordering provider fname','entry user ID','entry user lname',
		                    'entry user fname','dose','units','notes','repeat','route','schedule' ], 
	},	
	'rcr' => {
		'message' => [ 'event','facility','controlid','fieldseparator','delimiters','sendapp','receivefacility',
		               'datetime','type','source','processid','versionid','ackcode','textmsg'
		             ],
		'patient' => [ 'dob','fname','mname','lname','acctnum','medrec','pidmedrec','person','race',
                   'ethnicity','gender','language','addr1','addr2','city','state','zip','county','homephone',
                   'workphone','ssn','admitarea','admitroom','admitcode','attdrid','attdrfirst','attdrlast',
                   'attdrmid','admdrid','admdrfirst','admdrlast','attdrmid','refdrid','refdrfirst',
                   'refdrlast','refdrmid','othdrid','othdrfirst','othdrlast','othdrmid',
                   'admitdt','mtechvisit','class','dischargedttime','visitreason',
                 ],
		'result' => [ 'facility','medrec','lastname','firstname','account number' ], 
		'results' => [ 'source','status','order date','order control','order number','code','result code',
		                'report','name','department','observation date','specimen date','ordering provider ID',
		                'ordering provider lname','ordering provider fname','ordering provider mname','lab prefix'
		              ],
		'@tests' => [ 'name','range','result','status','units','text','flag','date','comment' ], 
		'@medication' => [ 'type_code','code','name' ], 
		'@ordcode' => [ 'id','name' ],
		'@allergy' => [ 'type_code' ], 		
		'department' => [ 'type','unique doc num','dictatedid','dictatedlast','dictatedfirst','dictatedmid',
		                  'origindate','transcriptdate','contenttype'
		                ], 	
		'order' => [ 'givecode','giveamt','giveunit','orderid','orderidlast','orderidfirst',
		             'givepertimeunit','code','name','route'
		           ],		                			 			
	},		
	'ecd' => {  
		'message' => [ 'fieldseparator','delimiters','encodechars','sendapp','sendapplication','facility',
		               'sendfacility','receiveapplication','receivefacility','event','datetime','type',
		               'controlid','processid','versionid','ackcode','txtmsg','sequencenumber','continuation'
		             ],
		'event' => [ 'typecode','planneddatetime','reasoncode','operatorid','occured','recorddatetime' ],
		'patient' => [ 'setid','dob','fname','lname','mname','suffix','acctnum','medrec','person','race',
                   'ethnicity','gender','language','zip','homephone','ssn','erdoctor',
                   'admitarea','admitroom','admitcode','paycode','complaint','unit','doctor','resident','ward',
                   'bed','exitcode','exitdate','exittype','admittype','vip','service','servicingfacility',
                   'admitdatetime','dischargeddatetime'
                 ],
		'@hgtwgt' => [ 'setid','desc','value','units','status' ],                 
		'@transaction' => [ 'setid','transactionid','batchid','transactiondate','postingdate','transactiontype',
		                    'alienkey','name','descriptionalt','qty','amt','unitamount','dept','insuranceamount',
		                    'cptmods','feeschedule','patienttype','diagnosis_code','diagnosis_code_name','diagnosis_code_type',
				    'performedbycode','orderedbycode','unitcost','fillerordernum','enteredbycode','procedurecode','modifier'
		                  ],
		'insurance' => [ 'class','hospitalservice','ambulatorystatus','type','admitdoctor',
                     'referdoctor','consultdoctor','planid','companyname','companyaddress','companyphone',
                     'groupnumber','authorization','name','relation','policynumber','planexpiration',
                     'planeffective','addr1','addr2','city','state'
                   ],	
		'@diagnosis' => [ 'setid','method','code','code_type','name','trxdate','type','category','approvalindicator',
		                  'reviewcode','outtype','outdays','outcost','versiontype','priority','clinician',
		                  'classification','confidential','attestdatetime','identifier','actioncode'
                    ],
		'@procedure' => [ 'setid','method','alienkey','name','trxdate','type','minutes','anesthesiologist',
		                  'anesthesiacode','anesthesiamins','surgeon','practitioner','consentcode','priority',
		                  'diagnosis_code','diagnosis_code_name','diagnosis_code_type',
				  'codemodifier','drgtype','tissuetypecode','identifier','actioncode'
                    ],
		'@lynxpat' => [ 'ibex','user','problem_id01','problem_id02','problem_id03','problem_id04','problem_id05',
		                  'assessment_group','assessment_count','arrival_group','disposition_group',
		                  'critical_care01','orders_group01','orders_group02','orders_group03','orders_group04',
		                  'orders_group05','process_group01','process_group02','process_group03','process_group04',
		                  'trxdate','calc_lynx_level','calc_level','pick_level','calc_equal_pick','override_description'
                    ], 
		'result' => [ 'facility','medrec','lastname','firstname','account number' ],                                                          	                                     
		'@results' => [ 'source','status','order number','code','name','department','observation date',
		             		'specimen date','ordering provider ID','ordering provider lname','ordering provider fname'
		              ],
		'@observation' => [ 'setid','type','code','description','value','units','status'],
		'@signature' => [ 'name'],
	},
	'bil' => {  
		'message' => [ 'fieldseparator','delimiters','encodechars','sendapp','sendapplication','facility',
		               'sendfacility','receiveapplication','receivefacility','event','datetime','type',
		               'controlid','processid','versionid','ackcode','txtmsg'
		             ],
		'patient' => [ 'dob','fname','lname','mname','suffix','acctnum','medrec','person','race',
                   'ethnicity','gender','language','zip','homephone','ssn',
                   'admitarea','admitroom','admitcode','paycode','complaint','doctor','resident','ward',
                   'bed','exitcode','exitdate','exittype','service','servicingfacility',
                   'admitdatetime','dischargeddatetime'
                 ],            
		'@transaction' => [ 'setid','batchid','transactiondate','postingdate','transactiontype',
		                    'alienkey','name','descriptionalt','qty','amt','dept',
		                    'cptmods','diagnosislist','performedbycode',
		                    'orderedbycode','procedurecode','modifier'
		                  ],
		'insurance' => [ 'class','hospitalservice','ambulatorystatus','type','admitdoctor','attenddoctor',
                     'referdoctor','consultdoctor','planid','companyname','companyaddress','companyphone',
                     'groupnumber','authorization','name','relation','policynumber','planexpiration',
                     'planeffective','addr1','addr2','city','state'
                   ],	
		'@diagnosis' => [ 'setid','alienkey','name','trxdate','type','priority','clinician','classification' ],
		'@procedure' => [ 'setid','alienkey','name','trxdate','practitioner','codemodifier' ],
		'@observation' => [ 'setid','type','description','value','units','status'],		
		'@signature' => [ 'name'],
	},
	'chg' => {  
		'message' => [ 'fieldseparator','delimiters','encodechars','sendapp','sendapplication','facility',
		               'sendfacility','receiveapplication','receivefacility','event','datetime','type',
		               'controlid','processid','versionid','ackcode','txtmsg'
		             ],
		'patient' => [ 'dob','fname','lname','mname','suffix','acctnum','medrec','person','race',
                   'ethnicity','gender','language','zip','homephone','ssn',
                   'admitarea','admitroom','admitcode','paycode','complaint','doctor','resident','ward',
                   'bed','exitcode','exitdate','exittype','service','servicingfacility',
                   'admitdatetime','dischargeddatetime'
                 ],            
		'@transaction' => [ 'setid','batchid','transactiondate','postingdate','transactiontype',
		                    'alienkey','name','descriptionalt','qty','amt','dept',
		                    'cptmods','diagnosislist','performedbycode',
		                    'orderedbycode','procedurecode','modifier'
		                  ],
		'insurance' => [ 'class','hospitalservice','ambulatorystatus','type','admitdoctor','attenddoctor',
                     'referdoctor','consultdoctor','planid','companyname','companyaddress','companyphone',
                     'groupnumber','authorization','name','relation','policynumber','planexpiration',
                     'planeffective','addr1','addr2','city','state'
                   ],	
		'@diagnosis' => [ 'setid','alienkey','name','trxdate','type','priority','clinician','classification' ],
		'@procedure' => [ 'setid','alienkey','name','trxdate','practitioner','codemodifier' ],
		'@observation' => [ 'setid','type','description','value','units','status'],		
		'@signature' => [ 'name'],
	},
	'txt' => {  
		'message' => [ 'fieldseparator','delimiters','encodechars','sendapp','sendapplication','facility',
		               'sendfacility','receiveapplication','receivefacility','event','datetime','type',
		               'controlid','processid','versionid','ackcode','txtmsg','continuation'
		             ],
		'event' => [ 'typecode','planneddatetime'],		             
		'patient' => [ 'dob','fname','lname','mname','suffix','acctnum','medrec','person','race',
                   'ethnicity','gender','language','zip','homephone','ssn','unit',
                   'admitarea','admitroom','paycode','complaint','doctor','resident','ward',
                   'bed','exitcode','exitdate','exittype','service','servicingfacility',
                   'admitdatetime','dischargeddatetime'
                 ], 
		'@hgtwgt' => [ 'setid','desc','value','units','status' ], 
		'request' => [ 'setid','placer','filler','serviceid','triagedatetime','dispodatetime','provider',
		               'status','erattendingdoc','erattendingdocsign','residentdoc','residentdocsign' ], 		                            
		'insurance' => [ 'class','hospitalservice','ambulatorystatus','type','admitdoctor','attenddoctor',
                     'referdoctor','consultdoctor','planid','companyname','companyaddress','companyphone',
                     'groupnumber','authorization','name','relation','policynumber','planexpiration',
                     'addr1','addr2','city','state'
                   ],	
		'@observation' => [ 'setid','type','value','status'],		
		'image' => [ 'path','desc'],
		'document' => [ 'desc'],			
		'@signature' => [ 'name'],
	},		        	        
	'lynxinbound' => {  
		'message' => [ 'fieldseparator','delimiters','sendapp','facility','receivefacility','event','datetime','type',
		               'controlid','processid','versionid','ackcode','textmsg'
 		             ],
		'billing' => [ 'message type','medrec','account number','firstname','lastname','source','type','status',
		               'statusdate','comment'
		             ], 		             
		'patient' => [ 'class'],		
	},	  					              				
};	               		        		              		        		                   		        		      

my $module = 'libcore01.pm';
my $package = 'PIE::CORELIBS'; 

require_ok($module) or exit;

my $mod = $package->new();
isa_ok($mod,$package);


my $file = "$modroot\\libcore01.pm";
print "----- FIND ALL SUBROUTINES IN FILE: $file\n";
open (FD, "$file");
my @prgm;
while (<FD>) {
	chomp;
	if ($_ =~ /^\s*sub\s+(\w+)/) {
	  push(@prgm,$1);
	} 
}

print "----- VERIFY ACCESS TO ALL MODULES\n";
foreach my $sub (@prgm) {
	can_ok($mod, "$sub");
}

print "----- Verify all site config fields\n";
require 'lib12.ibx';
require_ok('lib12.ibx');
for my $interface_type ( keys %interfaces ){
	$mod->{__PACKAGE__} = $interfaces{$interface_type};
	$mod->{msh_site} = 1;
	$mod->_set_siteconf_opts();	
	for my $field ( @{ SITE_CONFIG->{ $interface_type }->{fields} }) {#
		ok( defined $mod->{siteconf}{$field}, "($interface_type) - siteconf $field defined");
	}
}

print "----- Verify all supported fields\n";
my $product = 'pulsecheck';
for my $interface_type ( keys %interfaces ){
	my %fields = $mod->supported_fields($interface_type,$product);
	for my $segment ( keys %{ HL7_SEGMENT_FIELDS->{ $interface_type } }) {#
		for my $fieldname ( @{ HL7_SEGMENT_FIELDS->{ $interface_type }->{$segment} } ) {
			ok( defined $fields{$segment.'.'.$fieldname}, "($interface_type) - supported field $segment.$fieldname defined");
		}
	}
}

