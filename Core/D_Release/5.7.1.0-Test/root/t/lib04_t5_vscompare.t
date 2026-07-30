# test of lib04.ibx 'sub vscompare'

use strict;
use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::MasterPage');
use_ok('TestMethods');
require_ok('lib04.ibx');

# These tests primarily handle the age/ageunits and the range responses and results for the operations
# the responses are verified to the extent that we know that the parameters are passed to the _vscheck() subroutine
# The specific checking of all the range cutoffs are teted in lib04__vscheck.t and need not be fully tested here.

my @baseline = (
  "# This is just a comment",
  "# This is just a comment",
  "30|30|55|65|75|85|30|40|50|60|80|100|150|180|20|30|50|60|97|98|102|104|0|0|4|6|90|93|0|0",
  "365|365|60|70|80|90|35|45|55|65|80|100|150|180|20|30|50|60|97|98|102|104|0|0|4|6|90|93|0|0",
  "730|730|65|75|85|95|40|50|60|70|80|100|120|140|20|30|40|50|97|98|102|104|0|0|4|6|90|93|0|0",
  "1460|1460|70|70|80|90|40|50|60|70|80|100|120|140|16|24|40|50|97|98|103|105|0|0|7|9|90|93|0|0",
  "2920|2920|75|90|100|120|40|50|70|80|70|90|110|150|10|16|30|45|97|98|103|105|0|0|6.5|9|90|93|0|0",
  "4380|4380|80|90|100|140|50|60|90|100|50|60|100|130|8|12|30|45|97|98|103|105|0|0|7|9|90|93|0|0",
  "7665|7665|80|90|150|170|50|60|90|100|40|50|100|120|4|8|30|45|96|98|103|105|0|0|7|9|90|93|0|0",
  "14600|14600|80|90|150|170|50|60|90|100|40|50|100|120|4|8|24|30|94|96|103|105|0|0|7|9|90|93|0|0",
  "18250|18250|85|95|160|180|50|65|95|100|40|50|100|120|8|10|24|30|94|96|102|104|0|0|7|9|90|93|0|0",
  "21900|21900|85|95|160|180|50|65|95|100|40|50|100|120|8|10|24|30|94|96|102|104|0|0|7|9|90|93|0|0",
  "25550|25550|85|95|160|180|50|65|95|100|40|50|100|120|8|10|24|30|94|96|102|104|0|0|7|9|90|93|0|0",
  "29200|29200|85|95|160|180|50|65|95|100|40|50|100|120|8|10|24|30|94|96|102|104|0|0|7|9|90|93|0|0",
  "364635|364635|85|95|160|180|50|65|95|100|40|50|100|120|8|10|24|30|94|96|102|104|0|0|7|9|90|93|0|0"
);

# get the 'ROOT' information from the database
our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

# Create output for the Data section
#
# To create new test steps, add new __DATA__ lines with the age, ageunits and input values
# By modifying the age, ageunits and input values in the__DATA__ section of this code you change the results
# the output using the make opion can be used to replace the current __DATA__ section
#
if ( $ARGV[0] eq 'make' ) {
  our $VSCS = 255;
  # create the file of Vital Sign limits to use for testing
  open TF, '>'.$ROOT.'inc'.$IBEX::DIR .'255'.$IBEX::DIR.'vs.txt';
  for ( @baseline ) { print TF "$_\n"; }
  close TF;

  print "__DATA__\n";
  while ( <DATA> ) {
    chomp;
    if ( ! $_ =~ /\S/ || substr($_,0,1) eq '#' ) { print $_, "\n"; next; }
    my ( $age, $ageunits, $rcvsinfo, $rvs, $rrange, $rsp ) = split / : /;
    my %rcvs = ();
    for ( split /\|/, $rcvsinfo ) { my ( $id, $val ) = split /=/, $_; $rcvs{$id} = $val; }
    my ( %rvs, %rrange );
    my %rsp = IBEX::VITALS::vscompare ( $age, $ageunits, \%rvs, \%rcvs, \%rrange );
    print "$age : $ageunits : $rcvsinfo : ", join_vals ( \%rvs ), ' : ',  join_vals ( \%rrange ), ' : ',  join_vals ( \%rsp ), "\n";
  }
  exit;
}


