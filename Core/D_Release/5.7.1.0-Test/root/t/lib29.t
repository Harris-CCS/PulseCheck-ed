use Test::More 'no_plan';
use Test::Deep;
require_ok('lib29.ibx');

ok(keys(%TAG_MAP), 'Got keys in %TAG_MAP'); 
ok(values(%TAG_MAP), 'Got values in %TAG_MAP');

$CHAR = 'TITLE';
TITLE_();
is($COMP_TITLE, $CHAR, 'TITLE_ set $CHAR correctly');

$CHAR = 'BILLING';
COMPBILLING_();
is($COMP_BILL, $CHAR, 'COMPBILLING_ set $CHAR correctly');

$CHAR = 'ID';
ID_();
is($COMP_ID, $CHAR, 'ID_ set $CHAR correctly');

$CHAR = 'QTY';
COMPQTY_();
is($COMP_QTY, $CHAR, 'COMPQTY_ set $CHAR correctly');

($cnt, $gencnt, $agecnt) = (1,1,1);
SCREEN(undef, undef, 'NAME', 'A', 'ORDER', 'B', 'PART', 'C');
is($COMP_SCREEN, 'A', 'SCREEN set $COMP_SCREEN correctly');
is($COMP_ORDER, 'B', 'SCREEN set $COMP_ORDER correctly');
is($COMP_PART, 'C', 'SCREEN set $COMP_PART correctly');
is($cnt, 0, 'SCREEN cleared $cnt');
is($gencnt, 0, 'SCREEN cleared $gencnt');
is($agecnt, 0, 'SCREEN cleared $agecnt');

$CONTROL_ID = 'CONTROL';
$CHAR = 'B';
LABEL_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'label'}, $CHAR, 'LABEL_ set controls label value correctly');

TYPE_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'type'}, $CHAR, 'LABEL_ set controls type value correctly');

C_ORDER_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'order'}, $CHAR, 'LABEL_ set controls order value correctly');

POS_VERB_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'posverb'}, $CHAR, 'POS_VERB_ set controls posverb value correctly');

NEG_VERB_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'negverb'}, $CHAR, 'NEG_VERB_ set controls negverb value correctly');

BILLING_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'billing'}, $CHAR, 'BILLING_ set controls billing value correctly');

QTY_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'quantity'}, $CHAR, 'QTY_ set controls quantity value correctly');

R_ID_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'rid'}, $CHAR, 'R_ID_ set controls rid value correctly');

M_ID_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'mid'}, $CHAR, 'M_ID_ set controls mid value correctly');

ABNORM_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'abnorm'}, $CHAR, 'ABNORM_ set controls abnorm value correctly');

LMRP_ID_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'lmrpid'}, $CHAR, 'LMRP_ID_ set controls lmrpid value correctly');

OPT_REV_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'optrev'}, $CHAR, 'OPT_REV_ set controls optrev value correctly');

DATA_REV_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'datarev'}, $CHAR, 'DATA_REV_ set controls datarev value correctly');

LRISK_();
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'lrisk'}, $CHAR, 'LRISK_ set controls lrisk value correctly');

my $A = 'A';
char(undef, $A);
is($CHAR, 'A', 'char set $CHAR correctly');

$A = 'A   ';
char(undef, $A);
is($CHAR, 'A', 'char set $CHAR correctly and stripped the trailing whitespace');

($CHAR, $DATA, $CONTROL_ID, $GROUP, $COMP_TITLE, $COMP_SCREEN, $COMP_ORDER, $COMP_PART) = (('A') x 8);
COMPLAINT(undef, undef, 'version', '3.0');
foreach(qw(CHAR DATA CONTROL_ID GROUP COMP_TITLE COMP_SCREEN COMP_ORDER COMP_PART)) {
	is(${$_}, '', 'COMPLAINT cleared $' . $_ . ' correctly');
}
is($COMP_VERSION, undef, 'COMPLAINT did not set $COMP_VERSION with incorrect version');
ok(!%controls, '%controls hash is empty');
ok(!%orders, '%orders hash is empty');
ok(!%parts, '%parts hash is empty');
ok(!@orders, '@orders list is empty');

($CHAR, $DATA, $CONTROL_ID, $GROUP, $COMP_TITLE, $COMP_SCREEN, $COMP_ORDER, $COMP_PART) = (('A') x 8);
COMPLAINT(undef, undef, 'version', '2.0');
foreach(qw(CHAR DATA CONTROL_ID GROUP COMP_TITLE COMP_SCREEN COMP_ORDER COMP_PART)) {
	is(${$_}, '', 'COMPLAINT cleared $' . $_ . ' correctly');
}
is($COMP_VERSION, '2.0', 'COMPLAINT set $COMP_VERSION with correct version');
ok(!%controls, '%controls hash is empty');
ok(!%orders, '%orders hash is empty');
ok(!%parts, '%parts hash is empty');
ok(!@orders, '@orders list is empty');

$COMP_SCREEN = 'SCREEN';
$CONTROL_ID = 'ID';
$gencnt = 0;
my $count = 0;
foreach $GENDER (qw(M F U O)) {
	$CHAR = undef;
	GENDER_();
	
	$CHAR = $LAST_GENDER;
	GENDER_();
	$count++ if ($GENDER =~ /^[MF]$/ && $CHAR && $GENDER ne uc($CHAR));
	is($controls{$COMP_SCREEN}{$CONTROL_ID}{'gender'}, $CHAR, 'GENDER_ set $CHAR correctly');
	is($gencnt, $count, 'GENDER_ incremented $gencnt properly');	
	$LAST_GENDER = $GENDER;
}

