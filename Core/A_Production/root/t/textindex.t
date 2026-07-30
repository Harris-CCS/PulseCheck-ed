#!/usr/bin/perl

use strict;
use warnings;

use IBEX::DB;
use Fcntl qw(:DEFAULT :flock);
use TestMethods;
use Test::More qw/no_plan/;
use Test::Trap;

my $idxroot = IBEX::DB->create()->select_row('select idxroot from org where site = 1')->{'idxroot'};
$idxroot =~ tr/\\/\//s;
$idxroot = '/' . $idxroot if $idxroot =~ /^\//;
require_ok("${idxroot}textindex.ibx");
my $disconnect = 0;
ok( my ( $root, $idxrt, $dbh ) = get_roots($disconnect), 'can call get_roots()' );

my $pats       = '';
my $site       = 255;
my $startdir   = $root . 'inc\\' . $site . '\\nct\\';
( my $perl     = $^X ) =~ tr#\\#/#s;
my $prog       = $idxroot . '\\' . 'textindex.ibx';
my $start      = '';
my $end        = '';
my $type       = 'n';
my $incr_upd_str = 'Wrote 42 unique words and 0 words remain';
my $total_words = 50;
my $verify_str = 'File appears VALID';

my $ibex = '20100809142501';
my $month = substr( $ibex, 4, 2 );
my $year = substr( $ibex, 0, 4 );

# Get the data and write it out to a chart
my $chartfile = $root . 'inc\\' . $site . '\\nct\\' . $year . '\\' . $month
                . '\\' . $ibex . '.txt';
ok((open my $chart, ">", $chartfile), "Opened chart file $chartfile");
foreach (<DATA>) {
  print $chart $_;
}
close $chart;
ok( -e $chartfile, 'test chart file written successfully' );

my $index_word = 'guitar';
my $idx_dir = $idxroot . $site . '\\' . $year . '\\';
my $index = substr( $index_word, 0, 1 ) . DB_EXT();
my $index_file = $idx_dir . $type . '\\' . $index;
my $header_file =  $idx_dir . $type . '\\' . HEADER_FILENAME();
my $filelist_file = $idx_dir . FILELIST_DB_FILENAME();

# Test get_active_pats()
my @r = trap { $pats = get_active_pats( 'test', $site ) };
is( substr($trap->die,0 ,21), "Can't locate object m", 'Expecting get_active_pats() to die');
ok( $pats = get_active_pats( $dbh, $site ), 'can call get_active_pats()' );

# Test get_delete_list
open my $fl, '>', $filelist_file;
close $fl;
is( get_delete_list($site, $year, {}), undef, "get_delete_list() called with bad filelist" );
unlink $filelist_file;
unlink $idx_dir . HEADER_FILENAME();

our %CONFIG = ( 'idxroot'         => $idxroot,
                'root'            => $root,
                'write_threshold' => 50,
                'engine'          => 1,
                'start_ibex'      => '20100809142501',
                'end_ibex'        => '20100809142501',
                'logfile'         => $idxroot . LOG_FILE_NAME(),
                'debug'           => 1 );

# Test process_config_file()
my $configfile = $root . 'inc\\1\\textindex.cfg';
if (-e $configfile ) {
  my $ren_cmd = 'ren "' . $configfile . '" "' . $configfile . '2' . '"';
  `$ren_cmd`;
}
ok((open my $cf, ">", $configfile), "Opened config file $configfile");
print $cf 'test=4';
close $cf;
ok( -e $configfile, 'config file written successfully' );
is(process_config_file(), undef, "process_config_file() called OK");
is($CONFIG{'test'}, 4, "Test data stored properly");
unlink $configfile;
delete $CONFIG{'test'};
if (-e $configfile . '2') {
  my $ren_cmd = 'ren "' . $configfile . '2' . '" "' . $configfile . '"';
  `$ren_cmd`;
}

# Run textindexing as incremental update
# Validate log results and index file creation
$CONFIG{'verify_in_db'} = 1;
my $pat = get_test_patient({'ibex' => $ibex,'site' => $site}, 1);
is( main(), undef, "incremental update performed" );
ending();
ok(-e $index_file, "database file created properly");
delete $CONFIG{'verify_in_db'};