# Make sure that the code performs proper error exits when the Vital Sign file does not exist
unlink $ROOT.'inc'.$IBEX::DIR .'255'.$IBEX::DIR.'vs.txt';

my %rvs = ();
my %rcvs = ();
my %rrange = ();
our %SITEORG = ();

# make sure that the environment value is empty for the following tests to capture the 'die' output
my $tmpenv = $ENV{'REQUEST_METHOD'};

my %rslts = ();

$IBEX::AUTH::MasterPage->user(1);
$IBEX::AUTH::MasterPage->site(1);
my $out = redirect_stdout();
eval { %rslts = IBEX::VITALS::vscompare ( 1, 'D', \%rvs, \%rcvs, \%rrange ); };

# create the file of Vital Sign limits to use for testing
open TF, '>'.$ROOT.'inc'.$IBEX::DIR.'255'.$IBEX::DIR.'vs.txt';
for ( @baseline ) { print TF "$_\n"; }
close TF;

$ROOT = undef;
eval { %rslts = IBEX::VITALS::vscompare ( 365000, 'D', \%rvs, \%rcvs, \%rrange ); };
{
  local *IBEX::HEADER::editcheck = sub { return 1; };
  eval { %rslts = IBEX::VITALS::vscompare ( 365000, 'D', \%rvs, \%rcvs, \%rrange, 'A:\\'); };
}

$ROOT = get_root();
eval { %rslts = IBEX::VITALS::vscompare ( 365000, 'D', \%rvs, \%rcvs, \%rrange ); };
eval { %rslts = IBEX::VITALS::vscompare ( 7449, 'W', \%rvs, \%rcvs, \%rrange ); };
eval { %rslts = IBEX::VITALS::vscompare ( 395, 'M', \%rvs, \%rcvs, \%rrange); };
eval { %rslts = IBEX::VITALS::vscompare ( int(1095/365), 'Y', \%rvs, \%rcvs, \%rrange ); };

select(STDERR);

my $failed;
$failed++ unless ok(${$out} =~ /365000 days/, "Check for age out of range - by day");
$failed++ unless ok(${$out} =~ /52143 days/,  "Check for age out of range - by week");
$failed++ unless ok(${$out} =~ /12014 days/,  "Check for age out of range - by month");
$failed++ unless ok(${$out} =~ /1095 days/,   "Check for age out of range - by year");

unless (ok(!$failed, "Did not fail any tests")) {
  diag ( " Error Responses = '${$out}'" );
}

# test to assure that the error conditions are caught
$SITEORG{'vscs'} = 255;
eval { %rslts = IBEX::VITALS::vscompare ( 1, 'D', \%rvs, \%rcvs, \%rrange ); };
ok ( ! $@ =~ /\S/, "Check for existing Vital Sign file using \$SITEORG{'vscs'}" );
delete $SITEORG{'vscs'};

our $VSCS = 255;
eval { %rslts = IBEX::VITALS::vscompare ( 1, 'D', \%rvs, \%rcvs, \%rrange ); };
ok ( ! $@ =~ /\S/, "Check for existing Vital Sign file using \$VSCS" );
$VSCS = '';

eval { %rslts = IBEX::VITALS::vscompare ( 1, 'D', \%rvs, \%rcvs, \%rrange, $ROOT, 255 ); };
ok ( ! $@ =~ /\S/, "Check for existing Vital Sign file using passed parms" );

$ENV{'REQUEST_METHOD'} = $tmpenv;

# test normal responses
$VSCS = 255;

eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%rvs, undef, \%rrange); };
my @zero_vals = (grep { $_ == 0 } values %rslts);
is(@zero_vals, keys %rslts, "All entries in return are 0");

my %new_vs = %rslts;
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%rvs, \%new_vs, \%rrange); };
foreach my $vs (keys %rvs) {
  my $val = $rvs{$vs};
  like($val, qr/^\-(?:0|0\/0)\-$/, "Value for $vs zeroed out");
}
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%new_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_BP()}, '0/0', 'BP converted to "systolic/diastolic" format');

