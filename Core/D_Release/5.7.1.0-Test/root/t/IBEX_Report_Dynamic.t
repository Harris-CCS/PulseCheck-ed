####################################################################
#                                                                  #
#                    IBEX_Report_Dynamic.t                         #
#                                                                  #
#   This program uses the Test::More module to test the            #
#   functionality of IBEX::Report::Dynamic, which is used to       #
#   create drill down  select boxes, headers, and some output for  #
#   reports.                                                       #
#                                                                  #
#   R. Rarey  03/26/2009                                           #
#                                                                  #
####################################################################

use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Report');
use_ok('IBEX::Report::Dynamic');
use_ok('IBEX::Time');
use TestMethods;

use strict;

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $SITE = 255;
$IBEX::AUTH::USER_SITE = $SITE;
my $USER = 99999;

our $DB = IBEX::DB->create();
our $ROOT = $DB->select_row("SELECT root from org WHERE site=$SITE")->{'root'};
my $res = $DB->select_row("SELECT TOP 1 short_date_fmt, long_date_fmt FROM drs WHERE site=?", $SITE);
$DB->execute("UPDATE drs SET short_date_fmt='', long_date_fmt='' WHERE site=?", $SITE);

my %RP = ('gender'          => 1,
          'age'             => 1,
          'dob'             => 1,
          'acuity'          => 1,
          'complaint'       => 1,
          'diagnosis'       => 1,
          'exitcode'        => 1,
          'lname'           => 1,
          'fname'           => 1,
          'mname'           => 1,
          'ageunits'        => 1,
          'bilstatusnotes'  => 1,
          'bilstatusnotes2' => 1,
          'gtime'           => 1,
          'attview'         => 1,
          'exitview'        => 1,
          'dname'           => 1,
          'severity'        => 1,
          'chartname'       => 1,
          'transcriber'     => 1,
          'medscanned'      => 1,
          'timertime'       => 1,
          'losmins'         => 1,
          'suffix'          => 1,
);
my %DD = %RP;

my ($LEGEND, $flag, @EXTRA_HEAD, $repname);
our (@CDENUM, @CDENAM, @CDETYP);

my @defaults_backup;
foreach(@IBEX::Report::Dynamic::defaults) {
  my @new_entry = @{$_};
  push(@defaults_backup, \@new_entry);
}

# Expected results for header tests
our @header_results = (
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Disposition,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement,Drug Name,SEVERITY',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement,Drug Name,SEVERITY',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement,ibex',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement',
  'Patient,1,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Facility Billing Status,Facility Billing Status Notes',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,Area',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE,Triage,Disposition,Profee Billing Status,Profee Billing Status Notes,LOS+greet',
  'Patient,1,2,Gender,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE,Triage',
  'Patient,1,2,Gender,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE,Triage',
  'Patient,1,2,Gender,DOB,Acuity,Complaint,Diagnosis,Account,EN,MD,RS,DE,Triage',
  'Patient,1,2,Gender,DOB,Acuity,Complaint,Diagnosis,Medical Record,Account,EN,MD,RS,DE,Triage',
  'Patient,1,2,Gender,DOB,Acuity,Complaint,Diagnosis,Medical Record,Person ID,Account,EN,MD,RS,DE,Triage',
);

# Expected results for legends
our @legend_results = (undef, "EN=Entry by ", "EN=Entry by MD=Attending ", "EN=Entry by MD=Attending RS=Resident ",);

# Expected results for column links
our @column_links = (
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on&gtimerp=on&ibexrp=on&doctorrp=on&residentrp=on&primarynurserp=on",
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on&gtimerp=on&ibexrp=on&doctorrp=on&residentrp=on&primarynurserp=on&deptrp=on&wardrp=on",
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on&gtimerp=on&ibexrp=on&doctorrp=on&residentrp=on&primarynurserp=on&deptrp=on&wardrp=on",
);

# Reset opts substrings and other columns to known values
set_field('org', "site=$SITE", 'staylong', 30);
set_field('org', "site=$SITE", 'staymed', 20);
 
my $org  = $DB->select_row("SELECT * FROM org WHERE site=$SITE");
my $opts = $org->{'opts'};
substr($org->{'opts'}, 147, 1, 'Y');
$org->{'maxdepts'} = 0;
$DB->execute("UPDATE org SET opts='$org->{opts}',exitcs=$SITE WHERE site=$SITE");

my $params = $org->{'root'} . 'temp' . $IBEX::DIR . 'repcols$' . $USER . '.txt';
unlink $params;

# Start tests

