#!/usr/bin/perl

use strict;
use warnings;

use IBEX::DB;
use TestMethods;
use Test::More qw/no_plan/;
use Test::Trap;

my $idxroot = IBEX::DB->create()->select_row('select idxroot from org where site = 1')->{'idxroot'};
$idxroot =~ tr/\\/\//;
$idxroot = '/' . $idxroot if $idxroot =~ /^\/[^\/]/;
require_ok("${idxroot}libtextindex.ibx");

my $disconnect   = 0;
ok( my ( $root, $idxrt, $dbh ) = get_roots($disconnect), 'can call get_roots()' );
my %res = ();
my $site = 255;
my $year = 2012;
my $month = '04';
my %argv  = ( 'pattern'   => 'triage',
              'site'      => $site,
              'type'      => TYPES(),
              'daterange' => '2012010100000020121231235959',
              'idxroot'   => $idxroot,
              'root'      => $root,
              'start'     => '20120101000000',
              'end'       => '20121231235959',
              'years'     => [ $year ],
              'res'       => \%res );

my $idx_dir = $idxroot . $site . '\\' . $year . '\\';

unlink $idx_dir . HEADER_FILENAME() if -e $idx_dir . HEADER_FILENAME();
unlink $idx_dir . FILELIST_DB_FILENAME() if -e $idx_dir . FILELIST_DB_FILENAME();
foreach my $type ( @{TYPES()} ) {
  opendir my $dir, $idx_dir . $type;
  my @temp = grep { !-d $idx_dir . $type . '\\' . $_ && /${\DB_EXT()}$/} readdir $dir;
  closedir $dir;
  foreach my $f ( @temp ) {
    my $file = $idx_dir . $type . '\\' . $f; 
    unlink $file or warn "Could not unlink $file: $!";
  }
}

my $db_data = 1;
my ($ibex, $CHART);
my $chart_dir = $root . 'inc\\' . $site . '\\nct\\' . $year . '\\' . $month . '\\';
mkdir $chart_dir unless -d $chart_dir;
while (<DATA>) {
  if ( substr($_, 0, 1) eq '!' ) {
    $db_data = 0;
    close $CHART if ( $CHART );
    next;
  } elsif ( $_ =~ /^\d{${\IBEX_STRING_LEN()}}\s+/ ) {
    chomp $_;
    open $CHART, '>', $chart_dir . $_ . TXT_EXT();
    next;
  } elsif ( $db_data ) {
    $_ =~ /^(\w)\s(\w+)\s(\w)\s(\d{14})\s(\d+)$/;
    my $file = $idx_dir . $3 . '\\' . $1 . DB_EXT();
    my $dbh;
    unless ( -e $file ) {
      $dbh = connect_db($file, {'PrintError' => 0, 'AutoCommit' => 1, 'sqlite_see_if_its_a_number' => 1});
      create_db('data',$dbh,1,1);
    } else {
      $dbh = connect_db($file, {'PrintError' => 0, 'AutoCommit' => 1, 'sqlite_see_if_its_a_number' => 1});
    }
    chmod(0666, $file) or warn "File $file permissions not changed";
    my $sql = "INSERT INTO data (word, ibex, count) VALUES ('$2', '$4', $5)";
    my $sth = $dbh->do( $sql )
                      or die "Cannot insert: $DBI::errstr, $!\n";
    $dbh->disconnect();
  } else {
    print $CHART $_;
  }
}

my %patterns = (
  'triage'                      => ['20120422121735','20120422121736'],
  'superb'                      => [],
  'cheek'                       => ['20120422121736'],
  'antidisestablishmentaireism' => [],
  "'overdose'"                  => ['20120422121735'],
  "'ez pz'"                     => [],
  "testing 123"                 => -1,
  "'gas pain'"                  => ['20120422121735'],
  'unknown pain'                => ['20120422121735'],
  'triage -admin'               => ['20120422121735','20120422121736'],
  'admin +triage'               => [],
  'triage |admin'               => ['20120422121735','20120422121736'],
  'admin NOT triage'            => [],
  'admin NOT tr'                => [],
  'triage OR admin'             => ['20120422121735','20120422121736'],
  'admin AND triage'            => [],
  'triage NOT "stomach pain"'   => ['20120422121735'],
  'triage NOT "stomach pai"'    => ['20120422121735','20120422121736'],
);