my %cur_vs = %new_vs;
my $vs_O21 = delete $cur_vs{IBEX::VITALS::VS_O21()};
%new_vs = (
  IBEX::VITALS::VS_O22() => ' on: room air',
);
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%cur_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_O22()}, 'room air', 'VSO22 format converted properly');
is($new_vs{IBEX::VITALS::VS_O2()}, 'on room air', 'VSO2 format converted properly');

$new_vs{IBEX::VITALS::VS_O21()} = '- -';
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%cur_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_O2()}, '-on room air-', 'VSO2 marked as an old entry');

delete $new_vs{IBEX::VITALS::VS_O21()};
$new_vs{IBEX::VITALS::VS_O22()} = '-on tank';
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%cur_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_O22()}, '-on tank', 'Provided VSO22 value kept');
is($new_vs{IBEX::VITALS::VS_O2()}, '-on tank', 'Expected VSO2 value set');

my $vs_dia = delete $new_vs{IBEX::VITALS::VS_DIA()};
delete $cur_vs{IBEX::VITALS::VS_DIA()};
$new_vs{IBEX::VITALS::VS_SYS()} = 95;
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%cur_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_BP()}, '-0/0-', 'BP value unchanged when given systolic but not diastolic');

$new_vs{IBEX::VITALS::VS_O21()} = '10-';
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%cur_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_O2()}, '10 on tank', 'Expected VSO2 value set');

$new_vs{IBEX::VITALS::VS_O21()} = $cur_vs{IBEX::VITALS::VS_O21()} = '10';
eval { %rslts = IBEX::VITALS::vscompare(1, 'D', \%new_vs, \%cur_vs, \%rrange); };
is($new_vs{IBEX::VITALS::VS_O2()}, '10 on -on tank', 'Expected VSO2 value set');

while ( <DATA> ) {
  chomp;
  if ( ! $_ =~ /\S/ ) { next; }
  if ( substr($_,0,1) eq '#' ) { next; }
  my ( $age, $ageunits, $rcvsinfo, $exp_rvs, $exp_rrange, $exp_rsp ) = split / : /;
  my %rcvs = ();
  for ( split /\|/, $rcvsinfo ) { my ( $id, $val ) = split /=/, $_; $rcvs{$id} = $val; }

  my %rrange = ();
  my %rvs = ();
  my %rsp = IBEX::VITALS::vscompare ( $age, $ageunits, \%rvs, \%rcvs, \%rrange );

  my $act_rvs = join_vals ( \%rvs );
  if ( ! ok ( $exp_rvs eq $act_rvs, "rvs - match" ) ) {
    diag ( "Test: age=$age|$ageunits, vs=$rcvsinfo" );
    diag ( "Expected: $exp_rvs" );
    diag ( "Response: $act_rvs" );
  }

  my $act_rrange = join_vals ( \%rrange );
  if ( ! ok ( $exp_rrange eq $act_rrange, "rrange - range match" ) ) {
    diag ( "Test: age=$age|$ageunits, vs=$rcvsinfo" );
    diag ( "Expected: $exp_rrange" );
    diag ( "Response: $act_rrange" );
  }

  my $act_rsp = join_vals ( \%rsp );
  if ( ! ok ( $exp_rsp eq $act_rsp, "response value" ) ) {
    diag ( "Test: age=$age|$ageunits, vs=$rcvsinfo" );
    diag ( "Expected: $exp_rsp" );
    diag ( "Response: $act_rsp" );
  }
}

sub join_vals {
  my ( $input ) = @_;
  my @tmp;
  foreach ( sort keys %$input ) { push @tmp, "$_=$input->{$_}"; }
  return ( join '|', @tmp )
}

# Data foramt:
# age : ageunits : rcvsinfo : rvsinfo : rnginfo : rspinfo

__DATA__


0 : D : vsdia=45|vso21=85|vspain=2|vspulse=110|vsresp=40|vssys=70|vstemp=99 : vsO2=-85-|vsbp=-70/45-|vsdia=-45-|vso21=-85-|vspain=-2-|vspulse=-110-|vsresp=-40-|vssys=-70-|vstemp=-99- : vsdia=-|vsendtidal=-|vsmap=-|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsO2=0|vsbp=0|vsdia=0|vsendtidal=0|vsmap=0|vso21=0|vspain=0|vspulse=0|vsresp=0|vssys=0|vstemp=0
1 : D : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
1 : D :  :  : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : 