# Test idx_years
my ($st1,$en1) = ($CONFIG{'start_ibex'}, $CONFIG{'end_ibex'});
delete $CONFIG{'start_ibex'};
delete $CONFIG{'end_ibex'};
ok(@{idx_years($site)}[0], "idx_years() ran w/o defined range");
($CONFIG{'start_ibex'}, $CONFIG{'end_ibex'}) = ($st1, $en1);

# invoke_end_blocks_before_exec();

# Run tests for ibex range check
my %temp_cfg = %CONFIG;
my @range_data = ({'start_ibex' => '12345678901234','end_ibex' => '12345678901234',
                   'start' => '12345678901234','end' => '12345678901234'},
                  {'start_ibex' => '12345678901235','end_ibex' => '12345678901234',
                   'start' => '12345678901234','end' => '12345678901235'},
                  {'start_ibex' => '1234','end_ibex' => '1234',
                   'start' => undef,'end' => undef},
                  {'start_ibex' => 'abcdefghijklmn','end_ibex' => 'abcdefghijklmn',
                   'start' => undef,'end' => undef},
                  {'end_ibex' => '12345678901234',
                   'start' => undef,'end' => '12345678901234'},
                  {'start_ibex' => '12345678901234',
                   'start' => '12345678901234','end' => undef},
                 );
%CONFIG = ();
foreach my $rdata ( @range_data ) {
  foreach my $hibex ( keys %{$rdata} ) {
    $CONFIG{$hibex} = $rdata->{$hibex};
  }
  ibex_range_check();
  is($CONFIG{'start_ibex'},$rdata->{'start'},"ibex_range_check() test succeeded for start ibex");
  is($CONFIG{'end_ibex'},$rdata->{'end'},"ibex_range_check() test succeeded for end ibex");
  %CONFIG = ();
}
%CONFIG = %temp_cfg;

# Run textindexing in verify mode
$CONFIG{'verifyonly'} = 1;
open_log_file();
@r = trap { main() };
is( $trap->exit, 0, 'Expecting main() to exit with 0');
ending();
check_log($verify_str);
is( process_verify_op($index_file), undef, "verify operation performed on index" );
ending();
check_log($verify_str);
is( process_verify_op($filelist_file), undef, "verify operation performed on filelist" );
ending();
check_log($verify_str);
delete $CONFIG{'verifyonly'};

# Test command_line_config()
$ARGV[0] = 'testing=1';
is(command_line_config(), undef, "calling command_line_config()");
is($CONFIG{'testing'}, 1, "verified command_line_config()");
delete $CONFIG{'testing'};
undef @ARGV;

# Test display_usage()
@r = trap { display_usage() };
is( $trap->exit, 0, 'Expecting display_usage() to exit with 0');

# Set up data for calling display_usage()
my @test_data = ({'verify' => 1,'delete' => 1},
                 {'verify' => 1,'init' => 1},
                 {'verify' => 1,'incfile' => 1},
                 {'delete' => 1,'init' => 1},
                 {'delete' => 1,'incfile' => 1},
                 {'init' => 1,'incfile' => 1},
                 {'verify' => 1},
                 {'incfile' => 1});

# Test validate_options() using test data expected to exit normally
foreach my $tdata ( @test_data ) {
  @r = trap { validate_options($tdata) };
  is( $trap->exit, 0, 'Expecting validate_options() to exit with 0');
}

# Set up data for calling display_usage()
@test_data = ({'verify' => 1,'index_name' => 1},
              {'delete' => 1},
              {'incfile' => 1,'file_name' => $idxroot . 'textindex.ibx'});
# Test validate_options() using test data expected to exit normally
foreach my $tdata ( @test_data ) {
  is( validate_options($tdata), undef, 'Expecting validate_options() to be called');
}

# Set up data for calling display_usage()
@test_data = ({'incfile' => 1,'file_name' => 'stuff'},
             );

# Test validate_options() using test data expected to exit normally
foreach my $tdata ( @test_data ) {
  @r = trap { validate_options($tdata) };
  is( $trap->exit, 0, 'Expecting validate_options() to exit with 0');
}

# Test validate_options() for expected abnormal exit
$CONFIG{'engine'} = 0;
@r = trap { validate_options() };
is( $trap->exit, 1, 'Expecting validate_options() to exit with 1');
$CONFIG{'engine'} = 1;

# Test get_last_run()
ok(get_last_run() > 0, "get_last_run() ran OK");

