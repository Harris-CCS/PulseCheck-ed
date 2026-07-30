####################################################################
#                                                                  #
#                            lib38.t                               #
#                                                                  #
#   This program uses the Test::More module to test the            #
#   functionality of lib38, which is used to create drill down     #
#   select boxes, headers, and some output for reports.            #
#                                                                  #
#   R. Rarey  07/25/2007                                           #
#                                                                  #
####################################################################
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Time');
require_ok('lib19.ibx');
require_ok('lib38.ibx');

my $SITE = $IBEX::AUTH::USER_SITE = 255;
my $USER = 99999;

our $DB = IBEX::DB->create();
ok($DB, 'Got database');

# Reset opts substrings and other columns to known values
my $org = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);
my $opts = $org->{'opts'};
my ($first_opts, $staylong, $staymed) = @{$org}{'opts','staylong','staymed'};
substr($opts,147,1) = 'Y';
substr($org->{'opts'},132,1) = 'Y';
$org->{'maxdepts'} = 0;
$org->{'opts'} = $opts;
$org->{'staylong'} = 240;
$org->{'staymed'} = 120;
my $org_sql = 'UPDATE org SET opts=?,staylong=?,staymed=? WHERE site=?';
$DB->execute($org_sql, @{$org}{'opts','staylong','staymed'}, $SITE);

my %RP = (
  'gender'         => 1, 'age'             => 1,
  'dob'            => 1, 'acuity'          => 1, 'complaint'   => 1,
  'diagnosis'      => 1, 'exitcode'        => 1, 'lname'       => 1,
  'fname'          => 1, 'mname'           => 1, 'ageunits'    => 1,
  'bilstatusnotes' => 1, 'bilstatusnotes2' => 1, 'gtime'       => 1,
  'attview'        => 1, 'exitview'        => 1, 'dname'       => 1,
  'severity'       => 1, 'chartname'       => 1, 'transcriber' => 1,
  'medscanned'     => 1, 'timertime'       => 1, 'losmins'     => 1,
  'suffix'         => 1
);

my ($LEGEND, $flag, @EXTRA_HEAD, $repname);
our (@CDENUM, @CDENAM, @CDETYP);

# Expected results for header tests
our @header_results = (
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Disposition,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement,Drug Name,SEVERITY',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement,Drug Name',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,LOS+greet,Mins to attending<BR>acknowledgement',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement,Drug Name',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement,Drug Name,ibex',
  'Patient,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement,Drug Name',
  'Patient,1,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time,Mins to attending<BR>acknowledgement',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,Triage,Disposition,Department,Timer Time',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,Triage,Disposition,Department',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,Triage,Disposition',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,Triage',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
  'Patient,1,2,Gender,Age,DOB,Acuity,Complaint,Diagnosis,EN,MD,RS,DE',
);

my $admdoc = IBEX::Escape::html_escape($org->{'admdoc'});
my $attdoc = IBEX::Escape::html_escape($org->{'attdoc'});
my $refdoc = IBEX::Escape::html_escape($org->{'refdoc'});

# Expected results for legends
our @legend_results = (
  "",
  "EN=Entry by ",
  "EN=Entry by MD=Attending ",
  "EN=Entry by MD=Attending RS=Resident ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by FD=First Doctor ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by FD=First Doctor FC=Facility Coder ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by FD=First Doctor FC=Facility Coder PC=Profee Coder ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by PC1=$admdoc FD=First Doctor FC=Facility Coder PC=Profee Coder ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by PC1=$admdoc PC2=$attdoc FD=First Doctor FC=Facility Coder PC=Profee Coder ",
  "EN=Entry by MD=Attending RS=Resident DE=Doctor Extender RN=Primary Nurse NE=Nurse Extender CN=Charge Nurse TN=Triage Nurse Reg=Registered by PC1=$admdoc PC2=$attdoc PC3=$refdoc FD=First Doctor FC=Facility Coder PC=Profee Coder ",
);

# Expected results for column links
our @column_links = (
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on&gtimerp=on&ibexrp=on&doctorrp=on&residentrp=on&primarynurserp=on",
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on&gtimerp=on&ibexrp=on&doctorrp=on&residentrp=on&primarynurserp=on",
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on&gtimerp=on&ibexrp=on&doctorrp=on&residentrp=on&primarynurserp=on&deptrp=on&wardrp=on",
  "&fnamerp=on&lnamerp=on&agerp=on&phonerp=on&complaintrp=on&diagnosisrp=on&acuityrp=on",
);

my $IBEX = 20080706050403;
my $time_display = IBEX::Time::date2str($IBEX, 0, 1);

