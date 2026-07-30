use strict;

use Test::More 'no_plan';
use TestMethods;
use Data::Dumper;

END{ cleanup(); }

use lib '..';
use_ok('Parse::RecDescent');
use_ok('IBEX::DB');
use_ok('IBEX::Department');
use_ok('IBEX::Ward');

use constant {
  FDB       => TestMethods::FDB_DRUG_DB_TYPE(),
  MULTUM    => TestMethods::MULTUM_DRUG_DB_TYPE(),
  RESP      => 0,
  RULE      => 1,
  WARN      => 2,
};

my $site = 255;

my $key = 'HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Services\\';
my $end = '\\Parameters\\AppParameters';
use Win32::TieRegistry(TiedHash => '%reg');

my $ROOT = $reg{$key.'InSight ED Rules Engine'.$end};
$ROOT =~ s^\/+^\\^g;
$ROOT =~ s/\\+link\\+.*/\\/;
ok($ROOT, 'Location of Rules Engine found');

my $db = IBEX::DB->create();
ok($db, "Got database");

my $org = $db->select_row('SELECT * FROM org WHERE site=?', $site);
my $IBEX_ROOT = $org->{'root'};
my $IBEX_mversion = $org->{'mversion'};
my $org_opts = my $save_opts = $org->{'opts'};
substr($org_opts,54,1) = 'M';

set_field('org',
  "site=$site",
  { 'gotextel' => 'N', 
    'anyname1' => 'AAA',
    'urgcs' => $site,
    'opts' => $org_opts,
  }
);
substr($org_opts, 54, 1, 'M');
substr($org_opts, 214, 1, 'P');
set_field('org', "site=$site", 'opts', $org_opts);

$db->execute('DELETE FROM dept WHERE site=?', $site);  
$db->execute('DELETE FROM ward WHERE site=?', $site);
my $dept = {
  'site'   => $site,
  'dept'   => 'ED',
  'id'     => 'ED',
  'name'   => 'Emergency',
  'status' => IBEX::Department::ACTIVE(),
};
ok(!IBEX::Department::add_dept($dept), "Added test department '$dept->{'name'}'");

my $ward = {
  'site'   => $site,
  'dept'   => 'ED',
  'ward'   => 'Waiting',
  'id'     => 'Waiting',
  'name'   => 'Waiting',
  'type'   => IBEX::Ward::AREA(),
  'status' => IBEX::Ward::ACTIVE(),
};
ok(!IBEX::Ward::add_ward($ward), "Added test ward '$ward->{'dept'} $ward->{'name'}'");

$ward->{'ward'} = $ward->{'id'} = $ward->{'name'} = 'Holding';
$ward->{'type'} = IBEX::Ward::HOLDING_AREA();
ok(!IBEX::Ward::add_ward($ward), "Added test ward '$ward->{'dept'} $ward->{'name'}'");

$ward->{'ward'} = $ward->{'id'} = 'FT';
$ward->{'type'} = IBEX::Ward::AREA();
$ward->{'name'} = 'Fast Track';
ok(!IBEX::Ward::add_ward($ward), "Added test ward '$ward->{'dept'} $ward->{'name'}'");

$db->execute('DELETE FROM idx WHERE site=?', $site);
my $idx = {
  'type'   => 'Z',
  'site'   => $site,
  'id'     => 'CRIT',
  'status' => 'A',
  'name'   => 'Critical',
  'misc'   => '',
  'misc2'  => '',
};
table_insert('idx', $idx);
my $idx = {
  'type'   => 'PL',
  'site'   => $site,
  'id'     => 'ACTV',
  'status' => 'A',
  'name'   => 'Active',
  'misc'   => '',
  'misc2'  => '',
};
table_insert('idx', $idx);
my $idx = {
  'type'   => 'PL',
  'site'   => $site,
  'id'     => 'NORM',
  'status' => 'A',
  'name'   => 'Normal',
  'misc'   => '',
  'misc2'  => '',
};
table_insert('idx', $idx);

my $dr_num = get_test_user($site, 'D');
unless (ok($dr_num, "Doctor Number ($dr_num)")) {
	diag('Test steps involving Doctor Initials will also fail');
}
my $dr = $db->select_row('SELECT * FROM drs WHERE num=?', $dr_num);
my $dr_init = $dr->{'init'};
unless (like($dr_init, qr/\S/, "Doctor Initials ($dr_init)")) {
	diag('Test steps involving Doctor Initials will also fail');
}

my $timer_name;
my $res = $db->select_row('SELECT top 1 name FROM cde WHERE site=? AND type=?', $site, 'W');
if ($res->{'name'} =~ /\S/) {
  $timer_name = $res->{'name'};
} else {
  $timer_name = 'A VALID TIMER';
  my $cde = {
    'type'    => 'W',
    'status'  => 'A',
    'site'    => $site,
    'name'    => $timer_name,
    'dateadd' => '',
    'datechg' => '',
    'usradd'  => 0,
    'usrchg'  => 0,
    'grptype' => 0,
    'altcode' => 'XT',
    'svc'     => '',
  };
  table_insert('cde', $cde);
}
  
my $db_sel = drug_db_info();

my %alg_drug_info = (
	MULTUM() => {
		'drug'       => "'d00022'",
		'class'      => { 'name' => 'ALOE CLASSIFICATION', 'id' => 218  },
		'category'   => { 'name' => 'ALOE DERIVATIVES',    'id' => 281  },
	},
	FDB() => {
		'drug'       => "'G00004002','L002812'",
		'class'      => { 'name' => 'BARBITURATES',        'id' => 6    },
		'category'   => { 'name' => 'Spinach',             'id' => 740  },
	}
);
my %med_drug_info = (
	MULTUM() => {
		'drug'       => "'d00022'",
		'drug_class' => { 'name' => 'ANALGESICS',          'id' => 58   },
		'drug_cat'   => { 'name' => 'SALICYLATES',         'id' => 62   }
	},
	FDB() => {
		'drug'       => "'R01051388','R10488572'",
		'drug_class' => { 'name' => 'ANESTHETICS',         'id' => 3146 },
		'drug_cat'   => { 'name' => 'Estrogens',           'id' => 2752  }
	}
);

my $snomed_oid = '2.16.840.1.113883.6.96';