# The following DATA elements can be replaced by the output of the 'make' when the results are known to be good

0 : D : vsdia=45|vso21=85|vspain=2|vspulse=110|vsresp=40|vssys=70|vstemp=99 : vsO2=-85-|vsbp=-70/45-|vsdia=-45-|vso21=-85-|vspain=-2-|vspulse=-110-|vsresp=-40-|vssys=-70-|vstemp=-99- : vsdia=-|vsendtidal=-|vsmap=-|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsO2=0|vsbp=0|vsdia=0|vsendtidal=0|vsmap=0|vso21=0|vspain=0|vspulse=0|vsresp=0|vssys=0|vstemp=0

1 : D : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
29 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=110.0-177.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
30 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=111.0-177.0|vsresp=23.0-60.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
364 : D : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=98.0-159.0|vsresp=20.0-52.0|vssys=100.0-140.0|vstemp=95.0-102.0 : vsbp=6|vsdia=2|vssys=2
365 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-5.0|vspulse=95.0-155.0|vsresp=20.0-49.0|vssys=100.0-140.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
729 : D : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=86.0-145.0|vsresp=18.0-40.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
730 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=82.0-141.0|vsresp=18.0-36.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
1459 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=69.0-127.0|vsresp=15.0-27.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
1460 : D : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=69.0-127.0|vsresp=15.0-27.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
2919 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
2920 : D : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=0|vsdia=0|vssys=0
4379 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=51.0-106.0|vsresp=11.0-23.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
4380 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=51.0-106.0|vsresp=11.0-23.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
7664 : D : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
7665 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
14599 : D : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
14600 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
18249 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
18250 : D : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
21899 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
21900 : D : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
25549 : D : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
25550 : D : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
29199 : D : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
29200 : D : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
364364 : D : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=-|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsbp=6|vsdia=4|vssys=4
364365 : D : vsdia=70|vssys=115 : vsbp=-115/70-|vsdia=-70-|vssys=-115- : vsdia=-|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsbp=6|vsdia=4|vssys=4

1 : D : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
4 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=110.0-177.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
5 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=111.0-177.0|vsresp=23.0-60.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
52 : W : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=98.0-159.0|vsresp=20.0-52.0|vssys=100.0-140.0|vstemp=95.0-102.0 : vsbp=6|vsdia=2|vssys=2
53 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-5.0|vspulse=95.0-155.0|vsresp=20.0-49.0|vssys=100.0-140.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
104 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=86.0-145.0|vsresp=18.0-40.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
105 : W : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=82.0-141.0|vsresp=18.0-36.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
209 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=69.0-127.0|vsresp=15.0-27.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
210 : W : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=69.0-127.0|vsresp=15.0-27.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=0|vsdia=0|vssys=0
417 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
418 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
625 : W : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=51.0-106.0|vsresp=11.0-23.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
626 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=51.0-106.0|vsresp=11.0-23.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
2085 : W : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
2086 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
2607 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
2608 : W : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
3126 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
3127 : W : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
3649 : W : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
3650 : W : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
4171 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
4172 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
52050 : W : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=-|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsbp=6|vsdia=4|vssys=4

1 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=111.0-177.0|vsresp=23.0-60.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vssys=2
11 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=63.0-77.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=98.0-159.0|vsresp=20.0-52.0|vssys=100.0-140.0|vstemp=95.0-102.0 : vsbp=6|vsdia=2|vssys=2
12 : M : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-5.0|vspulse=95.0-155.0|vsresp=20.0-49.0|vssys=100.0-140.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
23 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=86.0-145.0|vsresp=18.0-40.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
24 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=82.0-141.0|vsresp=18.0-36.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
47 : M : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=75.0-133.0|vsresp=17.0-29.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
48 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=69.0-127.0|vsresp=15.0-27.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
95 : M : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=0|vsdia=0|vssys=0
96 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
142 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=54.0-109.0|vsresp=12.0-24.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
143 : M : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=51.0-106.0|vsresp=11.0-23.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
251 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
252 : M : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
469 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
470 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
599 : M : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
600 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
839 : M : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
840 : M : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
959 : M : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
960 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
1200 : M : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2