foreach my $pattern ( keys %patterns ) {
  $argv{'pattern'} = $pattern;
  my $res = prc(%argv);
  if ( ref $patterns{$pattern} eq ref [] ) {
    is($res, scalar @{$patterns{$pattern}}, "Proper match count found using $pattern");
  } else {
    is($res, $patterns{$pattern}, "Proper match count found using $pattern");
    next;
  }
  foreach my $ibex_val ( @{$patterns{$pattern}} ) {
    ok($argv{'res'}->{$ibex_val}, "Search ibex matches expected ibex $ibex_val");
  }
  $argv{'res'} = {};
}

# run test w/o idxroot to make it manually retrieve it
$argv{'idxroot'} = '';
$argv{'pattern'} = 'tacos';
my $res = prc(%argv);
ok($res == 0, "Could not find tacos");
$argv{'res'} = {};
$argv{'idxroot'} = $idxroot;

my @data = ({'octopus'  => [{'word' => 'octopus'}]},
            {'1234'     => []},
            {'AND 1234' => []},
            {'NOT 1234' => []},);
foreach my $d ( @data ) {
  my @phrase = (keys %{$d});
  my $results = parse_query($phrase[0]);
  unless ( @{$results} ) {
    ok( !@{$results}, "parse_query() found no results");
    next;
  }
  my $cnt = 0;

  foreach my $item ( @{$results} ) {
    foreach my $key ( %{$item} ) {
      is($d->{$phrase[0]}->[$cnt]->{$key}, $results->[$cnt]->{$key}, "parse_query() found matching results");
    }
    $cnt++;
  }
}

## test failue cases
# bad filename won't make connect fail but bad params will
my @r = trap { my $db_h = connect_db('xyz', []) };
is( substr($trap->die,0 ,23), "Not a HASH reference at", 'Expecting connect_db() to die');
@r = trap { read_filelist('xyz', '') };
is( substr($trap->die,0 ,16), "Can't use string", 'Expecting read_filelist() to die');

our %CONFIG = ( 'idxroot' => $idxroot );
my %filelist;
is( read_filelist( $idx_dir, \%filelist ), undef, 'can call read_filelist()' );
$filelist{'20120422121735'} = {'ibex' => '20120422121735', 'size' => 999,
                               'total_words' => 13, 'normal_words' => 10,
                               'abnormal_words' => 3};
$filelist{'20120422121736'} = {'ibex' => '20120422121736', 'size' => 1001,
                               'total_words' => 9, 'normal_words' => 8,
                               'abnormal_words' => 1};
$filelist{COUNT()} = 2;

my $sql = 'INSERT INTO filelist (ibex,size,total_words,normal_words,abnormal_words) VALUES (';
foreach my $ibex_val ( '20120422121735', '20120422121736' ) {
   my $sql2 = $sql . "'" . $ibex_val . "'," . $filelist{$ibex_val}->{'size'} . ',' . $filelist{$ibex_val}->{'total_words'} . ',' . $filelist{$ibex_val}->{'normal_words'} . ',' . $filelist{$ibex_val}->{'abnormal_words'} . ')';
   $filelist{ DB_HANDLE() }->do( $sql2 )
              or die "Cannot execute insert: $DBI::errstr, $!\n";
}
is( write_filelist_header( $site, $year, \%filelist ), undef,
    'can call write_filelist()' );
%filelist = ();

is( read_filelist( $idx_dir, \%filelist ), undef, 'can call read_filelist()' );
is($filelist{'20120422121735'}->{'total_words'}, 13, "read/write of total words success");
is($filelist{'20120422121736'}->{'size'}, 1001, "read/write of size success");
is($filelist{'header'}->{'total_files'}, 2, "read/write of total files success");
$filelist{DB_HANDLE()}->disconnect;