# Show ibex
my $GRIDFILE = $ROOT . '\\t\\IBEX_Report_Dynamic.grid';
my $REPORT   = IBEX::Report::Dynamic->new($GRIDFILE);
$flag    = "Y";
$repname = "Testlib38";
$DB->execute("DELETE FROM idx WHERE type in('E','ET') AND site=$SITE");
$DB->execute("INSERT INTO idx (type,site,id,status,name,misc,misc2,misc3) VALUES ('E', $SITE,'ICU','A','$SITE test','','')");
$DB->execute("INSERT INTO idx (type,site,id,status,name,misc,misc2,misc3) VALUES ('ET', $SITE, 'INPT', 'A', 'Inpatient', NULL, NULL, NULL)");
$DB->execute("INSERT INTO idx (type,site,id,status,name,misc,misc2,misc3) VALUES ('ET', $SITE, 'OBS', 'A', 'Observation', NULL,  NULL, NULL)");

$REPORT->drill_header($DB, \%RP, $SITE, \$LEGEND, $flag, \@EXTRA_HEAD, $repname);

# Test columnlinks
is($REPORT->drill_columnlinks($repname, $USER, $org), $column_links[0], "First columnlinks correct");

# But adding maxdepts > 1 should
$org->{'maxdepts'} = 20;
is($REPORT->drill_columnlinks($repname, $USER, $org), $column_links[1], "Second columnlinks correct");

substr($org->{'opts'}, 147, 1, 'N');
$repname = 'rep28';
is($REPORT->drill_columnlinks($repname, $USER, $org), $column_links[2], "Third columnlinks correct");

# Start testing the drill header
our $header_pos = 0;
test_header();

# Add dept, should modify @CDENUM, @CDENAM, and @CDETYP
$RP{'dept'} = 1;
test_header();

# Add ibex, should modify header (@HD)
delete @RP{'severity','dname'};
$RP{'ibex'} = 1;
test_header();

# Set opts position 147 to 'N', set reportname to 'rep28', should modify header.
$repname = "rep923";
substr($opts, 147, 1, 'N');
$DB->execute("UPDATE org SET opts='$opts' WHERE site=$SITE");
test_header();

# Set opts position 147 to 'Y', set reportname to 'rep28', should modify header
substr($opts, 147, 1, 'Y');
$repname = "rep28";
$DB->execute("UPDATE org SET opts='$opts' WHERE site=$SITE");
test_header();

# Reset repname, should not modify header
$repname = "Testlib38";
test_header();

# Delete $RP{losmins} and $RP{gtime}, should modify header with $RP{los}
delete @RP{'losmins','gtime'};
test_header();

# Hide ibex
$flag = "N";
$header_pos++;

$REPORT->_temp_unhide_ibex(1);
$flag = "Y";

# Empty extra header
@EXTRA_HEAD = ("");
test_header();

# Single-item extra header
@EXTRA_HEAD = ("1");
test_header();

# Double-item extra header
delete $RP{'attview'};
@EXTRA_HEAD = ("1", "2");
test_header();

delete @RP{'dept','timertime'};
$RP{'bilstatus'} = 'A';
test_header();

$RP{'bilstatus'}  = undef;
$RP{'bilstatus2'} = 'B';
test_header();

$RP{'dept'} = undef;
$RP{'ward'} = 'A';
test_header();

my $IBEX = '20080706050403';

$RP{'admitday'} = 7;
$RP{'ibex'}     = $IBEX;
delete $RP{'ward'};
test_header();

$RP{'los'} = 10;
test_header();

# Start adding items to the legend/header
my $legend_pos = 0;
foreach my $newpart (qw(user doctor resident drextender)) {
  $RP{$newpart} = 1;
  test_legend($LEGEND, $legend_pos, "Legend matched");
  $LEGEND = "";
  test_header();
  $legend_pos++;
}

$RP{'lname'} = undef;
test_header();

$RP{'fname'} = undef;
test_header();

$RP{'age'} = undef;
test_header();

delete @RP{'exitcode','exittype','bilstatus2','los','gtime','losmins'};

substr($org->{'opts'}, 147, 1, 'N');
$repname = 'rep28';
test_header();

delete $RP{'gtime'};
delete $DD{'gtime'};
$RP{'losmins'} = $DD{'losmins'} = 1;
test_header();

$RP{'acctnum'} = 1;
test_header();
is($REPORT->get_column_type('Account'), IBEX::Report::CHAR(), 'Set column type for Account');

$RP{'medrec'} = 1;
test_header();
is($REPORT->get_column_type('Medical Record'), IBEX::Report::CHAR(), 'Set column type for Medical Record');