# Expected results for drill_output links
our @drill_results = (
  qq[<TR CLASS="data_row0"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="1" >1, 1 1 1</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid_num">11</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
	qq[<TR CLASS="data_row0"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="1" >1, 1 1 1</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid_num">11</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid_num">1</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" ><A HREF="javascript:sendRequest('ibex3g.ibx?p=$IBEX',bookmarkReturn)"><span id="bookmark_$IBEX" class="bookmark" style="display:none">&#223;</span></A></TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" ><A HREF="javascript:sendRequest('ibex3g.ibx?p=$IBEX',bookmarkReturn)"><span id="bookmark_$IBEX" class="bookmark" style="">&#223;</span></A></TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >lname, fname mname suffix</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">5:40</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_staylong">340</TD><TD CLASS="grid">severity</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >lname, fname mname suffix</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">2:01</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_staymed">121</TD><TD CLASS="grid">severity</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >lname, fname mname suffix</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">:01</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">severity</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >fname mname suffix</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">:01</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">severity</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >lname</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">:01</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">severity</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >lname</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">:01</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">severity</TD></TR>],
  qq[<TR CLASS="data_row0" id="tr_$IBEX"><TD CLASS="grid"><INPUT TYPE=RADIO NAME="ibex" VALUE="$IBEX" onClick="location.replace('#end')" >lname</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid_num">15340</TD><TD CLASS="grid_num">15340</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid"><div>dob</div></TD><TD CLASS="grid">&lt;acuity</TD><TD CLASS="grid">complaint</TD><TD CLASS="grid">diagnosis</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">admdoc</TD><TD CLASS="grid">attdoc</TD><TD CLASS="grid">refdoc</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">$time_display</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">&nbsp;</TD><TD CLASS="grid">timertime</TD><TD CLASS="grid_num">:01</TD><TD CLASS="grid">attview</TD><TD CLASS="grid_num">1</TD><TD CLASS="grid">severity</TD></TR>],
);

# Start tests

# Show ibex
our $IBEXGRID = IBEX::GRID->new();
$flag = "Y";
$repname = "Testlib38";
my $res = $DB->select_row("SELECT id FROM idx WHERE site=$SITE AND type='E'");
unless ($res->{'id'} =~ /\S/) {
	$DB->execute("INSERT INTO idx (type,site,id,status,name,misc,misc2) VALUES ('E',$SITE,'ICU','A','$SITE test','','')");
}
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 0, "First header matched");
my $first_count = scalar(@CDENUM);
ok($first_count > 0, "\@CDENUM has content");

# Test columnlinks
my $params = $org->{'root'} . 'temp' . $IBEX::DIR . 'repcols$' . $USER . '.txt';
unlink $params;
is(lib38_drill_columnlinks($repname, $USER, $org), $column_links[0], "First columnlinks correct");

# This should not change columnlinks
substr($org->{'opts'},132,1) = 'N';
unlink $params;
is(lib38_drill_columnlinks($repname, $USER, $org), $column_links[1], "Second columnlinks correct");

# But adding maxdepts > 1 should
$org->{'maxdepts'} = 20;
unlink $params;
is(lib38_drill_columnlinks($repname, $USER, $org), $column_links[2], "Third columnlinks correct");

open my $f, '>', $params;
print $f $column_links[3];
close $f;
is(lib38_drill_columnlinks($repname, $USER, $org), $column_links[3], "Fourth columnlinks correct");

# Add dept, should modify @CDENUM, @CDENAM, and @CDETYP
$RP{dept} = 1;
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 1, "Second header matched");

# Add ibex, should modify header (@HD)
$RP{ibex} = 1;
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 2, "Third header matched");

# Set opts position 147 to 'N', set reportname to 'rep28', should modify header.
substr($opts,147,1) = 'N';
$DB->execute('UPDATE org SET opts=? WHERE site=?', $opts, $SITE);
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 3, "Fourth header matched");

# Set opts position 147 to 'Y', set reportname to 'rep28', should modify header
substr($opts,147,1) = 'Y';
$repname = "rep28";
$DB->execute('UPDATE org SET opts=? WHERE site=?', $opts, $SITE);
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 4, "Fifth header matched");

# Reset repname, should not modify header
$repname = "Testlib38";
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 5, "Sixth header matched");

# Delete $RP{losmins} and $RP{gtime}, should modify header with $RP{los}
delete $RP{losmins};
delete $RP{gtime};
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 6, "Seventh header matched");

# Hide ibex
$flag = "N";
$IBEXGRID->_temp_unhide_ibex();
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 7, "Eighth header matched");

$IBEXGRID->_temp_unhide_ibex(1);
$flag = "Y";
# Empty extra header
@EXTRA_HEAD = ("");
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 8, "Ninth header matched");

# Single-item extra header
@EXTRA_HEAD = ("1");
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 9, "Tenth header matched");

# Double-item extra header
@EXTRA_HEAD = ("1","2");
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
test_header($IBEXGRID, 10, "Eleventh header matched");

my $offset = 11;
# Start adding items to the legend/header
foreach my $newpart (qw(user doctor resident drextender primarynurse extender chargenurse triagenurse regperson
    firstdoctor facilitycoder profeecoder admdoc attdoc refdoc)) {
	$RP{$newpart} = 1;
	test_legend($LEGEND, ($offset - 11), "Legend matched");
	$LEGEND = "";
	lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
	test_header($IBEXGRID, $offset, "Header matched");
	$offset++;
}

# Start testing lib38_drill_output
my %DRS = ();
my $LC = 1;
our %DD;