# Test the audit file subroutines
$CONFIG{'audit_file'} = $idxroot . 'audit' . RAW_EXT();
my $rhash = { $site => $year };
is(write_audit_file($rhash), undef, "write_audit_file() called successfully");
my $hash = read_audit_file();
is($hash->{$site}, $year, "read_audit_file() returned proper data");
unlink $CONFIG{'audit_file'};

# Test parse_ibex_file()
$CONFIG{'ibex_file'} = $idxroot . 'ibexdata' . TXT_EXT();
open my $DATA, '>', $CONFIG{'ibex_file'};
print $DATA "$site|$ibex\n";
print $DATA "1234|$ibex\n";
print $DATA "999|$ibex\n";
print $DATA "0|$ibex\n";
print $DATA "$site|1234\n";
print $DATA "$site||$ibex\n";
close $DATA;
$hash = parse_ibex_file();
unlink $CONFIG{'ibex_file'};
is($hash->{$site}->{$year}->[0], $ibex, "parse_ibex_file() returned proper data");

# Test process_ibex_file()
my (%filelist, @do);
read_filelist( $idx_dir, \%filelist );
my ($s, $e) = ($CONFIG{'start_ibex'}, $CONFIG{'end_ibex'});
delete $CONFIG{'start_ibex'};
delete $CONFIG{'end_ibex'};
is(process_ibex_file($pats, {'site'=>$site,'year'=>$year,'startdir'=>$root.'inc/'.$site.'/nct/'.$year.'/'},
                     {$site => {$year => ['23456789012345']}}, \%filelist, \@do), 1, "process_ibex_file() called successfully");
$filelist{DB_HANDLE()}->disconnect;
read_filelist( $idx_dir, \%filelist );
($CONFIG{'start_ibex'}, $CONFIG{'end_ibex'}) = ($s, $e);
is(process_ibex_file($pats, {'site'=>$site,'year'=>$year,'startdir'=>$root.'inc/'.$site.'/nct/'.$year.'/'},
                     $hash, \%filelist, \@do), 1, "process_ibex_file() called successfully");
$filelist{DB_HANDLE()}->disconnect;

# Test write_words()
my $rdata = { 'site' => $site, 'year' => $year, 'forcedump' => 1 };
my $rtmpwords = {};
my %sqldata = ();
push @{$rtmpwords->{$type.'|green'}}, {'ibex' => $ibex, 'pos' => 100};
%filelist = ();
read_filelist( $idx_dir, \%filelist );
is( write_words($rdata,$rtmpwords,\%filelist,\%sqldata), undef, "can call write_words() successfully" );
$sqldata{$type}->{DB_HANDLE()}->disconnect;
$sqldata{$type}->{'g'}->{DB_HANDLE()}->disconnect;
$filelist{DB_HANDLE()}->disconnect;

# Test process_init_op() and init_launch()
$start = $ibex;
$end = $ibex;
is( init_launch( $perl, $prog, $start, $end ), 0, 'can call init_launch()' );
$^X = '';
@r = trap { process_init_op() };
ok( $trap->die =~ /^Cannot find perl/, 'Expecting process_init_op() to die');

# Test process_stopwords()
delete $CONFIG{'clear_index'};
delete $CONFIG{'verifyonly'};
$CONFIG{'process_stopwords'} = 1;
is( main(), undef, "process_stopwords() performed" );
ending();
open my $SKIP, '>', $idx_dir . 'skiplist' . $site . RAW_EXT();
print $SKIP 'pizza';
close $SKIP;
is(process_stopwords(), undef, "process_stopwords() called successfully");
unlink $idx_dir . 'skiplist' . $site . RAW_EXT();
delete $CONFIG{'process_stopwords'};

# Test text_low_high()
ok( my ( $st, $en, $smonth, $emonth ) = text_low_high(), 'can call text_low_high()' );