END {
  if ( $idx_dir ) {
    foreach my $type ( @{TYPES()} ) {
      opendir my $dir, $idx_dir . $type;
      my @temp = grep { !-d $idx_dir . $type . '\\' . $_ && /${\DB_EXT()}$/} readdir $dir;
      closedir $dir;
      foreach my $f ( @temp ) {
        my $file = $idx_dir . $type . '\\' . $f; 
        unlink $file or warn "Could not unlink $file: $!";
      }
    }
    unlink $idx_dir . HEADER_FILENAME();
    unlink $idx_dir . FILELIST_DB_FILENAME();
  }
  if ( $chart_dir ) {
    foreach my $ibex ('20120422121735', '20120422121736') {
      unlink $chart_dir . $ibex . TXT_EXT();
    }
  }
}

__DATA__
t triage n 20120422121735 6
o overdose n 20120422121735 1
g gas u 20120422121735 1
p pain u 20120422121735 1
u unknown n 20120422121735 1
c chicken n 20120422121735 1
t tear n 20120422121735 1
s stomach u 20120422121735 1
c cheek n 20120422121736 1
t triage n 20120422121736 6
p pain u 20120422121736 1
f fracture n 20120422121736 1
k known n 20120422121736 1
s stomach u 20120422121736 1
!
20120422121735
20120422121735:3393:|1|TRIAGE|COMPLAINT|^s^TRIAGEHEADER0=Chicken overdose
20120422121735:3393:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=2 Emergent&^sADMISSION SOURCE:^TRIAGEHEADER4=Nursing Home&^sTRANSPORT:^TRIAGEHEADER5=Walked&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20120422121735:3393:|1|TRIAGE|PATIENT|^sNAME:=Sanders, Colonel David&^sAGE:^TRIAGEHEADER1=121&^sGENDER:^TRIAGEHEADER2=male&^sDOB:=September 09, 1890&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sRACE:=Caucasian / White
20120422121735:3393:|1|TRIAGE|DOMESTIC VIOLENCE|^S=No domestic violence
20120422121735:3393:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20120422121735
20120422121735:3393|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20120423114034:3393|238|EVENTS|TRANSFER|^c=Triage to Emergency Waiting
20120423114358:3393:::::::::::|237|PROBLEM LIST AUDIT|Stomach tear|^s=Added<LF>Confirmed<LF>Date Diagnosed: April 23, 2012<LF>Entered By: Jim Hoos<LF>Status: Active
20120423114358:3393|18|DIAGNOSIS|FINAL|^SPRIMARY:=Gas Pain^^U
20120423114357:3393|16|DISPOSITION|PATIENT|^s=Disposition Transport: Unknown&^s=Condition: Improved&^s=Patient left the department
20120423114403:3393|238|EVENTS|TRANSFER|^c=Removed from Emergency Waiting
!
20120422121736
20120422121736:3393:|1|TRIAGE|COMPLAINT|^s^TRIAGEHEADER0=cheek fracture
20120422121736:3393:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=2 Emergent&^sADMISSION SOURCE:^TRIAGEHEADER4=Nursing Home&^sTRANSPORT:^TRIAGEHEADER5=Walked&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20120422121736:3393:|1|TRIAGE|PATIENT|^sNAME:=Sanders, Colonel David&^sAGE:^TRIAGEHEADER1=121&^sGENDER:^TRIAGEHEADER2=male&^sDOB:=September 09, 1890&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sRACE:=Caucasian / White
20120422121736:3393:|1|TRIAGE|DOMESTIC VIOLENCE|^S=No domestic violence
20120422121736:3393:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20120422121736
20120422121736:3393|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20120423114034:3393|238|EVENTS|TRANSFER|^c=Triage to Emergency Waiting
20120423114358:3393:::::::::::|237|PROBLEM LIST AUDIT|Stomach tear|^s=Added<LF>Confirmed<LF>Date Diagnosed: April 23, 2012<LF>Entered By: Jim Hoos<LF>Status: Active
20120423114358:3393|18|DIAGNOSIS|FINAL|^SPRIMARY:=Stomach pain^^U
20120423114357:3393|16|DISPOSITION|PATIENT|^s=Disposition Transport: Known&^s=Condition: Improved&^s=Patient left the department
20120423114403:3393|238|EVENTS|TRANSFER|^c=Removed from Emergency Waiting
!