# Tests: Switch flag, switch $LC.
lib38_drill_output ( \%RP, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 0, "Drill output 1 matches");
$IBEXGRID = IBEX::GRID->new();

$flag = "N";
lib38_drill_output ( \%RP, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 1, "Drill output 2 matches");

unlink $params;

$IBEXGRID = IBEX::GRID->new();
$RP{'ibex'} = 1;
$RP{'bookmark'} = 1;
$DD{'ibex'} = $IBEX;
$DRS{'autoscroll'} = 'Y';
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 2, "Drill output 3 matches");

$IBEXGRID = IBEX::GRID->new();
$RP{'bookmark'} = $DD{'ibex'};
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 3, "Drill output 4 matches");
delete $RP{'bookmark'};

$IBEXGRID = IBEX::GRID->new();
$RP{'gtime'} = $RP{'losmins'} = $RP{'los'} = 1;
$DD{'dname'} = $DD{'losmins'} = $DD{'gtime'} = $org->{'staylong'} + 100;
foreach(keys %RP) {
  if ($RP{$_} =~ /\S/ && !exists $DD{$_}) {
    if ($_ eq 'dob') {
      $DD{$_} = '<div>' . $_ . '</div>';
    } elsif ($_ eq 'acuity') {
      $DD{$_} = '<' . $_;
    } else {
      $DD{$_} = $_;
    }
  }
}
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 4, "Drill output 5 matches");

$IBEXGRID = IBEX::GRID->new();
$DD{'dname'} = $DD{'losmins'} = $DD{'gtime'} = $org->{'staymed'} + 1;
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 5, "Drill output 6 matches");

$IBEXGRID = IBEX::GRID->new();
$DD{'dname'} = $DD{'losmins'} = $DD{'gtime'} = 1;
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 6, "Drill output 7 matches");

$IBEXGRID = IBEX::GRID->new();
delete $RP{'lname'};
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 7, "Drill output 8 matches");

$IBEXGRID = IBEX::GRID->new();
delete $RP{'fname'};
$RP{'lname'} = 1;
lib38_drill_header ( \%RP, $SITE, \$LEGEND, \@CDENUM, \@CDENAM, \@CDETYP, $flag, \@EXTRA_HEAD, $repname);
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC );
test_output($IBEXGRID, 8, "Drill output 9 matches");

$IBEXGRID = IBEX::GRID->new();
push(@EXTRA_HEAD, 'custom_col', '');
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC, \@EXTRA_HEAD);
test_output($IBEXGRID, 9, "Drill output 10 matches");

$DD{'custom_col'} = 15340;
$IBEXGRID = IBEX::GRID->new();
push(@EXTRA_HEAD, 'custom_col');
lib38_drill_output ( \%DD, \%RP, \%DRS, \@CDENUM, \@CDENAM, \@CDETYP, $flag, $LC, \@EXTRA_HEAD);
test_output($IBEXGRID, 10, "Drill output 11 matches");

# Start testing drill_selects
my @anynames = @{$org}{'anyname1','anyname2','anyname3','anyname4',
                       'anyname5','anyname6','anyname7','anyname8'};
my @row_labels = qw(Info Status Account Staff Other);
my $i=1;
$org->{'maxdepts'} = 1;
foreach my $row_label (@row_labels) {
  if ($row_label eq 'Other') {
    delete @{$org}{'anyname1','anyname2','anyname3','anyname4',
                   'anyname5','anyname6','anyname7','anyname8'};
  }
  my $out = get_drill_selects_output();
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
lib38_drill_selects('rep08', $USER, $org);
foreach (@row_labels) {
  like($out, qr/$_ : /, 'Found expected string in drill_selects output');
}

$org->{'anyname1'} = '';
my $out = get_drill_selects_output();
unlike($out, qr/anyname1/, 'Did not find unexpected string in drill_selects output');

$org->{'maxdepts'} = 0;
my $out = get_drill_selects_output();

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

$DB->execute($org_sql, $first_opts, $staylong, $staymed, $SITE);

sub get_drill_selects_output {
  my $out = redirect_stdout();
  our $IBEXGRID = IBEX::GRID->new();
  lib38_drill_selects('rep08', $USER, $org);
  return ${$out};
}

sub get_header {
	my $IBEXGRID = shift;
	return join(",", map { $_->get_display_value() } $IBEXGRID->get_header());
}

sub test_output {
	my ($IBEXGRID, $expected_pos, $message) = @_;
	chomp(my $received_output = join("",$IBEXGRID->render_html_rows()));
	is($received_output,$drill_results[$expected_pos], $message);
}

sub test_header {
	my ($IBEXGRID, $expected_pos, $message) = @_;
	my $received_header = get_header($IBEXGRID);
	unless(ok($received_header eq $header_results[$expected_pos], $message)) {
		diag("Expected at $expected_pos: '$header_results[$expected_pos]'");
		diag("Received: '$received_header'");
	}
}

sub test_legend {
	my ($LEGEND, $expected_pos, $message) = @_;
	unless(ok($LEGEND eq $legend_results[$expected_pos], $message)) {
		diag("Expected at $expected_pos: '$legend_results[$expected_pos]'");
		diag("Received: '$LEGEND'");
	}
}