$RP{'person'} = 1;
test_header();
is($REPORT->get_column_type('Person ID'), IBEX::Report::CHAR(), 'Set Column type for Person ID');

delete @RP{'acctnum','medrec','person'};

# Start testing lib38_drill_output
my %DRS = ();
my $LC  = 1;

my $time_display = IBEX::Time::date2str($IBEX, 0, 1);

# Expected results for drill_output links
our @drill_results = (
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID_NUM"><INPUT TYPE=RADIO NAME="ibex" VALUE="" >1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" >1 1 1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">MINOR</TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">UNDETERMINED</TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">MODERATE</TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">SEVERE</TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">CONTRAINDICATED</TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="grid_staylong">2:10</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="grid_staymed">:21</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="grid_num">:01</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ><A HREF="javascript:sendRequest(\'ibex3g.ibx?p=' . $IBEX . '\',bookmarkReturn)"><span id="bookmark_' . $IBEX . '" class="bookmark" style="">&#223;</span></A></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" >A, B 1 1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">Documentation supports Inpatient</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">Documentation supports Observation</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
  '<TR CLASS="data_row0" id="tr_' . $IBEX . '"><TD CLASS="GRID"><INPUT TYPE=RADIO NAME="ibex" VALUE="' . $IBEX . '" onClick="location.replace(\'#end\')" ></TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID"></TD><TD CLASS="GRID">' . $time_display . '</TD><TD CLASS="GRID">Documentation supports Observation</TD><TD CLASS="GRID"></TD><TD CLASS="GRID_NUM">1</TD><TD CLASS="GRID">' . $time_display . '</TD></TR>',
);

our $drill_pos = 0;
test_output();

$flag = "N";
test_output();

test_output({ 'lname' => undef, 'fname' => undef });
test_output({ 'lname' => 1 });
test_output({ 'lname' => undef, 'fname' => 1 });

our $ANYS = ['anycode1'];
test_output();

$ANYS = [''];
test_output();

$ANYS = undef;
test_output({ 'gender' => undef });

$DD{'age'} = undef;
test_output();

test_output({ 'admitday' => 7 });
test_output({ 'ibex'     => undef, 'admitday' => undef });
test_output({ 'exitdate' => $IBEX });
test_output({ 'severity' => 1 });

$RP{'severity'} = 1;
$DD{'severity'} = undef;
test_output();

foreach (265, 270, 275, 280, 290, 295, 300) {
  $DD{'severity'} = $_;
  test_output();
}

delete $RP{'severity'};
test_output({ 'severity' => undef });

$flag = 'Y';
$DD{'ibex'} = $RP{'ibex'} = 20080706050403;
$DRS{'autoscroll'} = 'Y';
test_output();

$DD{'losmins'} = $DD{'gtime'} = $org->{'staylong'} + 100;
test_output({ 'losmins' => $DD{'losmins'}, 'gtime' => $DD{'gtime'} });
$DD{'losmins'} = $DD{'gtime'} = $org->{'staymed'} + 1;
test_output({ 'losmins' => $DD{'losmins'}, 'gtime' => $DD{'gtime'} });
$DD{'losmins'} = $DD{'gtime'} = 1;
test_output({ 'losmins' => $DD{'losmins'}, 'gtime' => $DD{'gtime'} });
test_output({ 'bookmark'  => '20080706050403' });
test_output({ 'bilstatus' => 'A' });
delete $RP{'gtime'};
test_output();
delete $RP{'losmins'};
test_output();
substr($org->{'opts'}, 147, 1, 'N');
$repname = 'rep28';
test_output();
$DD{'lname'} = 'A';
$DD{'fname'} = 'B';
test_output({ 'lname' => 'A', 'fname' => 'B' });
delete $RP{'admitday'};
delete $DD{'admitday'};
test_output();

$RP{'carebridge'} = 1;
test_output();

$DD{'carebridge'} = 'FOO';
test_output();

$DD{'carebridge'} = 'INPT';
test_output();

$DD{'carebridge'} = 'OBS';
test_output();

test_output({'bilstatus2' => 'B'});

# Start testing drill_selects
reset_defaults();
substr($org->{'opts'}, 2, 1, 'N');## turn off Carebridge
foreach(@IBEX::Report::Dynamic::defaults) {
  $_->[0] = '#' . $_->[0];
}
my $out = get_drill_selects_output();
while($out =~ /<INPUT TYPE=CHECKBOX NAME="([^"]+)">/g) {
  like($1, qr/anycode\drp/, 'Only found custom code checkbox in drill_selects output');
}