1 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-5.0|vspulse=95.0-155.0|vsresp=20.0-49.0|vssys=100.0-140.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
2 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=67.0-82.0|vso21=93.0-.0|vspain=.0-6.0|vspulse=82.0-141.0|vsresp=18.0-36.0|vssys=100.0-140.0|vstemp=95.0-100.0 : vsbp=6|vsdia=2|vssys=2
3 : Y : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=75.0-133.0|vsresp=17.0-29.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
4 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=72.0-87.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=69.0-127.0|vsresp=15.0-27.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
7 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=63.0-120.0|vsresp=14.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
8 : Y : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=58.0-114.0|vsresp=13.0-25.0|vssys=100.0-180.0|vstemp=96.1-100.4 : vsbp=6|vsdia=2|vssys=2
11 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=73.0-90.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=54.0-109.0|vsresp=12.0-24.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=6|vsdia=2|vssys=2
12 : Y : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=51.0-106.0|vsresp=11.0-23.0|vssys=100.0-180.0|vstemp=95.0-100.9 : vsbp=0|vsdia=0|vssys=0
20 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
21 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
39 : Y : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
40 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
49 : Y : vsdia=35|vssys=65 : vsbp=-65/35-|vsdia=-35-|vssys=-65- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
50 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
59 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
60 : Y : vsdia=29|vssys=75 : vsbp=-75/29-|vsdia=-29-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
69 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=6|vsdia=2|vssys=2
70 : Y : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
79 : Y : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
80 : Y : vsdia=70|vssys=110 : vsbp=-110/70-|vsdia=-70-|vssys=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=93.0-.0|vspain=.0-7.0|vspulse=50.0-100.0|vsresp=10.0-22.0|vssys=100.0-180.0|vstemp=96.1-102.0 : vsbp=0|vsdia=0|vssys=0
998 : Y : vsdia=45|vssys=75 : vsbp=-75/45-|vsdia=-45-|vssys=-75- : vsdia=-|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsbp=6|vsdia=4|vssys=4

1 : D : vsopain=1 : vsopain=-1- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : 
1 : D : vspulse=110 : vspulse=-110- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vspulse=0
1 : D : vsresp=40 : vsresp=-40- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsresp=0
1 : D : vstemp=98 : vstemp=-98- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vstemp=0
1 : D : vso21=70 : vsO2=-70-|vso21=-70- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vso21=2
1 : D : vso21=60|vso22=44 : vsO2=-60 on 44-|vso21=-60-|vso22=-44- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vso21=2

1 : D : vsdia=45|vso21=70|vspain=1|vspulse=130|vsresp=40|vssys=70|vstemp=100 : vsO2=-70-|vsbp=-70/45-|vsdia=-45-|vso21=-70-|vspain=-1-|vspulse=-130-|vsresp=-40-|vssys=-70-|vstemp=-100- : vsdia=70.0-110.0|vsendtidal=34.0-46.0|vsmap=52.0-65.0|vso21=93.0-.0|vspain=.0-4.0|vspulse=94.0-160.0|vsresp=25.0-62.0|vssys=100.0-140.0|vstemp=95.0-100.2 : vsbp=6|vsdia=2|vso21=2|vspain=0|vspulse=0|vsresp=0|vssys=2|vstemp=0

364365 : D : vsdia=80|vso21=70|vspain=0|vspulse=70|vsresp=20|vssys=130|vstemp=100 : vsO2=-70-|vsbp=-130/80-|vsdia=-80-|vso21=-70-|vspain=-0-|vspulse=-70-|vsresp=-20-|vssys=-130-|vstemp=-100- : vsdia=-|vsendtidal=34.0-46.0|vsmap=77.0-105.0|vso21=-|vspain=-|vspulse=-|vsresp=-|vssys=-|vstemp=- : vsbp=6|vsdia=4|vso21=0|vspain=0|vspulse=4|vsresp=4|vssys=4|vstemp=4