$CHAR = 'M';
$GENDER = 'M';
GENDER_();
$count++ if ($GENDER =~ /^[MF]$/ && $CHAR && $GENDER ne uc($CHAR));
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'gender'}, $CHAR, 'GENDER_ set $CHAR correctly');
is($gencnt, $count, 'GENDER_ incremented $gencnt properly');	

$COMP_SCREEN = 'SCREEN';
$CONTROL_ID = undef;
$cnt = 0;
CONTROL(undef, undef, 'ID', 'A', 'GROUP', 'group');
is($CONTROL_ID, 'A', 'CONTROL set $CONTROL_ID correctly');
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'group'}, 'group', 'CONTROL set controls group value correctly');
is($cnt, 1, 'CONTROL incremented $cnt correctly');
CONTROL();
is($cnt, 2, 'CONTROL incremented $cnt correctly');

$cnt = 1;
$gencnt = 1;
$agecnt = 0;
$controls{$COMP_SCREEN} = 'A';
SCREEN_();
is($controls{$COMP_SCREEN}, undef, 'SCREEN_ deleted $controls{$COMP_SCREEN} correctly');

$agecnt = 1;
$controls{$COMP_SCREEN} = 'A';
SCREEN_();
is($controls{$COMP_SCREEN}, undef, 'SCREEN_ deleted $controls{$COMP_SCREEN} correctly');

$gencnt = 0;
$controls{$COMP_SCREEN} = 'A';
SCREEN_();
is($controls{$COMP_SCREEN}, undef, 'SCREEN_ deleted $controls{$COMP_SCREEN} correctly');

foreach(qw(CHAR DATA CONTROL_ID GROUP)) {
	is(${$_}, '', 'SCREEN_ cleared $' . $_ . ' correctly');
}

$cnt = 2;
$COMP_ORDER = 10;
$COMP_PART = 'A';
SCREEN_();
is($lib29_orders{$COMP_SCREEN}, 10, 'SCREEN_ set $lib29_orders{$COMP_SCREEN} correctly');
is($parts{$COMP_SCREEN}, $COMP_PART, 'SCREEN_ set $parts{$COMP_SCREEN} correctly');

foreach(qw(CHAR DATA CONTROL_ID GROUP)) {
	is(${$_}, '', 'SCREEN_ cleared $' . $_ . ' correctly');
}

%orders = ();
$COMP_SCREEN = 'C';
$COMP_ORDER = 'B';
%lib29_orders = ('A' => 1, 'B' => 2);
COMPLAINT_();
is($orders{$COMP_SCREEN}, $COMP_ORDER, 'COMPLAINT_ set $orders{$COMP_SCREEN} correctly');
my @expected = sort { $lib29_orders{ $a } <=> $lib29_orders{ $b } } keys %lib29_orders;
cmp_deeply(\@orders, \@expected, 'Built @orders list correctly');
my $cnt = 1;
foreach(@expected) {
	is($lib29_orders{$_}, $cnt, '$lib29_orders value set correctly');
	$cnt++;
}

$agecnt = 0;
$PATAGE = 0;
$COMP_SCREEN = 'C';
$CHAR = undef;
AGE_();
is($agecnt, 0, '$agecnt was not incremented');
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'age'}, $CHAR, 'AGE_ set controls age value correctly');

$CHAR = 'B';
AGE_();
is($agecnt, 0, '$agecnt still was not incremented');
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'age'}, $CHAR, 'AGE_ set controls age value correctly');

$PATAGE = 10;
AGE_();
is($agecnt, 0, '$agecnt was not incremented');
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'age'}, $CHAR, 'AGE_ set controls age value correctly');

$PATAGE = 10;
$CHAR = undef;
AGE_();
is($agecnt, 0, '$agecnt was not incremented');
is($controls{$COMP_SCREEN}{$CONTROL_ID}{'age'}, $CHAR, 'AGE_ set controls age value correctly');

my $cnt = 0;
foreach $CHAR (qw(P A T)) {
	$PATNT{'ageunits'} = 'A';
	$SITEORG{'pedage'} = 2;
	AGE_();
	
	$SITEORG{'pedage'} = 10;
	AGE_();
	
	$PATNT{'ageunits'} = 'Y';
	$SITEORG{'pedage'} = 2;
	AGE_();
	$cnt++ if ($CHAR eq 'P');
	is($agecnt, $cnt, '$agecnt incremented correctly');
		
	$SITEORG{'pedage'} = 10;
	AGE_();
	
	$PATNT{'ageunits'} = 'M';
	$SITEORG{'pedage'} = 2;
	AGE_();
	
	$SITEORG{'pedage'} = 10;
	AGE_();	
	$cnt++ if ($CHAR eq 'A');		
	is($agecnt, $cnt, '$agecnt incremented correctly');		
	
	$PATNT{'ageunits'} = 'D';
	$SITEORG{'pedage'} = 2;
	AGE_();
	
	$SITEORG{'pedage'} = 10;
	AGE_();		
	$cnt++ if ($CHAR eq 'A');		
	is($agecnt, $cnt, '$agecnt incremented correctly');		
}