my @anynames = @{$org}{'anyname1','anyname2','anyname3','anyname4',
                       'anyname5','anyname6','anyname7','anyname8'};
my @row_labels = qw(Info Status Account Staff Other);
my $i=1;
$org->{'maxdepts'} = 1;
foreach my $row_label (@row_labels) {
  foreach(@IBEX::Report::Dynamic::defaults) {
    $_->[2] = 0 if ($_->[2] == $i);
  }
  if ($row_label eq 'Other') {
    delete @{$org}{'anyname1','anyname2','anyname3','anyname4',
                   'anyname5','anyname6','anyname7','anyname8'};
  }
  my $out = get_drill_selects_output();
  unlike($out, qr/$row_label : /, "No $row_label row in drill_selects output");
  foreach(@row_labels) {
    next if ($_ eq $row_label);
    like($out, qr/$_ : /, "Found $_ row in drill_selects output");
  }
  $i++;
}
@{$org}{'anyname1','anyname2','anyname3','anyname4',
        'anyname5','anyname6','anyname7','anyname8'} = @anynames;

$org->{'maxdepts'} = 20;
my $out = get_drill_selects_output();
$REPORT->drill_selects('rep08', $USER, $org);
foreach (@row_labels) {
  like($out, qr/$_ : /, 'Found expected string in drill_selects output');
}

$org->{'anyname1'} = '';
my $out = get_drill_selects_output();
unlike($out, qr/anyname1/, 'Did not find unexpected string in drill_selects output');

$org->{'maxdepts'} = 0;
my $out = get_drill_selects_output();
unlike($out, qr/Department/, 'Did not find unexpected string in drill_selects output');
unlike($out, qr/Area/,       'Did not find unexpected string in drill_selects output');

$org->{'maxdepts'} = 2;
my $out = get_drill_selects_output();
like($out, qr/Department/, 'Found expected string in drill_selects output');
like($out, qr/Area/,       'Found expected string in drill_selects output');

my $out = get_drill_selects_output();
like($out, qr/CHECKBOX/, 'Found expected string in drill_selects output');

open my $f, '>', $params;
close($f);

my $out = get_drill_selects_output();
like($out, qr/CHECKBOX/, 'Found expected string in drill_selects output');

open $f, '>', $params;
print $f "a=b&personrp=Y";
close($f);

my $out = get_drill_selects_output();
like($out, qr/personrp/, 'Found expected string in drill_selects output');

unlink $params;

sub cleanup {
  if ($DB && $res) {
    $DB->execute("UPDATE drs SET short_date_fmt=?, long_date_fmt=? WHERE site=?", $res->{'short_date_fmt'}, $res->{'long_date_fmt'}, $SITE);
  }
}

sub get_header {
  my $REPORT = shift;
  return join(",", map { $_->get_display_value() } $REPORT->get_header());
}

sub test_output {
  my $RP_args = shift;
  my %RP      = %{ \%RP };
  my %DD      = %{ \%DD };
  $RP{$_} = $RP_args->{$_} foreach (keys(%{$RP_args}));
  my $REPORT = IBEX::Report::Dynamic->new($GRIDFILE);
  $REPORT->drill_header($DB, \%RP, $SITE, \$LEGEND, 'N', [], $repname);
  $REPORT->drill_output(\%DD, \%RP, \%DRS, $flag, $LC, $ANYS);
  chomp(my $received_output = join("", $REPORT->render_html_rows()));
  is(lc $received_output, lc $drill_results[$drill_pos], 'Drill output ' . ($drill_pos + 1) . ' matched');
  $drill_pos++;
}

sub test_header {
  $REPORT = IBEX::Report::Dynamic->new($GRIDFILE);
  $REPORT->drill_header($DB, \%RP, $SITE, \$LEGEND, $flag, \@EXTRA_HEAD, $repname);
  my $received_header = get_header($REPORT);
  is($received_header, $header_results[$header_pos], 'Header output ' . ($header_pos + 1) . ' matched');
  $header_pos++;
}

sub test_legend {
  my ($LEGEND, $expected_pos, $message) = @_;
  is($LEGEND, $legend_results[$expected_pos], $message);
}

sub get_drill_selects_output {
  my $out = redirect_stdout();
  my $REPORT = IBEX::Report::Dynamic->new($GRIDFILE);
  $REPORT->drill_selects('rep08', $USER, $org);
  reset_defaults();
  return ${$out};
}

sub reset_defaults {
  @IBEX::Report::Dynamic::defaults = ();
  foreach(@defaults_backup) {
    my @new_entry = @{$_};
    push(@IBEX::Report::Dynamic::defaults, \@new_entry);
  }
}