my %t = (
	'dept' => [
	
		[ '$RULE = ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0) );',
			[ 'TRUE' ]
		],
		[ '$RULE = ( !  $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0) );',
			[ 'NOT TRUE' ]
		],
		[ '$RULE = ( ! ( $self->rule_compare(0,0,[],q[0],q[false],q[0],q[condition],0) ));',
			[ 'NOT ( FALSE )' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0)  ||  $self->rule_compare(0,0,[],q[0],q[false],q[0],q[condition],0) );',
			[ 'TRUE OR FALSE' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0)  || ( ! ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0) )));',
			[ 'TRUE OR ( NOT ( TRUE ))' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0)  || ( ! ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0) )));',
			[ 'TRUE OR ( NOT ( TRUE ))' ]
		],
		[ '$RULE = (( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0)  ||  ! ( $self->rule_compare(0,0,[],q[0],q[true],q[0],q[TRUE],0) )));',
			[ '(TRUE OR  NOT ( TRUE ))' ]
		],
		[ 'Mismatched Parenthesis',
			[ 'NOT(TRUE OR NOT(NOT(TRUE))' ]
		],

		[ 'Mismatched Parenthesis',
			[ '(NOT(TRUE OR NOT(NOT(TRUE))' ]
		],
		[ 'Mismatched Parenthesis',
			[ 'NOT TRUE OR NOT(NOT))(TRUE)' ]
		],
		
		[ '$RULE=1;',
			[ 'RETURN TRUE' ]
		],
		[ '$RULE=0;',
			[ 'RETURN FALSE' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) );',
			[ 'LONGEST STAY > 5:45' ]
		],
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[beds],q[>],q[4],0,1) );',
			[ "THE NUMBER OF BEDS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[total],q[>],q[4],0,1) );',
			[ "THE TOTAL NUMBER OF BEDS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[beds],q[>],q[4],0,1) );',
			[ "THE NUMBER OF BEDS IN THE 'FAST TRACK' > 4"  ]
		],		
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[patients],q[>],q[4],0,1) );',
			[ "THE NUMBER OF WARD PATIENTS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[patients],q[>],q[4],0,1) );',
			[ "THE NUMBER OF WARD PATIENTS IN THE 'FAST TRACK' > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q['.$dr_num.'],q[patients],q[>],q[4],0,1) );',
			[ "THE NUMBER OF WARD PATIENTS FOR DOCTOR INITIALS ('$dr_init') > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q[1],q[patients],q[>],q[4],0,1) );',
			[ "THE NUMBER OF WARD PATIENTS FOR DOCTOR 1 > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without doctor],q[patients without doctor],q[count],q[>],q[4],0) );',
			[ "THE NUMBER OF WARD PATIENTS WITHOUT A DOCTOR > 4"  ]
		],
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[avgstay],q[>],q[4],0,1) );',
			[ "THE AVERAGE LENGTH OF STAY OF PATIENTS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[avgstay],q[>],q[4],0,1) );',
			[ "THE AVERAGE LENGTH OF STAY OF PATIENTS IN THE 'FAST TRACK' > 4"  ]
		],
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[percent],q[>],q[4],0,1) );',
			[ "THE PERCENT OF PATIENTS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[percent],q[>],q[4],0,1) );',
			[ "THE PERCENT OF PATIENTS IN THE 'FAST TRACK' > 4"  ]
		],
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q[],q[patients],q[>],q[4],0,1) );',
			[ "THE PATIENT COUNT OF ALL DOCTORS IS > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[nurse],q[],q[patients],q[>],q[4],1,1) );',
			[ "THE NUMBER OF PATIENTS FOR ANY NURSES IS > 4"  ]
		],
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q[],q[total],q[>],q[4],0,1) );',
			[ 'THE TOTAL LENGTH OF PATIENT STAY FOR ALL DOCTORS IS > 4' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q['.$dr_num.'],q[total],q[>],q[4],0,1) );',
			[ "THE TOTAL LENGTH OF STAY FOR DOCTOR INITIALS('$dr_init') > 4" ],
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[total],q[>],q[4],0,1) );',
			[ "THE TOTAL LENGTH OF STAY OF PATIENTS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[total],q[>],q[4],0,1) );',
			[ "THE TOTAL LENGTH OF STAY OF PATIENTS IN THE 'FAST TRACK' > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q[],q[total],q[>],q[4],0,1) );',
			[ 'THE TOTAL LENGTH OF STAY FOR ALL DOCTORS IS > 4' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q['.$dr_num.'],q[total],q[>],q[4],0,1) );',
			[ "THE TOTAL LENGTH OF PATIENT STAY FOR DOCTOR INITIALS('$dr_init') > 4" ],
		],

		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[avgstay],q[>],q[4],0,1) );',
			[ "THE AVERAGE LENGTH OF STAY OF PATIENTS IN GREET > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[avgstay],q[>],q[4],0,1) );',
			[ "THE AVERAGE LENGTH OF STAY OF PATIENTS IN THE 'FAST TRACK' > 4"  ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q[],q[avgstay],q[>],q[4],1,1) );',
			[ 'THE AVERAGE LENGTH OF STAY OF ANY DOCTOR > 4' ],
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q['.$dr_num.'],q[avgstay],q[>],q[4],0,1) );',
			[ "THE AVERAGE LENGTH OF STAY FOR DOCTOR INITIALS('$dr_init') > 4" ],
		],
		
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor],q[total],q[avgstay],q[>],q[4],0,1) );',
			[ 'THE TOTAL DOCTOR LENGTH OF STAY IS > 4' ]
		],

		[ '$RULE = ( $self->rule_compare(300,0,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) );',
			[ 'LONGEST STAY > 5:45 WITHIN THE LAST 5 MINUTES',
				'LONGEST STAY > 5:45 IN THE LAST 5 MINUTES',
				'LONGEST STAY > 5:45 OVER THE LAST 5 MINUTES',
				'LONGEST STAY > 5:45 OVER THE PAST 5 MINUTES'
			]
		],
		[ '$RULE = ( $self->rule_compare(0,1,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) ); if($RULE > -1){unless($self->{score} >= 5){$RULE=0; }}',
			[ 'LONGEST STAY > 5:45 {1} WITH SCORING GREATER THAN OR EQUAL TO 5',
				'LONGEST STAY > 5:45 {1} WITH A SCORE >= 5'
			]
		],
		[ '$RULE = ( $self->rule_compare(0,2,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) ); if($RULE > -1){unless($self->{score} <= 5){$RULE=0; }}',
			[ 'LONGEST STAY > 5:45 {2} WITH SCORING LESS THAN OR EQUAL TO 5',
				'LONGEST STAY > 5:45 {2} WITH A SCORE <= 5'
			]
		],
		[ '$RULE = ( $self->rule_compare(0,3,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) ); if($RULE > -1){unless($self->{score} == 5){$RULE=0; }}',
			[ 'LONGEST STAY > 5:45 {3} WITH SCORING EQUALS 5',
				'LONGEST STAY > 5:45 {3} WITH A SCORE IS 5',
				'LONGEST STAY > 5:45 {3} WITH A SCORE OF 5',
				'LONGEST STAY > 5:45 {3} WITH A SCORE == 5',
				'LONGEST STAY > 5:45 {3} WITH A SCORE = 5',
			]
		],
		[ '$RULE = ( $self->rule_compare(0,4,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) ); if($RULE > -1){unless($self->{score} ~< 5){$RULE=0; }}',
			[ 'LONGEST STAY > 5:45 {4} WITH SCORING HAS INCREASED 5',
				'LONGEST STAY > 5:45 {4} WITH A SCORE HAVE INCREASED 5',
				'LONGEST STAY > 5:45 {4} WITH A SCORE INCREASED 5',
				'LONGEST STAY > 5:45 {4} WITH A SCORE INCREASED BY 5'
			]
		],
		[ '$RULE = ( $self->rule_compare(0,5,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) ); if($RULE > -1){unless($self->{score} ~> 5){$RULE=0; }}',
			[ 'LONGEST STAY > 5:45 {5} WITH SCORING HAS DECREASED 5',
				'LONGEST STAY > 5:45 {5} WITH A SCORE HAVE DECREASED 5',
				'LONGEST STAY > 5:45 {5} WITH A SCORE DECREASED 5',
				'LONGEST STAY > 5:45 {5} WITH A SCORE DECREASED BY 5'
			]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[total patients],q[total patients],q[count],q[==],q[4],0) );',
			[ 'THE TOTAL NUMBER OF PATIENTS IS 4' ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[greet],q[greet],q[patients],q[>],q[5],0,1) );',
			[ "THE NUMBER OF PATIENTS IN GREET > 5"]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ambulance],q[ambulance],q[patients],q[>],q[5],0,1) );',
			[ 'THE NUMBER OF PATIENTS IN AMBULANCE > 5' ]
		],
		[ q^$RULE = ( $self->rule_compare(0,0,['ED'],q[holding],q[Holding],q[patients],q[>],q[5],0,1) );^,
			[ "IN DEPARTMENT 'EMERGENCY' THE NUMBER OF PATIENTS IN THE 'HOLDING' AREA > 5" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[event],q[1003],q[avgtime],q[>],q[5],0,1) );',
			[ "THE EVENT 'TIME TO ANTIBIOTICS' AVERAGE TIME > :05",
				"EVENT 'TIME TO ANTIBIOTICS' AVERAGE TIME > 0:05",
				"THE 'TIME TO ANTIBIOTICS' EVENT AVERAGE TIME > 0:05",
				"THE AVERAGE 'TIME TO ANTIBIOTICS' > 5"
			]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[event],q[an orders check],q[avgtime],q[>],q[5],0,1) );',
			[ "THE EVENT 'AN ORDERS CHECK' AVERAGE TIME > :05"
			]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without doctor],q[patients without doctor],q[count],q[>],q[1],0) );',
			[ "THERE ARE GREATER THAN 1 PATIENTS WITHOUT A DOCTOR",
				"THERE ARE > 1 PATIENTS WITHOUT A DOCTOR",
				"GREATER THAN 1 PATIENTS ARE WITHOUT A DOCTOR"
			]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without resident],q[patients without resident],q[count],q[>],q[1],0) );',
			[ "THERE ARE > 1 PATIENTS WITHOUT A RESIDENT"]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without doctor extender],q[patients without doctor extender],q[count],q[>],q[1],0) );',
			[ "THERE ARE > 1 PATIENTS WITHOUT A DOCTOR EXTENDER"]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without nurse],q[patients without nurse],q[count],q[>],q[1],0) );',
			[ "THERE ARE > 1 PATIENTS WITHOUT A NURSE"]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without nurse extender],q[patients without nurse extender],q[count],q[>],q[1],0) );',
			[ "THERE ARE > 1 PATIENTS WITHOUT A NURSE EXTENDER"]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[urgency],q[-1],q[patients],q[>],q[3],0) );',
			[ "GREATER THAN 3 PATIENTS WITHOUT AN URGENCY"]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[urgency],q[CRIT],q[patients],q[>],q[3],0) );',
			[ "THERE ARE GREATER THAN 3 'CRITICAL' PATIENTS"]
		],
		[ q^$RULE = ( $self->rule_compare(0,0,['ED'],q[urgency],q[CRIT],q[percent],q[<],q[40],0) );^,
			[ "IN DEPARTMENT 'EMERGENCY' LESS THAN 40% OF PATIENTS ARE 'CRITICAL'",
				"IN DEPARTMENT 'EMERGENCY' < 40% OF PATIENTS ARE 'CRITICAL'"
			]
		],
		[ q^$RULE = ( $self->rule_compare(0,0,['ED'],q[urgency],q[CRIT],q[percent],q[>],q[40],0) );^,
			[ "IN DEPARTMENT 'EMERGENCY' GREATER THAN 40% OF PATIENTS ARE 'CRITICAL'",
				"IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS ARE 'CRITICAL'"
			]
		],
		[ q^$RULE = ( $self->rule_compare(0,0,['ED'],q[urgency],q[CRIT],q[percent],q[>],q[40],0) );^,
			[ "IN DEPARTMENT 'EMERGENCY' GREATER THAN 40% OF PATIENTS ARE 'CRITICAL'",
				"IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS ARE 'CRITICAL'"
			]
		],
		[ q^$RULE = ( $self->rule_compare(0,0,['ED'],q[urgency],q[-1],q[percent],q[>],q[40],0) );^,
			[ "IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS ARE WITHOUT URGENCY",
				"IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS DO NOT HAVE AN URGENCY",
				"IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS HAVE A BLANK URGENCY",
				"IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS WITHOUT AN URGENCY",
				"IN DEPARTMENT 'EMERGENCY' > 40% OF PATIENTS BLANK URGENCY"
			]
		],
		[ q^$RULE = (($self->rule_compare(0,0,[],'runtime', 'runtime', 'runtime', '>=', '540') && $self->rule_compare(0,0,[],'runtime', 'runtime', 'runtime', '<=', '600')));^,
			[ "TIME BETWEEN 9:00 AND 10:00" ]
		],
		[ q^$RULE = (($self->rule_compare(0,0,[],'runtime', 'runtime', 'runtime', '>=', '660') && $self->rule_compare(0,0,[],'runtime', 'runtime', 'runtime', '<=', '780')));^,
			[ "TIME BETWEEN 11:00 AM AND 1:00 PM" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[state],q[],q[em_level],q[==],q[9],1) );',
			[ "EMERGENCY LEVEL BYPASS" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[state],q[],q[em_level],q[==],q[0],1) );',
			[ "EMERGENCY LEVEL 4" ]
		],
		[ q^$RULE = ( $self->rule_compare(0,2,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) ); if($RULE > -1){unless($self->{score} > 4){$RULE=0; }}^,
			[ "LONGEST STAY > 5:45 {2} WITH A SCORE > 4" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[edwin-r],q[edwin-r],q[count],q[==],q[5],0) );',
			[ "THE EDWIN SCORE IS 5" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[resident ratio],q[resident ratio],q[count],q[>],q[10],0) );',
			[ "RESIDENT RATIO GREATER THAN 10" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor ratio],q[doctor ratio],q[count],q[>],q[10],0) );',
			[ "DOCTOR RATIO GREATER THAN 10" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[doctor ratio],q[doctor ratio],q[count],q[>],q[10],0) );',
			[ "THE RATIO OF PATIENTS TO DOCTORS IS GREATER THAN 10" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without doctor],q[patients without doctor],q[count],q[>],q[4],0) );',
			[ "> 4 PATIENTS WITHOUT DOCTOR" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[patients without doctor],q[patients without doctor],q[count],q[>],q[5],0) );',
			[ "THE NUMBER OF PATIENTS WITHOUT A DOCTOR > 5" ]
		],
		[ 'Invalid urgency',
			[ " > 4 'URGENT' PATIENTS" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[urgency],q[CRIT],q[patients],q[>],q[4],0) );',
			[ "> 4 'CRITICAL' PATIENTS" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[urgency],q[-1],q[patients],q[>],q[4],0) );',
			[ "> 4 WITHOUT URGENCY PATIENTS" ]
		],
		[ 'Invalid urgency',
			[ " > 4 PATIENTS 'URGENT'" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[urgency],q[-1],q[patients],q[>],q[4],0) );',
			[ " > 4 PATIENTS ARE WITHOUT AN URGENCY" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[FT],q[percent],q[>],q[20],0,1) );',
			[ "THE 'FAST TRACK' IS > 20% FULL" ]
		],
		[ '$RULE = ( $self->rule_compare(0,0,[],q[ward],q[],q[percent],q[>],q[30],1) );',
			[ "ANY WARD IS > 30% FULL" ]
		],
		[ '$RULE = (( $self->rule_compare(0,0,[],q[patients without doctor],q[patients without doctor],q[count],q[>],q[4],0)  && ( $self->rule_compare(0,0,[],q[longest stay],q[longest stay],q[longest_stay],q[>],q[345],0) )));',
			[ "(> 4 PATIENTS WITHOUT DOCTOR AND (LONGEST STAY > 5:45))" ]
		],
		[ '$RULE = (( $self->rule_compare(0,0,[],q[event],q[1],q[avgtime],q[>],q[20],0,1)  ||  $self->rule_compare(0,0,[],q[greet],q[greet],q[avgstay],q[>],q[20],0,1) ) ||  $self->rule_compare(0,0,[],q[greet],q[greet],q[patients],q[>],q[5],0,1) );',
			[ "(THE EVENT 'TIME OF GREET' AVERAGE TIME > 0:20 OR THE AVERAGE LENGTH OF STAY OF PATIENTS IN GREET > 0:20) OR THE NUMBER OF PATIENTS IN GREET > 5" ]
		],
		[ q^$RULE = (( $self->rule_compare(0,0,['ED'],q[nurse ratio],q[nurse ratio],q[count],q[>],q[5.0],0)  ||  $self->rule_compare(0,0,['ED'],q[doctor ratio],q[doctor ratio],q[count],q[>],q[13.0],0) ) && ( $self->rule_compare(0,0,['ED'],q[holding],q[Holding],q[patients],q[>],q[5],0,1)  ||  $self->rule_compare(0,0,['ED'],q[ward],q[FT],q[patients],q[>],q[5],0,1) ) && ( $self->rule_compare(1200,0,['ED'],q[edwin-r],q[edwin-r],q[count],q[~>],q[0.05],0)  ||  $self->rule_compare(0,0,['ED'],q[patients without doctor],q[patients without doctor],q[count],q[>],q[15],0) ));^	,
		  [ "IN DEPARTMENT 'EMERGENCY' ( THE RATIO OF PATIENTS TO NURSES IS > 5.0 OR THE RATIO OF PATIENTS TO DOCTORS IS > 13.0) AND (THE NUMBER OF PATIENTS IN THE 'HOLDING' AREA > 5 OR THE NUMBER OF PATIENTS IN THE 'FAST TRACK' AREA > 5) AND (EDWIN SCORE HAS DECREASED BY 0.05 OVER THE LAST 0:20 OR THE NUMBER OF PATIENTS WITHOUT A DOCTOR > 15)" ]
		],
	],
	
	'patients' => [
	
		[ q[$RULE = ($self->rule_compare(0,'bool','true','1'));],
			[ 'TRUE' ]
		],
		[ q[$RULE = ( ! $self->rule_compare(0,'bool','true','1'));],
			[ 'NOT TRUE' ]
		],
		[ q[$RULE = ( ! ($self->rule_compare(0,'bool','false','0')));],
			[ 'NOT ( FALSE )' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'bool','true','1') || $self->rule_compare(0,'bool','false','0'));],
			[ 'TRUE OR FALSE' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'bool','true','1') || ( ! ($self->rule_compare(0,'bool','true','1'))));],
			[ 'TRUE OR (NOT(TRUE))' ]
		],
		[ q[$RULE = (($self->rule_compare(0,'bool','true','1')) || ( ! ($self->rule_compare(0,'bool','true','1'))));],
			[ '(TRUE)OR(NOT(TRUE))' ]
		],
		[ q[$RULE = ( ! (($self->rule_compare(0,'bool','true','1')) || ( ! ($self->rule_compare(0,'bool','true','1')))));],
			[ 'NOT((TRUE)OR(NOT(TRUE)))' ]
		],
		[ q[$RULE = ( ! (($self->rule_compare(0,'bool','true','1')) ||  ! ( ! ($self->rule_compare(0,'bool','true','1')))));],
			[ 'NOT((TRUE)OR NOT(NOT(TRUE)))' ]
		],
		[ q[$RULE = ( ! $self->rule_compare(0,'bool','true','1') ||  ! ( ! ($self->rule_compare(0,'bool','true','1'))));],
			[ 'NOT TRUE OR NOT(NOT(TRUE))' ]
		],
		[ 'Mismatched Parenthesis',
			[ 'NOT(TRUE OR NOT(NOT(TRUE))' ]
		],
		[ 'Mismatched Parenthesis',
			[ '(NOT(TRUE OR NOT(NOT(TRUE))' ]
		],
		[ 'Mismatched Parenthesis',
			[ 'NOT TRUE OR NOT(NOT))(TRUE)' ]
		],

		[ q[$RULE = ($self->rule_compare(0,'los','>','6000'));],
			[ 'LENGTH OF STAY > 100:00',
				'LOS > 100:00',
				'LOS GREATER THAN 100:00',
				'THE LOS GREATER THAN 100:00',
				'LOS IS GREATER THAN 100:00'
			]
		],
		[ q[$RULE = ($self->rule_compare(0,'los','<','6000'));],
			[ 'LENGTH OF STAY < 100:00',
				'LOS < 100:00',
				'LOS LESS THAN 100:00',
				'THE LOS LESS THAN 100:00',
				'LOS IS LESS THAN 100:00'
			]
		],
		[ q[$RULE = ($self->rule_compare(0,'los','==','6000'));],
			[ 'LENGTH OF STAY = 100:00','LOS = 100:00',
				'LOS EQUALS 100:00',
				'THE LOS IS 100:00'
			]
		],
		
		[ q[$RULE = ($self->rule_compare(0,'template','541'));],
			[ 'TEMPLATE 541' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'template','212,523..527,1020'));],
			[ 'TEMPLATE IN (212,523..527,1020)' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'timer','>','] . $timer_name . q[','6000'));],
			[ "TIMER '$timer_name' > 100:00",
				"TIMER '$timer_name' GREATER THAN 100:00",
				"THE TIMER '$timer_name' IS GREATER THAN 100:00"
			]
		],
		[ q[$RULE = ($self->rule_compare(0,'timer','==','] . $timer_name . q[','6000'));],
			[ "TIMER '$timer_name' IS 100:00",
				"TIMER '$timer_name' = 100:00"
			]
		],
		[ q[$RULE = ($self->rule_compare(0,'timer','exists','TIME TO DOCTOR'));],
			[ "TIMER 'TIME TO DOCTOR' EXISTS" ]
		],
		[ q[$RULE = ($self->rule_compare(0,'timer','not_exists','TIME TO DOCTOR'));],
			[ "TIMER 'TIME TO DOCTOR' DOES NOT EXIST" ]
		],
		
		[ q[$RULE = ($self->rule_compare(0,'age','>','18615'));],
			[ 'AGE > 51' ]
		],
		[ q[$RULE = (($self->rule_compare(0,'age','>=','18615') && $self->rule_compare(0,'age','<=','32120')));],
			[ 'AGE BETWEEN 51 AND 88' ]
		],
		
		[ q[$RULE = ($self->rule_compare(0,'gender','eq','M'));],
			[ 'GENDER IS MALE' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'gender','ne','F'));],
			[ 'GENDER IS NOT FEMALE' ]
		],
		
		[ q[$RULE = ($self->rule_compare(0,'snomed','AAAA'));],
			[ "CLINICAL IS 'AAAA'" ]
		],
		[ q[$RULE = ( ($self->rule_compare(0,'snomed','AAAA') || $self->rule_compare(0,'snomed','BBBB') || $self->rule_compare(0,'snomed','CCCC "\\'')) );],
			[ q[CLINICAL IN ( 'AAAA', "BBBB", ^CCCC "'^ )] ]
		],
		
		[ q[$RULE = ($self->rule_compare(0,'vs','vssys','==','0'));],
  		[ 'SYSTOLIC NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vssys','==','120'));],
  		[ 'SYSTOLIC IS 120' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vsdia','==','0'));],
			[ 'DIASTOLIC IS NORMAL' ]
		],
			  [ q[$RULE = ($self->rule_compare(0,'vs_val','vsdia','<','80'));],
			[ 'DIASTOLIC LESS THAN 80' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vspulse','!=','0'));],
			[ 'PULSE IS NOT NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vspulse','!=','0'));],
			[ 'PULSE DOES NOT EQUAL 0' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vstemp','!=','0'));],
			[ 'TEMPERATURE IS NOT NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vstemp','!=','100'));],
			[ 'TEMPERATURE != 100' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vspain','==','3'));],
			[ 'PAIN IS ABOVE NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vspain','>=','6'));],
			[ 'PAIN GREATER THAN OR EQUAL TO 6' ]
		],				
	  [ q[$RULE = ($self->rule_compare(0,'vs','vso21','!=','0'));],
			[ 'O2 SATURATION IS NOT NORMAL' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vso21','!=','3'));],
			[ 'O2 SAT IS NOT ABOVE NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vso21','>','95'));],
			[ 'O2 SATURATION > 95' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs_val','vso21','<','90'));],
			[ 'O2 SAT < 90' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vsresp','!=','1'));],
			[ 'RESPIRATION IS NOT BELOW NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vsresp','<=','85'));],
			[ 'RESPIRATION LESS THAN OR EQUAL TO 85' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vsmap','!=','3'));],
			[ 'MAP IS NOT ABOVE NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vsmap','<=','20'));],
			[ 'MAP LESS THAN OR EQUAL TO 20' ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'vs','vsendtidal','!=','1'));],
			[ 'END-TIDAL CO2 IS NOT BELOW NORMAL' ]
		],
		[ q[$RULE = ($self->rule_compare(0,'vs_val','vsendtidal','<=','10'));],
			[ 'END-TIDAL CO2 LESS THAN OR EQUAL TO 10' ]
		],
		
	  [ q[$RULE = ($self->rule_compare(0,'complaint','=~','AAAA'));],
			[ "COMPLAINT CONTAINS 'AAAA'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'complaint','eq','BBBB'));],
			[ "COMPLAINT IS 'BBBB'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'complaint','ne','CCCC'));],
			[ "COMPLAINT IS NOT 'CCCC'" ]
		],

		[ q[$RULE = ($self->rule_compare(0,'chart','FLU VACCINE',''));],
			[ "CHART CONTAINS 'FLU VACCINE'" ]
		],
		[ q[$RULE = ($self->rule_compare(0,'chart','FLU VACCINE','','202'));],
			[ "CHART CONTAINS 'FLU VACCINE' IN TEMPLATE 202" ]
		],
		[ q[$RULE = ($self->rule_compare(0,'chart','FLU VACCINE','','202,523..527,1020'));],
			[ "CHART CONTAINS 'FLU VACCINE' IN TEMPLATES (202,523..527,1020)" ]
		],
		[ q[$RULE = ($self->rule_compare(0,'chart','STOMACH ACHE','','ASSESSMENT'));],
			[ "CHART CONTAINS 'STOMACH ACHE' IN CHART TYPE 'ASSESSMENT'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'chart','AAAA',''));],
			[ "CHART CONTAINS 'AAAA'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'chart','BBBB','normal_chart_text'));],
			[ "CHART CONTAINS NORMAL PHRASE 'BBBB'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'chart','BBBB','abnormal_chart_text'));],
			[ "CHART CONTAINS ABNORMAL PHRASE 'BBBB'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'chart','BBBB','','AAAA'));],
			[ "CHART CONTAINS 'BBBB' IN CHART TYPE 'AAAA'" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'chart','BBBB','','1'));],
			[ "CHART CONTAINS 'BBBB' IN TEMPLATE 1" ]
		],
	  [ q[$RULE = ($self->rule_compare(0,'chart','BBBB','','1,2'));],
			[ "CHART CONTAINS 'BBBB' IN TEMPLATES ( 1, 2 )" ]
		],
		
		[ q[$RULE = ($self->rule_compare(0,'tracking_board','1'));],
			[ "A TRACKING BOARD PATIENT",
			  "PATIENT IS ON THE TRACKING BOARD" ]
		],
		[ q[$RULE = ($self->rule_compare(0,'tracking_board','0'));],
			[ "PATIENT IS NOT ON THE TRACKING BOARD" ]
		],
		
		[ "DRUG 'AAAA' does not exist",
			[ "HOME MEDICATION IS 'AAAA'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','current_meds_drugs',] . $med_drug_info{$db_sel}->{'drug'} . q[));],
			[ "CURRENT MEDICATIONS IS 'COUMADIN'",
			  "HOME MEDICATION IS 'COUMADIN'" ],
		],
		[ "DRUG CLASS 'AAAA' does not exist",
			[ "HOME MEDICATION CLASS 'AAAA'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','current_meds_class','] . $med_drug_info{$db_sel}->{'drug_class'}->{'id'} . q['));],
			[ "HOME MEDICATION CLASS '$med_drug_info{$db_sel}{'drug_class'}->{'name'}'" ],
		],
		[ "DRUG CATEGORY 'AAAA' does not exist",
			[ "CURRENT MEDICATION CATEGORY 'AAAA'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','current_meds_cat','] . $med_drug_info{$db_sel}->{'drug_cat'}->{'id'} . q['));],
			[ "CURRENT MEDICATION CATEGORY '$med_drug_info{$db_sel}{'drug_cat'}->{'name'}'" ],
		],

		[ q[$RULE = ($self->rule_compare(0,'drug_list','alg_drugs',] . $alg_drug_info{$db_sel}->{'drug'} . '));',
			[ "ALLERGY 'COUMADIN'",
			  "PATIENT IS ALLERGIC TO 'COUMADIN'" ],
		],
		[ "ALLERGY CATEGORY 'AAAA' does not exist",
			[ "PATIENT IS ALLERGIC TO CATEGORY 'AAAA'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','alg_cats','] . $alg_drug_info{$db_sel}->{'category'}->{'id'} . q['));],
			[ "PATIENT IS ALLERGIC TO CATEGORY '$alg_drug_info{$db_sel}{'category'}->{'name'}'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','alg_classes','] . $alg_drug_info{$db_sel}{'class'}->{'id'} . q['));],
			[ "PATIENT IS ALLERGIC TO CLASS '$alg_drug_info{$db_sel}{'class'}->{'name'}'" ],
		],
		
		[ "DRUG CLASS 'SALICYLATES' does not exist",
			[ "MEDICATION SERVICE IN THE CLASS 'SALICYLATES' WAS GIVEN" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','med_svc_class_given','] . $med_drug_info{$db_sel}->{'drug_class'}->{'id'} . q['));],
			[ "MEDICATION SERVICE CLASS '$med_drug_info{$db_sel}{'drug_class'}->{'name'}' WAS GIVEN" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','med_svc_cats_given','] . $med_drug_info{$db_sel}{'drug_cat'}->{'id'} . q['));],
			[ "MEDICATION SERVICE CATEGORY '$med_drug_info{$db_sel}{'drug_cat'}->{'name'}' WAS GIVEN" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','med_svc_meds_given',] . $med_drug_info{$db_sel}->{'drug'} . q[));],
			[ "MEDICATION SERVICE 'COUMADIN' WAS GIVEN" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'drug_list','med_svc_meds_ordered',] . $med_drug_info{$db_sel}->{'drug'} . q[));],
			[ "MEDICATION SERVICE 'COUMADIN'" ],
		],
		
		[ q[$RULE = ($self->rule_compare(0,'lab_range','AAAA','== 0'));],
			[ "RESULT 'AAAA' IN RANGE HIGH" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_status','AAAA','eq','BBBB'));],
			[ "RESULT 'AAAA' STATUS IS 'BBBB'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_exist','AAAA'));],
			[ "RESULT 'AAAA' WAS PERFORMED" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_value','AAAA','eq','BBBB'));],
			[ "RESULT 'AAAA' WITH A VALUE OF 'BBBB'" ],
		],
	  [ q[$RULE = ($self->rule_compare(0,'lab_value','AAAA','eq','6'));],
			[ "RESULT 'AAAA' WITH A VALUE OF '6'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_value','AAAA','==','6'));],
			[ "RESULT 'AAAA' WITH A VALUE OF 6" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_value','AAAA','>','32'));],
			[ "RESULT 'AAAA' WITH A VALUE > 32" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_value','AAAA','>','32'));],
			[ "RESULT 'AAAA' WITH A VALUE GREATER THAN 32" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'lab_value','AAAA','eq','BBBB'));],
			[ "RESULT 'AAAA' VALUE OF 'BBBB'" ],
		],
		
		[ q[$RULE = ($self->rule_compare(0,'diagnosis','eq','AAAA'));],
			[ "FINAL DIAGNOSIS IS 'AAAA'" ],
		],
		
		[ q[$RULE = (($self->rule_compare(0,'weight','>=','10') && $self->rule_compare(0,'weight','<=','50')));],
			[ "WEIGHT BETWEEN 10 AND 50" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'weight','>','50'));],
			[ "WEIGHT > 50" ],
		],
		
		[ q[$RULE = ($self->rule_compare(0,'code_list','icd_list','AAA'));],
			[ "ICD9 CODE 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'code_list','icd_list','AAA') || $self->rule_compare(0,'code_list','icd_list','BBB')) );],
			[ "ICD9 IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'code_list','cpt_list','AAA'));],
			[ "CPT CODE 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'code_list','cpt_list','AAA') || $self->rule_compare(0,'code_list','cpt_list','BBB')) );],
			[ "CPT IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'code_list','svc_list','AAA'));],
			[ "SVC CODE 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'code_list','svc_count','AAA','>','5'));],
			[ "SERVICE CODE 'AAA' COUNT > 5" ,
			  "SVC CODE 'AAA' WITH COUNT > 5" ],
			WARN, 
		],
    [ q[$RULE = ($self->rule_compare(0,'code_list','svc_query','XRAY','QUERY NAME','SELECT'));],
			[ "SVC CODE 'XRAY' WITH QUERY 'QUERY NAME' = 'SELECT'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'code_list','svc_list','AAA') || $self->rule_compare(0,'code_list','svc_list','BBB')) );],
			[ "SVC IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'code_list','cbd_group','AAA'));],
			[ "CBD GROUP 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'code_list','cbd_group','AAA') || $self->rule_compare(0,'code_list','cbd_group','BBB')) );],
			[ "CBD IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		
		[ q[$RULE = ($self->rule_compare(0,'idx','Z','eq','AAA'));],
			[ "URGENCY CODE 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'idx','Z','eq','AAA') || $self->rule_compare(0,'idx','Z','eq','BBB')) );],
			[ "URGENCY CODE IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'idx','5','eq','AAAA\\'S'));],
			[ q{DISPOSITION TRANSPORT CODE "AAAA'S"} ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'idx','E','eq','AAA') || $self->rule_compare(0,'idx','E','eq','BBB')) );],
			[ "DISPOSITION CODE IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'idx','ET','eq','TTT'));],
			[ "DISPOSITION TYPE CODE 'TTT'" ],
			WARN,
		],
    
		[ q[$RULE = ($self->rule_compare(0,'problem','exists'));],
			[ "PROBLEM EXISTS" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'problem','name_status','XYZ','ACTV'));],
			[ "PROBLEM 'XYZ' WITH STATUS 'ACTIVE'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'problem','name_count','XYZ','>','2'));],
			[ "PROBLEM 'XYZ' COUNT > 2" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'problem','system_code_exists','] . $snomed_oid . q[','ABC'));],
    	[ "PROBLEM 'SNOMED' WITH CODE IN ( 'ABC' ) EXISTS" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'problem','system_code_status','] . $snomed_oid . q[','ABC','ACTV'));],
    	[ "PROBLEM 'SNOMED' WITH CODE IN ( 'ABC' ) AND STATUS IN ( 'ACTIVE' )" ],
		],
		[ q[$RULE = ( ($self->rule_compare(0,'problem','system_code_status','] . $snomed_oid . q[','ABC','ACTV') || $self->rule_compare(0,'problem','system_code_status','] . $snomed_oid . q[','DEF','ACTV')) );],
    	[ "PROBLEM 'SNOMED' WITH CODE IN ( 'ABC','DEF' ) AND STATUS IN ( 'ACTIVE' )" ],
		],
		[ q[$RULE = ( ($self->rule_compare(0,'problem','system_code_status','] . $snomed_oid . q[','ABC','ACTV') || $self->rule_compare(0,'problem','system_code_status','] . $snomed_oid . q[','ABC','NORM')) );],
    	[ "PROBLEM 'SNOMED' WITH CODE IN ( 'ABC' ) AND STATUS IN ( 'ACTIVE','NORMAL' )" ],
		],
		[ q[PROBLEM code system 'XYZ' does not exist],
    	[ "PROBLEM 'XYZ' WITH CODE IN ( 'ABC' ) AND STATUS IN ( 'ACTIVE','NORMAL' )" ],
		],
		[ q[PROBLEM status 'JUNK' does not exist],
    	[ "PROBLEM 'SNOMED' WITH CODE IN ( 'ABC' ) AND STATUS IN ( 'JUNK' )" ],
		],

		[ q[$RULE = ($self->rule_compare(0,'idx','6','eq','AAA'));],
			[ "TRIAGE TRANSPORT CODE 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'idx','6','eq','AAA') || $self->rule_compare(0,'idx','6','eq','BBB')) );],
			[ "TRIAGE TRANSPORT CODE IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ q[$RULE = ($self->rule_compare(0,'idx','A','eq','AAA'));],
			[ "TRIAGE CODE 'AAA'" ],
			WARN,
		],
		[ q[$RULE = ( ($self->rule_compare(0,'idx','A','eq','AAA') || $self->rule_compare(0,'idx','A','eq','BBB')) );],
			[ "TRIAGE CODE IN ( 'AAA', 'BBB' )" ],
			WARN,
		],
		[ "CUSTOM CODE 'AAAA' does not exist",
			[ "CUSTOM CODE 'AAAA' 'BBBB'" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'idx','AD','eq','BBB'));],
			[ "CUSTOM CODE 'AAA' 'BBB'" ],
		],
		
		[ q[$RULE = ($self->rule_compare(0,'risk','0','rr'));],
			[ "RISK '0' IS RED" ],
		],
		[ q[$RULE = ($self->rule_compare(0,'risk','12',''));],
			[ "RISK '12' EXISTS" ],
		],
		
		[ q[$RULE = ($self->rule_compare(2,'risk','12','')); unless($self->{score} > 4){$RULE=0;}],
			[ "RISK '12' EXISTS {2} WITH A SCORE > 4" ],
		],
		
		[ q[$RULE = (($self->rule_compare(0,'age','>','4380')) && ($self->rule_compare(0,'los','>','30000')));],
			[ "(AGE > 12) AND (LOS > 500:00)" ],
		],
		
		[ q[$RULE = ($self->rule_compare(0,'age','>','4380') && ! $self->rule_compare(0,'los','>','30000'));],
			[ "AGE > 12 AND NOT LOS > 500:00" ],
		],
		[ q[$RULE = ((($self->rule_compare(0,'age','>','4380')) &&  ! ($self->rule_compare(0,'los','>','30000'))));],
			[ "((AGE > 12) AND NOT (LOS > 500:00))" ],
		],
		[ q[$RULE = (($self->rule_compare(0,'age','>','4380')) && ( ! ($self->rule_compare(0,'los','>','30000'))));],
			[ "(AGE > 12) AND (NOT (LOS > 500:00))" ],
		],

		[ q[$RULE = ( ! $self->rule_compare(0,'los','>','30000'));],
			[ "NOT LOS > 500:00" ],
		],
		[ q[$RULE = ( ! ($self->rule_compare(0,'los','>','30000')));],
			[ "NOT (LOS > 500:00)" ],
		],

		[ q[$RULE = ($self->sub_rule(0,'311a11234c62','A',$rule,'P'));],
			[ "RULE 'TEST RULE' IS ACTIVE" ],
		],
		[ q[$RULE = ($self->sub_rule(0,'311a11234c62','T',$rule,'P'));],
			[ "RULE 'TEST RULE' IS TRUE" ],
		],
		[ q[$RULE = ($self->sub_rule(0,'ed44971259a7','F',$rule,'P'));],
			[ "CONDITION 'TEST CONDITION' IS FALSE" ],
		],

		[ ' LerOS > 500:00',
			[ "AGE > 12 AND LerOS > 500:00" ],
		],
	],
);

my $link_root = "${ROOT}link\\RulesEngine";
my $base_root = "$link_root\\InsightED";

chdir "$base_root";

push @INC, "${ROOT}root", "$link_root", "${ROOT}link\\RulesEngine";

diag("link_root '$link_root'");
diag("base_root '$base_root'");

require "$link_root\\RULE\\RULE.pm";
require "$link_root\\RULE\\RULESET.pm";

require "$base_root\\dept_grammar.pm";
require "$base_root\\patients_grammar.pm";
require "$base_root\\utils.pm";

my $ruleset = RULE::RULESET->new( q[<!-- Last updated on Thu Jun 11 10:43:42 2009 -->
<ibex_rules version="1">
<risk_rule  name = "TEST RULE"  status = "A"  id = "311a11234c62" >
  <flags />
  <meta_data email="" dept_level="n" pulsemail_users="" chart_num="" negate="" email_subject="" track_brd_msg=""/>
  <long_description>Test rule</long_description>
  <short_description></short_description>
  <rule>RETURN TRUE</rule>
  <email_msg_hdr></email_msg_hdr>
  <change_info userid = "0" utime = "1244731411">Last updated on Thu Jun 11 10:43:31 2009</change_info>
  <create_info userid = "0" utime = "1240851880">Created on Mon Apr 27 13:04:40 2009</create_info>
</risk_rule>
<risk_rule  name = "TEST CONDITION"  status = "C"  id = "ed44971259a7" >
  <flags />
  <meta_data email="" dept_level="n" chart_num="" negate="" email_subject="" track_brd_msg=""/>
  <long_description>Test Condition</long_description>
  <short_description></short_description>
  <rule>RETURN TRUE</rule>
  <email_msg_hdr></email_msg_hdr>
  <change_info userid = "0" utime = "1244730022">Last updated on Thu Jun 11 10:20:22 2009 </change_info>
  <create_info userid = "0" utime = "1244645333">Created on Wed Jun 10 10:48:53 2009</create_info>
</risk_rule>
</ibex_rules>
]
);
 
foreach my $gra(keys %t) {
	open my $FP, "$base_root/${gra}.gra";
	my $grammar = join('', <$FP>); # the grammar instructions is handled as a single line of text.
	close $FP;
	ok($grammar, "'load' of $base_root/${gra}.gra");

	my $parser = new Parse::RecDescent($grammar);
	ok($parser, "'compile' of $gra");

	foreach my $sel(@{$t{$gra}}) {
		my %site_info = (
			'site' => $site,
			'urgcs_site' => $site
		);
		foreach my $rule (@{$sel->[RULE()]}) {
			# The Insight ED rules must be in a 'RULE' object
			my %tmp_rule = (
				'name' => 'tmprule'.rand(10000),
				'rule' => $rule,
				'type' => 'tmp_rule'
			);
			my $rule_object;
			eval { $rule_object = RULE::RULE->new(\%tmp_rule); };
			if(!($rule_object, "Create rule_object for '$rule'")) {
				diag($@);
			}

			# set up the 'local' data needed by the RecDescent parser
			$parser->{'local'}->{'mversion'} = $IBEX_mversion;
      $parser->{'local'}->{'admitcs'}  = $site;
      $parser->{'local'}->{'dtrancs'}  = $site;
      $parser->{'local'}->{'exitcs'}   = $site;
      $parser->{'local'}->{'svccs'}    = $site;
      $parser->{'local'}->{'ttrancs'}  = $site;
      $parser->{'local'}->{'urgcs'}    = $site;
      $parser->{'local'}->{'problemlistcs'} = $site;
			$parser->{'local'}->{'this_rule'} = $rule_object;
			$parser->{'local'}->{'nest_level'} = 0;
			$parser->{'local'}->{'has_link'} = 0;
			map { $parser->{'local'}->{$_} = $site_info{$_} } keys %site_info;
			$parser->{'local'}->{'fatal'} = '';
			$parser->{'local'}->{'warning'} = '';
			$parser->{'local'}->{'report_error'} = [];
			$parser->{'local'}->{'errors'} = [];
			$parser->{'local'}->{'this_rule'}->{'parent'} = $ruleset;
			
			$parser->{'errors'} = undef;
      
			my $code = $parser->ibex_rule($rule);
			
      if($parser->{'local'}->{'fatal'}) {
				is($parser->{'local'}->{'fatal'}, $sel->[RESP()], "'fatal' generation");
			} else {
				unless ( is($code, $sel->[RESP()], "'code' generation") ) {
				  diag ( "FOR: $rule" );
				}
			}
			if(exists $sel->[WARN()]) {
				ok($parser->{'local'}->{'warning'}, "'warning' generation");
			} else {
				is($parser->{'local'}->{'warning'}, '', "Unexpected 'warning' generation") if $parser->{'local'}->{'warning'};
			}
			unless($sel->[RESP()]) {
			  diag("'", @{$parser->{'local'}->{'report_error'}}[0], "'");
			}
		}
	}
}

sub cleanup {
  $db->execute('UPDATE org SET opts=? where site=?', $save_opts, $site);
  
  $db->execute('DELETE FROM dept WHERE site=?', $site);  
  $db->execute('DELETE FROM ward WHERE site=?', $site);
  $db->execute('DELETE FROM idx WHERE site=?', $site);
}