# Test update_filelist()
%temp_cfg = %CONFIG;
%CONFIG = ();
get_delete_list($site, $year, \%main::DEL_IBEX_LIST);
is(update_filelist($site, $year), undef, "called update_filelist()");
$CONFIG{'start_ibex'} = '2011';
my @year_data = ({'start_ibex' => '2011'},{'end_ibex' => '2013'},{'start_ibex' => '2011','end_ibex' => '2013'});
foreach my $data ( @year_data ) {
  %CONFIG = ();
  $CONFIG{$_} = $data->{$_} foreach ( keys %{$data} );
  is(update_filelist($site, $year), undef, "called update_filelist()");
}
$main::DEL_IBEX_LIST{$site}->{$year}->{'all'} = 0;
%CONFIG = ();
$CONFIG{'start_ibex'} = '2012';
$CONFIG{'idxroot'} = $idxroot;
$main::DEL_IBEX_LIST{$site}->{$year} = {$ibex => 1};
is(update_filelist($site, $year), undef, "called update_filelist()");
%CONFIG = %temp_cfg;

# Add additional data and test update_indexes()
my $sql = 'INSERT INTO data (word,ibex,count) VALUES (?,?,?)';
my $dbhh = connect_db( $index_file, { 'PrintError' => 0, 'AutoCommit' => 1,'sqlite_see_if_its_a_number' => 1, } );
my $sth = $dbhh->prepare( $sql )
            or die "Cannot prepare insert: $DBI::errstr, $!\n";
$sth->execute('guitar','20100809142500',1) or die "Cannot execute insert: $DBI::errstr, $!\n";
undef $sth;
$dbhh->disconnect;
is(update_indexes($site, $year, $type, $index), 1, "called update_indexes()");

# Test file_lock()
my $lock = file_lock( $idxroot . 'textindex.lck',
                      O_WRONLY | O_CREAT );
@r = trap { file_lock( $idxroot . 'textindex.lck', O_WRONLY | O_CREAT ) };
ok( $trap->die =~ /^Another instance of textindex/, 'Expecting file_lock() to die');
close $lock if ( $lock );

# Test open_log_file()
close $CONFIG{ 'logfilehandle' };
$CONFIG{'debug'} = 1;
$CONFIG{'append_log'} = 1;
is(open_log_file(), undef, "open_log_file() succeeded in append mode");
delete $CONFIG{'append_log'};
my $logfile = $CONFIG{'logfile'};
$CONFIG{'logfile'} = 'Nonsense text>';
my $out = redirect_stderr();
is(open_log_file(), undef, "log file is already open");
delete $CONFIG{'debug'};
is(open_log_file(), undef, "log file is already open");
$CONFIG{'logfile'} = $logfile;
open_log_file();

# Test the index deleting functionality
$CONFIG{'clear_index'} = 1;
$ARGV[0] = '-d';
@r = trap { main() };
is( $trap->exit, 0, 'Expecting main() to exit with 0');
$out = redirect_stdout();
is( process_clear_op([$site]), undef, "clear operation performed" );
ending();
ok(!-e $index_file, "database index file deleted properly");
ok(!-e $header_file, "database header file deleted properly");

unlink $chartfile;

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
  unlink $chartfile if ( defined $chartfile && -e $chartfile );
}

sub ending {
  close $main::LOCKFILE if ( $main::LOCKFILE );
  if ( $CONFIG{ 'logfilehandle' } ) {
    close $CONFIG{ 'logfilehandle' };
  }
}

sub check_log {
  my $find_str = shift;

  my $found = 0;
  open my $LOG, '<', $CONFIG{'logfile'};
  foreach (<$LOG>) {
    if ( $_ =~ /$find_str/ ) {
      $found = 1;
      last;
    }
  }
  ok($found, "Found $find_str in log");
}

sub invoke_end_blocks_before_exec {
  use B;
  my @ENDS = B::end_av->ARRAY;
  foreach my $END (@ENDS) {
    $END->object_2svref->();
  }
}

__DATA__
20100809142501:7026:|1|TRIAGE|COMMENT|^s=Bleeding due to vigorous guitar playing at loud volume
20100809142501:7026:|1|TRIAGE|COMPLAINT|^s^TRIAGEHEADER0=bloody fingers and ears
20100809142501:7026:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Walked&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=Waiting
20100809142501:7026:|1|TRIAGE|PATIENT|^sNAME:=Nugent, Ted&^sAGE:^TRIAGEHEADER1=61&^sGENDER:^TRIAGEHEADER2=male&^sDOB:=Mon Dec 13, 1948&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sMEDICAL RECORD NUMBER:=8762992922&^sACCOUNT NUMBER:=089798722&^sPERSON ID:=8967876
20100809142501:7026:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20100809142501
20100809142501:7026|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
