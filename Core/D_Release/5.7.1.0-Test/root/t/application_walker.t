# This test uses WWW::Mechanize to visit most user-facing screens in PulseCheck
# and perform some basic testing, including:
#
#   1) Checking for Polar Bear errors
#   2) Checking for DTFLs
#   3) Checking for spelling errors
#   4) Checking CCOWSITE fields to make sure the site number is present
#   5) Confirming that summary and drill down numbers match in reports
#   6) Confirming the presence of a correct date range header at the top of
#      reports.
#   7) Confirming that date range header remains after applying sorts and/or
#      opening filters
#   8) Confirming that report title remains after applying sorts and/or opening
#      filters
#   9) Confirming the presence of a column legend on report drill downs
#      supporting column choices
#  10) Reporting possible links that can be broken by special characters
#  11) Confirming the presence of certain expected header bar items
#
#
#  12) COMING SOON!  Confirming the presence of expected data in reports
#
# R. Rarey 10/28/08

use strict;
use Test::More 'no_plan';
use Fcntl qw(:DEFAULT :flock);

unless (
  use_ok('IBEX::AUTH') &&
  use_ok('IBEX::DB') &&
  use_ok('IBEX::Department') &&
  use_ok('IBEX::Escape') &&
  use_ok('IBEX::OrgOptions') &&
  use_ok('IBEX::Permission') &&
  use_ok('IBEX::Time') &&
  use_ok('IBEX::Utils') &&
  use_ok('IBEX::Ward') &&
  use_ok('Data::Dumper') &&
  use_ok('DBI') &&
  use_ok('HTML::TableExtract') &&
  use_ok('Test::WWW::Mechanize') &&
  use_ok('TestMethods') &&

  require_ok('lib23.ibx') &&
  require_ok('lib34.ibx')
) {
  diag("\nCould not load required libraries. Cannot continue.");
  exit;
}

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use constant {

  # The string we are looking for when an error occurs
  ERROR           => 'An unexpected error condition occurred',
  DTFL            => 'Data write failed',
  PARAMETER_FAULT => 'Parameter fault',

  # Special characters grouped to try to break regexes. These will be used to
  # fill out forms when checking for DTFLs
  SPECIAL => 'AB#$~!)@#>$%^*](-_+[[}]\'";:<<.?/\\|[=`',
  FILLER  => 'A543898AVKAJASD7543KJBNADF8A7594835ASM',

  # Maximum number of word lookups per page. Trying to keep from spending an
  # inordinate amount of time doing lookups. Since looked up words are saved,
  # eventually all words on a page will be handled
  MAX_LOOKUPS => 15,

  # User type constants
  ADMIN  => 'A',
  DOCTOR => 'D',
  NURSE  => 'N',
  ASSOC  => 'S',

  # Dictionary file
  DICTIONARY => 'application_walker.dic',

  # Query string for report drill down checkboxes, used to generate a legend
  DRILL_DOWN_CHECKBOXES => 'doctorrp=on&fnamerp=on&genderrp=onlnamerp=on',
};

use constant {
  FILL_MATCH  => substr(SPECIAL, 0, 5),
  FILL_STRING => SPECIAL . FILLER,
};

use constant ROLE_NAMES => {
  ADMIN()  => '"Administrator"',
  DOCTOR() => '"Doctor"',
  NURSE()  => '"Nurse"',
  ASSOC()  => '"Associate"',
};

# URLs used to look up words, and the regex that the content must match in
# order to determine that a word is real
use constant SEARCH_OPTIONS => [
  [ 'dictionary.reference.com/browse/',              qr/<span class="speaker"/ ],
  [ 'www.drugs.com/search.php?searchterm=',          qr/Search results\. Page 1 of about [1-9]\d* results/ ],
  [ 'www.medical-dictionary.thefreedictionary.com/', qr/Cite \/ Link/ ],
];

# Debug flag. Debug on = write log file of actions
my $debug = 1;

# Site and login information
my $site     = 255;
my $username = 'RR';
my $password = '1';

# Reports are checked at site 1 since site 255 lacks the requisite data
my $report_site          = 1;
my $report_site_username = 'RPR';
my $report_site_password = 'RPR';

# idx and grp table information may need to be copied from some other site into
# the test site. Specify that site number here
my $copy_from_site = 1;

my $url_prefix = "http://localhost";

# Some reports don't show a date range, and that's fine. List partial URL
# matches for those screens here so they are not reported as errors.
our @ignore_date_range = (
  'ignore_date=Y',
  'rep=repvisitlevelaudit',    # TODO: These are currently
  'repsel=d&dr=D',             # ignored because the date
  'repsel=i&dr=S',             # range is changed internally.
  'repsel=n&dr=N',             # Modify tests appropriately.
  'repsel=wvs',                #
  'group=M&filterage=less',
  'repsel=f&',
  'adtimeday=',
  'adhour=',
  'admonth=',
);

# Hash of report drill down URLs and how much they are allowed to vary from
# the numbers reported on summary screens. (+/- value of hash entry.)
our %drill_down_tolerance = (
  '&rep=repmeds' => 35,
  '&repsel=g'    => 750,
);

# List of screens that that should only have forms submitted a certain number
# of times, lest awful things happen.
our %form_submit_counts = (
  'ibex1v'                 => 0, # A special case for submits where Mechanize cannot pretend
                                 # to be a user
  'ibex6p'                 => 0, # Do not want to mess with PIE config
  'ibex6i'                 => 0, # Do not want to mess with PIE config
  'ibex3h'                 => 0, # Playing with outbound interface queues will take forever
  'ibex4b'                 => 1, # Submitting 4b will cause a rewrite of 4c (probably creating
                                 # new links), so this will go on and on forever
  'ibex2t'                 => 6, # This will add to the screen and make the script run on
  'ibex2u'                 => 6, # forever
  'ibex4u'                 => 3, # There can be a lot to do here, and we don't need to do it
  'ibex6u'                 => 3, # over and over again
  'ibex58'                 => 3, #
  'ibex59'                 => 3, #
  'rep08'                  => 0, # This sometimes causes an infinite loop, because of an
                                 # undetermined bug
  'ibex2h'                 => 0, # External links can break when the URL is maxed out and the
                                 # "New Window" option is checked. Hopefully we will address
                                 # this in 4.3.
  'ibex07'                 => 0, # This page now uses too much JavaScript. Since WWW::Mechanize
                                 # does not handle JS, it's returning false positives.
  'ibex4w'                 => 0, # Same as ibex07
  'ibex5n'                 => 0, # No faxing
  'rep56'                  => 0, # Patient doesn't have a med (meds get deleted from test site)
  'document=rx&doc=rx'     => 0, # Same as ibex07
  'document=scan&doc=scan' => 0, # Same as 1v
);

# Screens with URLs that contain anything from this list will not be spell
# checked. For the most part, these screens are skipped because checking them
# will take forever
our @no_spell_check = (
  'document=inst&doc=inst',
  'aorm=R',
  'ibex37.mpex',
  'ibex85',
  'ibex93',
  'rep',
  'ibex2h',
  'ibex64',
  'ibex4u',
  'ibex29',
  'ibex6u',
  'ibex6y',
  'ibex5l',
  'ibex51.ibx?t=i&mx=80&ajax',
  'ibex4a.ibx?w=',
  'ibex4c',
  'n=17&H=INSTRUCTIONS&0=',
  'mode=fax&search=',
);

# Screens with URLs that contain anything from this list will not be checked
# for an error when accessed with an ibex number from a different site
our @no_other_site_check = (
  'ibex1o',
  'ibex33',
  'ibex37',
  'ibex6g',
  'ibex70',
  'rep17',
  'rep45',
  'display=vues',
);

# Screens with URLs that contain anything from this list will not be checked
# for edit checks
our @no_edit_check_check = (
  'ibex6g',

  # Currently Application Walker is attempting to readmit a patient who was
  # discharged > 24 hours ago, which results in an edit check.
  'ibex2a',
);

# Screens with URLs that contain anything from this list will be totally
# skipped by application walker.
our @no_check = (
  'ibex5n',
  '&n=210&M=',
  'rep56',
  'site0',
  'site10',
  'site11',
  'site12',
  'site13',
);

# Screens with URLs that contain anything from this list will not be checked
# for links that may be broken by special characters.
our @no_bad_links_check = (
  'ibex35',
);

# Screens with URLs that contain anything from this list will not be checked
# for summary/drill down number consistency
our @skip_reports = (
  'rep17',
  'rep18',
  'repaddendum',
  'rep=drextenderlos',
  'rep=doctorlos',
  'rep=residentlos',
  'rep61',
  'repsel=um&',
);

# Regular expression that matches report header titles
our $header_re = qr/(Cases|Total|Patients|Count|Numerator)/i;

##############################################################################
#                                                                            #
# T H A T ' S  I T  F O R  S E T U P.  S C R I P T   S T A R T S   B E L O W #
#                                                                            #
##############################################################################
my $db = IBEX::DB->allocate();

$IBEX::AUTH::USER_SITE = $report_site;

# Set up a lock file so other instances of application walker do not step
# on this one.
diag("");
my $lock_file = $0;
$lock_file =~ s/\..+$/.lock/;
open my $lock, '>>', $lock_file;
unless(flock($lock, LOCK_EX | LOCK_NB)) {
  diag("$0 is already running. Cannot continue.");
  exit;
}

our (@created_files, @deletes, %burns) = ();

my $ORG = get_site($site);
unless ($ORG->{'site'}) {
  diag("Could not find/create site $site for testing. Cannot continue.");
  exit;
}

my $timestamp = IBEX::Time::timestamp();
my $logdate = substr($timestamp, 0, 8);

# Activate test site in case it is inactive
set_field('org', "site=$site", 'status', 'A');
$ORG->{'opts'} .= 'MYYANYANYYYYYYNYYX' if length($ORG->{'opts'}) == 237; # Extend if old string
set_options($ORG->{'opts'}, $site);

# Change some site settings to prevent logout/user inactivation,
# and use new results/orders stuff.
my %settings = (
  'loginto' => 240,
  'expdays' => 365,
  'timeout' => 240,
  'ldapserver' => '',
  'ldapport'   => '',
  'gotord'     => 'S',
  'gotrad'     => 'S',
  'gotfax'     => 'N',
  'orderentry' => 'NYYNNZZZZZZZZZZZZZZZZZZZZ',
);

foreach my $setting (keys %settings) {
  set_field('org', "site=$site", $setting, $settings{$setting});
}

# Add database table information to our test site if necessary
if ($db->select_row("SELECT count(*) AS cnt FROM idx WHERE site=$site")->{'cnt'} < 1000 && $site != $copy_from_site) {
  $db->execute("DELETE FROM idx WHERE site=$site");
  $db->execute("INSERT INTO idx (type,site,id,status,name,misc,misc2,misc3) SELECT type,$site as site,id,status,name,misc,misc2,misc3 FROM idx WHERE site=$copy_from_site");
}
if ($db->select_row("SELECT count(*) AS cnt FROM grp WHERE site=$site")->{'cnt'} < 1000 && $site != $copy_from_site) {
  $db->execute("DELETE FROM grp WHERE site=$site");
  $db->execute("INSERT INTO grp (num,type,code,svctype,site,name,face,cpt,route,dose,unit) SELECT num,type,code,svctype,$site as site,name,face,cpt,route,dose,unit FROM grp WHERE site=$copy_from_site");
}

push(@deletes,
  {'table' => 'idx', 'site' => $site},
  {'table' => 'grp', 'site' => $site},
);

# Get all user information for the test user. Will need this to restore
# information later after the script has destroyed it (on purpose)
my $DRS          = get_user($site, $username, $password);
my $ROOT         = $ORG->{'root'};
my $TEST_DIR     = $ROOT . '\\root\\t\\';
my $VALURL       = $ROOT . '\\inc\\' . $site . '\\valurl.txt';
my $RANGES       = $ROOT . '\\inc\\' . $site . '\\vs.txt';
my $FLOWSHEET    = $ROOT . '\\inc\\' . $site . '\\flow.txt';
my $VALURLBACKUP = $VALURL . '.bak';

push(@deletes,
  {'table' => 'grt', 'site' => $site, 'usradd' => $DRS->{'num'}},
  {'table' => 'mal', 'rec' => $DRS->{'num'}},
);

# Core Measures report
my @core_measures = map { $ROOT . "\\inc\\1\\rep49$_.grps" } (qw(acutemi chf pneumonia));
push(@created_files, @core_measures);

# Clear common instruction entries
push(@created_files, $ROOT . 'inc\\' . $site . '\\' . $DRS->{'num'} . '.inst');

# Various WWW::Mechanize objects used for this test.
# Mechanize for main searching in test site. Don't keep much history
my $mech = Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 5);

# Mechanize for word lookups. Don't keep any history.
my $mech2 = Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 0);

# Mechanize for running reports on the reports site, and check for errors
# when loading patients from other sites. Don't keep much history, but allow
# for longer report load times.
my $mech3 = Test::WWW::Mechanize->new(autocheck => 1, stack_depth => 5, timeout => 900);

# Only check reports on Sundays after 9 AM (should be once/week)
my (undef, undef, $hour, undef, undef, undef, $wday) = localtime();
my $check_reports = ($wday == 0 && $hour > 9) ? 1 : 0;

my ($IBEX, @progs, $check_spelling);

# If arguments were provided, use them as a list of programs to check and
# attempt to determine an ibex number and reports check flag based on
# arguments.
if (@ARGV) {
  if (lc($ARGV[0]) eq 'spellcheck') {
    my $word;
    $check_spelling = 1;
    diag("Checking spelling! Enter '.' to end spell checking.");
    my $fmt = '%-' . length((sort { length($b->[0]) <=> length($a->[0]) } @{SEARCH_OPTIONS()})[0]->[0]) . "s: %s\n";
    while (1) {
      print "\nCheck: ";
      chomp(my $word = <STDIN>);
      $word =~ s/^\s+//;
      $word =~ s/\s+$//;
      next unless $word =~ /\S/;
      exit if $word eq '.';
      my @responses = lookup($word, 1);
      foreach(@responses) {
        printf($fmt, $_->{'site'}, ($_->{'word'} ? 'YES' : 'NO')), "\n";
      }
    }
    exit;
  } else {
    foreach (@ARGV) {
      my @parts = split(/[\\\/]+/, $_);
      my $file = $parts[-1];
      if ($file !~ /\.(?:ibx|mpex)/ || $file =~ /lib\d+\./) {
        next;
      }
      my $ibex = patient_specific_url($_);
      if ($ibex) {
        $IBEX = $ibex;
        my $add_file = $file;
        $add_file =~ s/\..+$//;
        push(@no_edit_check_check, $add_file);
      } elsif ($file =~ /rep\d+\./) {
        $check_reports = 1;
      }
      push(@progs, $file);
    }
    diag("Testing specific screens: ", join(', ', @progs));
  }
}

my $REPORT_ORG = get_site($report_site);
my $REPORT_DRS;
if ($REPORT_ORG->{'site'}) {
  $REPORT_DRS = get_user($report_site, $report_site_username, $report_site_password);
} else {
  diag("Could not find/create site $report_site for reports checking. Reports will not be checked.");
  $check_reports = 0;
}

# Set up the dictionary - check out the latest from VSS
our %dictionary;
our $dfile = $TEST_DIR . DICTIONARY;
#vss_checkout($dfile);
#vss_checkin($dfile);
open my $d, '<', $dfile;
while (<$d>) {
  chomp;
  next unless /[a-z]/i;
  $dictionary{ lc($_) } = { 'web' => 1 };
}
close $d;

# Add displayed patient, caregiver, and code set information to the dictionary
add_to_dictionary('pat', 'lname', 'fname', 'mname', 'suffix', 'complaint', 'diagnosis', 'medrec', 'acctnum', 'person');
add_to_dictionary('drs', 'init',  'first', 'last');
add_to_dictionary('idx', 'name');
add_to_dictionary('svc', 'name');
add_to_dictionary('bed', 'dept', 'ward', 'bed');

# Log in to the report site
unless(login_to_site($report_site, $report_site_username, $report_site_password, $mech3)) {
  $check_reports = 0;
}

# If checking reports, remove old dump files
my ($dbi_db, $current_compatibility_level);
if ($check_reports) {
  opendir(TEST, $TEST_DIR);
  my @dump_files = grep { /^application_walker_\d+\..*\.html$/ } readdir(TEST);
  closedir(TEST);

  unlink($TEST_DIR . $_) foreach (@dump_files);

  # Set compatibility level to 90 (SQL Sever 2005), save current level to restore later.
  $dbi_db = DBI->connect('dbi:ODBC:ibex', undef, undef, { PrintError => 0 });
  ($current_compatibility_level) = $dbi_db->selectrow_array("SELECT compatibility_level FROM master.sys.databases WHERE name='ibex'");
  $dbi_db->do("EXEC sp_dbcmptlevel 'ibex', 90");
}

# Try to find a pat or hst patient with a chart file
my (@pat_list, $pat_site, $chart, $from_table, @chart_lines, $PAT);
push(@pat_list, {'ibex' => $IBEX, 'site' => $site, 'table' => 'pat'}) if ($IBEX =~ /\S/);
foreach my $table ('pat','hst') {
  while (my $res = $db->select_rows("SELECT TOP 20 ibex,site FROM $table WHERE ibex BETWEEN '$ORG->{firstnct}' AND '$timestamp' AND site>0 ORDER by site,ibex DESC")) {
    $res->{'table'} = $table;
    push(@pat_list, $res);
  }
}
foreach(@pat_list) {
  my $table = $_->{'table'};
  my $res = $db->select_row("SELECT * FROM $table WHERE ibex=? AND site=?", $_->{'ibex'}, $_->{'site'});
  my $EMR = IBEX::EMR->new($_->{'site'}, $_->{'ibex'});
  $chart = $EMR->{'emr_file'};
  if (-e $chart && $res->{'ibex'} =~ /\S/) {
    $IBEX = $res->{'ibex'};
    @chart_lines = get_chart($chart);
    $PAT = $res;
    $from_table = $table;
    $pat_site = $res->{'site'};
    last;
  }
}

# Can't test without an ibex number
if ($IBEX !~ /\S/ || $from_table !~ /\S/) {
  diag("Could not find test patient. Cannot continue testing!");
  exit;
}

# If this patient is not from our test site, create a copy of them for testing
if ($PAT->{'site'} != $site) {
  $PAT->{'ibex'} = $IBEX = $timestamp;
  $PAT->{'site'} = $site;
  @{$PAT}{'acctnum','person','medrec'} = ('', '', '');

  if (table_insert($from_table, $PAT)) {
    push(@deletes, {'table' => $from_table, 'ibex' => $IBEX, 'site' => $site});
    push(@deletes, {'table' => 'alg',       'site' => $site, 'ibex' => $IBEX});
  }

  my $EMR = IBEX::EMR->new($site, $timestamp, { 'for_writing' => 1 });
  my $chart_file = $EMR->{'emr_file'};
  my $chart_dir = $chart_file;
  $chart_dir =~ s/\W+\d{14}\.txt$//;

  IBEX::Utils::create_directory($chart_dir);

  open my $f, '>', $chart_file;
  print $f @chart_lines;
  close $f;
  push(@created_files, $chart_file);
}

# Static list of screens to check (with provided parameters)
unless (@ARGV) {
  @progs = (
    "bb01.ibx?t=L",                                                                                                                       "bb03.ibx",
    "bb05.ibx",                                                                                                                           "bb07.ibx",
    "ibex03.ibx",                                                                                                                         "ibex05.mpex",
    "ibex07.ibx?p=$IBEX",                                                                                                                 "ibex11.ibx?p=$IBEX",
    "ibex13.ibx?p=$IBEX",                                                                                                                 "ibex1a.ibx?p=$IBEX",
    "ibex1e.ibx?p=&f=rx&ajax=1&rxsearch=A",                                                                                               "ibex1k.ibx?p=$IBEX",
    "ibex1m.ibx?p=$IBEX&w=d",                                                                                                             "ibex1m.ibx?p=$IBEX&w=q&e=y",
    "ibex1o.mpex?mode=complaint&search=A",                                                                                                "ibex1o.mpex?mode=fax&search=A",
    "ibex1o.mpex?mode=discretedata&search=A",                                                                                             "ibex1o.mpex?mode=pathway&search=A",
    "ibex1o.mpex?mode=service_code&search=A",                                                                                             "ibex1o.mpex?mode=service_name&search=A",
    "ibex1o.mpex?mode=complaint&search=]",                                                                                                "ibex1o.mpex?mode=fax&search=]",
    "ibex1o.mpex?mode=discretedata&search=]",                                                                                             "ibex1o.mpex?mode=pathway&search=]",
    "ibex1o.mpex?mode=service_code&search=]",                                                                                             "ibex1o.mpex?mode=service_name&search=]",
    "ibex1o.mpex?mode=patbar&p=$IBEX",                                                                                                    "ibex1o.mpex?mode=header&p=$IBEX",
    "ibex1s.ibx?aorm=A&p=$IBEX",                                                                                                          "ibex1s.ibx?aorm=M&p=$IBEX",
    "ibex1s.ibx?aorm=R&p=$IBEX",                                                                                                          "ibex1v.ibx?p=$IBEX",
    "ibex22.ibx?fsp=VSUM&p=$IBEX",                                                                                                        "ibex25.ibx?n=$DRS->{num}",
    "ibex27.mpex",                                                                                                                        "ibex2c.ibx",
    "ibex2c.ibx?ci=1",                                                                                                                    "ibex2q.mpex?popup=1&p=$IBEX",
    "ibex2s.ibx",                                                                                                                         "ibex2z.ibx?f=pfd",
    "ibex33.ibx?p=$IBEX",                                                                                                                 "ibex34.ibx",
    "ibex35.ibx",                                                                                                                         "ibex35.ibx?ms=1",
    "ibex37.mpex?dis=results&display=1&ibex=$IBEX",                                                                                       "ibex37.mpex?document=1&doc=ord&ibex=$IBEX",
    "ibex37.mpex?ibex=$IBEX&document=chart&doc=chart",                                                                                    "ibex37.mpex?ibex=$IBEX&document=rn&doc=rn",
    "ibex37.mpex?ibex=$IBEX&document=adm&doc=adm",                                                                                        "ibex37.mpex?ibex=$IBEX&document=alg&doc=alg",
    "ibex37.mpex?ibex=$IBEX&document=curmeds&doc=curmeds",                                                                                "ibex37.mpex?ibex=$IBEX&document=chrgs&doc=chrgs",
    "ibex37.mpex?ibex=$IBEX&document=cpt&doc=cpt",                                                                                        "ibex37.mpex?ibex=$IBEX&document=final&doc=final",
    "ibex37.mpex?ibex=$IBEX&document=as&doc=as",                                                                                          "ibex37.mpex?ibex=$IBEX&document=forms&doc=forms",
    "ibex37.mpex?ibex=$IBEX&document=greet&doc=greet",                                                                                    "ibex37.mpex?ibex=$IBEX&document=callin&doc=calling",
    "ibex37.mpex?ibex=$IBEX&document=scan&doc=scan",                                                                                      "ibex37.mpex?ibex=$IBEX&document=inst&doc=inst",
    "ibex37.mpex?ibex=$IBEX&document=lab&doc=lab",                                                                                        "ibex37.mpex?ibex=$IBEX&document=medrec&doc=medrec",
    "ibex37.mpex?ibex=$IBEX&document=medord&doc=medord",                                                                                  "ibex37.mpex?ibex=$IBEX&document=task&doc=task",
    "ibex37.mpex?ibex=$IBEX&document=nn&doc=nn",                                                                                          "ibex37.mpex?ibex=$IBEX&document=ord&doc=ord",
    "ibex37.mpex?ibex=$IBEX&document=change&doc=change",                                                                                  "ibex37.mpex?ibex=$IBEX&document=dsign&doc=dsign",
    "ibex37.mpex?ibex=$IBEX&document=comments&doc=comment",                                                                               "ibex37.mpex?ibex=$IBEX&document=cor&doc=cor",
    "ibex37.mpex?ibex=$IBEX&document=rx&doc=rx",                                                                                          "ibex37.mpex?ibex=$IBEX&document=24hour&doc=24hour",
    "ibex37.mpex?ibex=$IBEX&document=readmit2&doc=readmit2",                                                                              "ibex37.mpex?ibex=$IBEX&document=readmit&doc=readmit",
    "ibex37.mpex?ibex=$IBEX&document=xray&doc=xray",                                                                                      "ibex37.mpex?ibex=$IBEX&display=nurse&dis=nurse",
    "ibex37.mpex?ibex=$IBEX&display=vsum&dis=vsum",                                                                                       "ibex37.mpex?ibex=$IBEX&display=results&dis=results",
    "ibex37.mpex?ibex=$IBEX&display=visits&dis=visits",                                                                                   "ibex37.mpex?ibex=$IBEX&display=visitl&dis=visitl",
    "ibex37.mpex?ibex=$IBEX&display=vues&dis=vues",                                                                                       "ibex37.mpex?ibex=$IBEX&chart=1",
    "ibex37.mpex?ibex=$IBEX&mainrep01.ibx=1",                                                                                             "ibex37.mpex?ibex=$IBEX&reports=1",
    "ibex37.mpex?ibex=$IBEX&census=1",                                                                                                    "ibex37.mpex?ibex=$IBEX&ambc=1",
    "ibex37.mpex?ibex=$IBEX&login=1",                                                                                                     "ibex37.mpex?ibex=$IBEX&greet=1",
    "ibex37.mpex?ibex=$IBEX&msgwaiting=1",                                                                                                "ibex37.mpex?ibex=$IBEX&recap=1",
    "ibex37.mpex?ibex=$IBEX&reportsrisk=1",                                                                                               "ibex3a.ibx",
    "ibex3h.ibx?chg=y",                                                                                                                   "ibex3u.ibx",
    "ibex44.ibx?p=$IBEX",                                                                                                                 "ibex46.ibx",
    'ibex4a.ibx?w=w&x=&n=1030',                                                                                                           'ibex4a.ibx?w=y&x=&n=1030',
    'ibex4a.ibx?w=y&add=y&x=&n=1030',                                                                                                     'ibex4a.ibx?w=x&x=&n=1030',
    'ibex4a.ibx?nf=1&w=sd',                                                                                                               "ibex4b.mpex?w=w&p=$IBEX",
    "ibex4b.mpex?w=A&p=$IBEX",                                                                                                            "ibex4b.mpex?w=a&p=$IBEX",
    "ibex4b.mpex?w=D&p=$IBEX",                                                                                                            "ibex4b.mpex?w=P&p=$IBEX",
    "ibex4d.ibx?p=$IBEX",                                                                                                                 "ibex4f.ibx?p=$IBEX",
    "ibex4h.mpex?w=pp&n=-1&p=$IBEX",                                                                                                      "ibex4p.ibx?p=$IBEX",
    "ibex51.ibx?t=i&mx=80&ajax=A",                                                                                                        "ibex57.ibx?adv=y",
    "ibex5a.mpex?w=m&m=u&p=$IBEX",                                                                                                        "ibex5a.mpex?w=m&m=k&p=$IBEX",
    "ibex5a.mpex?w=m&m=v&p=$IBEX",                                                                                                        "ibex5a.mpex?w=m&m=m&p=$IBEX",
    "ibex5a.mpex?p=$IBEX&w=sd",                                                                                                           "ibex5b.mpex?p=$IBEX&w=S&v=",
    "ibex5b.mpex?w=c&form=full&p=$IBEX",                                                                                                  "ibex5b.mpex?w=f&form=full&p=$IBEX",
    "ibex5b.mpex?p=$IBEX&w=x",                                                                                                            "ibex5l.ibx?p=$IBEX",
    "ibex5r.ibx?p=$IBEX",                                                                                                                 "ibex5x.ibx?p=$IBEX",
    "ibex60.ibx",                                                                                                                         "ibex62.ibx",
    "ibex6a.ibx?p=$IBEX",                                                                                                                 "ibex6c.ibx",
    "ibex6d.ibx?p=$IBEX",                                                                                                                 "ibex6g.ibx?p=$IBEX",
    "ibex6i.ibx",                                                                                                                         "ibex6p.ibx?s=m&ft=0&f=adt&d=1.xml&rt=map",
    "ibex6i.ibx?s=m&ft=0&f=adt&d=1.xml&rt=ack",                                                                                           "ibex6i.ibx?s=o&ft=0&f=adt&d=1.xml",
    "ibex6r.ibx?p=$IBEX",                                                                                                                 "ibex6v.ibx?p=$IBEX",
    "ibex6x.ibx",                                                                                                                         "ibex70.mpex?f=c&p=$IBEX",
    "ibex70.mpex?f=d&n2=2&p=$IBEX",                                                                                                       "ibex70.mpex?f=d&p=$IBEX",
    "ibex70.mpex?f=t&p=$IBEX",                                                                                                            "ibex73.ibx?rx=+Long+List+&p=$IBEX",
    "ibex76.ibx?p=$IBEX",                                                                                                                 "ibex76.ibx?t=l&p=$IBEX",
    "ibex83.ibx?p=$IBEX",                                                                                                                 "ibex85.ibx",
    "ibex90.ibx?f=c",                                                                                                                     "ibex91.ibx?p=$IBEX",
    "ibex93.ibx",                                                                                                                         "ibex93.ibx?p=$IBEX",
    "index.mpex",                                                                                                                         "rep01.ibx",
    "rep02.ibx?bm=Y&sort1=lname&lnamerp=Y&fnamerp=Y&genderrp=Y&complaintrp=Y&diagnosisrp=Y&losrp=Y&doctorrp=Y&primarynurserp=Y&ibexrp=Y", "rep03.ibx",
    "rep08.ibx",                                                                                                                          "rep17.ibx?p=$IBEX",
    "rep36.ibx",                                                                                                                          "rep45.ibx?p=$IBEX",
    "ibex55.ibx?window=q",                                                                                                                "rep42.ibx?f=ibex1d&k=1",
    "ibex1x.ibx?p=$IBEX&l=1&pg=1&m=i&pu=y",                                                                                               "ibex4y.ibx?f=n&att=Y&ref=Y&adm=Y",
    "ibex54.ibx?t=j",                                                                                                                     "ibex5z.ibx?impexp=y",
    "ibex1u.ibx?l=1&c=1&d=1",                                                                                                             'ibex17.ibx?t=A',
  );
} else {
  s/\$\$IBEX\$\$/$IBEX/g foreach (@progs);
}

our (%checked, %checked_columns, %reported_in_page, %submit_counts, $role, $bugs, $investigate, %urls) = ();
our $ignore_date_range_regex = non_capturing_regex(@ignore_date_range);
our $tolerance_regex         = capturing_regex(keys(%drill_down_tolerance));
our $form_submit_regex       = capturing_regex(keys(%form_submit_counts));

# Make a backup of the current valurl.txt file to restore later.
rename($VALURL, $VALURLBACKUP);
push(@created_files, $VALURL);

# Make sure a vs.txt file exists
unless (-e $RANGES) {
  open my $f, '>', $RANGES;
  while (<DATA>) {
    print $f $_;
  }
  close $f;
  push(@created_files, $RANGES);
}


# Make sure a flow.txt file exists
unless (-e $FLOWSHEET) {
  open my $f, '>', $FLOWSHEET;
  print $f "Vital Signs|BP|Pulse|Resp|Temp|Pain


|temporary

Intake|Prehospital|PO|IV|Blood|NGT/OGT|Tube Feedings|Other|Misc

Trauma|Rhythm|GCS|Pupils|Pulses R|Pulses L|Cap Refill|ETCO2|Assessment Changed?|Pain Score

Medication|Name |Amount|Route|IV site|Name|Amount|Route|IV site
Output|Urine|NGT|Emesis|Diarrhea|Chest Tube |Drain
Respiratory|Peak flow |Airway Patent|Right Lung Sound|Left Lung Sound|Pulse Ox|Oxygen Amount|Nebulizer Medication

IV fluids|Site|Fluid|Rate
Pain|Location|Quality|Intervention|Post Intervention
";
  close $f;
  push(@created_files, $FLOWSHEET);
}

foreach my $cm (@core_measures) {
  rename($cm, $cm . '.bak');
}

my $LOG;
if ($debug) {
  open $LOG, '>', $TEST_DIR . 'application_walker_' . IBEX::Time::timestamp() . '.log';
  select $LOG;
  $| = 1;
}

# Run half of the role tests at a time, to complete all role tests once per day
# If arguments were provided and the reports check flag was set, automatically
# use just the doctor role so that reports are checked. If not, just use
# the roles determined by current hour.
my @role_list;
if (@ARGV && $check_reports) {
  @role_list = (DOCTOR);
} else {
  @role_list = (($hour < 9) ? (ADMIN) : (DOCTOR));
}

foreach $role (@role_list) {

  # Set user to role, update some info so user isn't inactivated, and log in
  (%checked, %submit_counts, %reported_in_page, %checked_columns) = ();
  logit("Starting testing as role $role");
  next unless login_to_site($site, $username, $password, $mech);

  # Update handheld settings to view handheld screens without being logged out
  set_field('drs', "num=$DRS->{'num'}", 'handhome', 'hand.ibx');
  set_field('drs', "num=$DRS->{'num'}", 'palmtime', time());

  # Check screens in the list
  foreach(@progs) {
    # If screens were provided, first try to determine whether a particular
    # screen is a backend screen that requires some other page to submit to it.
    # If it is determined to be a backend screen, do not run all of these tests
    # on it.
    my $url = $url_prefix . '/' . $_;
    if (@ARGV) {
      eval { fetch($mech, $url); };
      next if $@;
      my $current_url = $mech->uri;

      logit("Started testing at $url");

      # A redirect happened - may be a backend screen. Just do simple checks.
      if ($current_url ne $url) {
        logit("Patient-specific screen provided ($url) may be a backend program. It redirected to $current_url. Checking for animals only");
        check_for_polar_bear_and_dtfl($mech, $role, "Accessing $url directly", 0);
        next;

      # No redirect - may be patient-specific, but check for certain elements to be sure.
      } elsif ($mech->content !~ /currentPatient\s+=\s+{'IBEX':'$IBEX'/i) {

        # Animal errors here mean we won't continue testing the non-patient-
        # specific URL for this page
        if (check_for_polar_bear_and_dtfl($mech, $role, "Calling $url", 0)) {
          next;
        }
        logit("Patient-specific screen provided ($url) does not appear to be patient-specific. Stripping p= parameter");
        $_ =~ s/[\?&]?p=$IBEX//;
      }

      # If we make it here, set the new URL and continue
      $url = $url_prefix . '/' . $_;
      logit("Continuing testing at $url");
    }
    check_single_page($mech, $url, 1);
  }

  # Do not perform these tests if specific test screens were provided in the
  # arguments to this script.
  unless (@ARGV) {
    # Get the Admin screen links and parameters
    check_all_links_on_page($mech, 'ibex27.mpex');

    # Get the reports screen links and parameters
    check_all_links_on_page($mech, 'rep03.ibx');

    # Get the chart admin screen links and parameters
    check_all_links_on_page($mech, 'ibex4a.ibx?&x=');

    # Check this patient's chart
    check_all_links_on_page($mech, "ibex4c.mpex?p=$IBEX&f=d");

    # Check some med services stuff
    check_all_links_on_page($mech, "ibex4w.ibx?p=$IBEX");

    # Check user information, password, and permissions
    check_single_page($mech, 'ibex17.ibx?n=' . $DRS->{'num'});
    check_single_page($mech, 'ibex25.ibx?n=' . $DRS->{'num'});
  }

  # Log out of current site
  get_page($mech, "ibex37.mpex?logout=o");

  # Restore modified patient data
  my $SQL = "UPDATE pat SET " . join(',', map { "$_='$PAT->{$_}'" } keys(%{$PAT})) . " WHERE ibex='$PAT->{ibex}' AND site=$site";
  $db->execute($SQL);
}

cleanup();
logit("Finished run");

# Add a line with the user who last modified a particular file
sub add_last_modifier {
  my $url = shift;

  if ($url =~ /((ibex|hand|bb|rep|site)\w+\.(mpex|ibx))/) {
    my $file = $1;
    diag($file . vss_last_modified($file, 1));
  }

  return;
}

# Add words from the database to the dictionary
sub add_to_dictionary {
  my ($table, @fields) = @_;

  my $sql = "SELECT " . join(',', @fields) . " FROM $table";
  while (my $res = $db->select_rows($sql)) {
    foreach (values %{$res}) {
      foreach (split(/\s+/, $_)) {
        next unless /[a-z]/i;
        next if exists $dictionary{ lc $_ };
        $dictionary{ lc $_ } = { 'db' => 1 };
      }
    }
  }

  return;
}

# Add a URL to the hash of URLs that have already been checked
sub add_url {
  my $url = shift;

  $url =~ s/^(?:https?:\/\/)?.*?\/?//;
  logit("Adding url '$url' to checked list");
  $urls{$url}++;

  return;
}

# Record the number of failures and generate dialog outputs
sub burn {
  my $msg             = shift;
  my $not_sure_if_bug = shift;

  if ($not_sure_if_bug) {
    $investigate++;
  } else {
    $bugs++;
  }

  unless(exists $burns{$msg}) {
    diag(IBEX::Time::date2str(IBEX::Time::timestamp(), undef, 1) . ': ' . $msg);
    diag("");
    $burns{$msg} = 1;
  }

  return;
}

# Build a capturing regex from a list of possible matches
sub capturing_regex {
  my @vals = @_;

  return _regex(1, @vals);
}

# Check all of the links on a page
sub check_all_links_on_page {
  my $mech = shift;
  my $url  = shift;

  return unless get_page($mech, $url, 1);

  logit("Checking all links on page at $url");
  my @links_list = $mech->followable_links();
  foreach (@links_list) {
    $_->[0] =~ s/^\///;

    # Don't follow links that go to the redirector, log out, education, the end
    # of the page, are patient-specific and contain placeholders, or have
    # already been checked. Don't follow anything in <link> tags (Stylesheets)
    if (($_->[0] !~ /(?:ibex37|logout|education|#end|\$\$IBEX\$\$)/) &&
        (!$checked{'pages'}->{ $_->[0] }) &&
        (lc $_->[3] ne 'link')) {
      logit("Checking link from $url to $_->[0]");
      check_single_page($mech, $_->[0]);
    }

    # Check to make sure links don't use the redirector
    elsif ($_->[0] =~ /ibex37/ && $_->[0] !~ /logout/) {
      burn($_->[0] . " on $url uses the redirector.");
    }
  }
}

# Check for site number in CCOW ccdata7 field
sub check_ccow {
  my ($mech, $role, $site) = @_;

  if ($mech->content =~ /ccdata7/) {
    unless (ok($mech->content =~ /<input\s+type="hidden"\s+name="ccdata7"\s+value="\s*$site\s*"\s+id="CCOWSITE">/, "Site number in CCOWSITE")) {
      burn("Site number missing in CCOW ccdata7 field on " . $mech->uri . " as role " . ROLE_NAMES->{$role});
      return 1;
    }
  }
  return 0;
}

# Make sure drill down numbers match summary numbers
sub check_drill_down_consistency {
  my ($mech, $start_url, $cases_count, $selection, $pre_sorted, $linked) = @_;

  return 1 if (grep { $start_url =~ /\Q$_/ } @skip_reports);

  my $failures = 0;
  my $content  = $mech->content();
  my $uri      = $mech->uri;
  $uri =~ s/\w+=&//g;

  my $sort_msg = "with drill down selection";
  if ($pre_sorted) {
    $sort_msg = "after sorting a column and choosing drill down selection";
  } elsif ($linked) {
    $sort_msg = "by clicking link";
  }

  my ($result_count, $guessed) = _get_result_count($content);

  if ($cases_count) {
    my $tolerance    = 0;
    my $range_string = "$cases_count";
    if ($start_url =~ /$tolerance_regex/) {
      $tolerance = int($drill_down_tolerance{$1});
      $range_string .= '+/-' . $tolerance if $tolerance;
    }

    my $matched = (($cases_count - $tolerance) <= $result_count && ($cases_count + $tolerance) >= $result_count);

    unless (ok($matched, "Summary and Drill Down numbers are within tolerances")) {
      burn(
        "Inconsistency in summary and drill down
            for  $uri
            from $start_url
            $sort_msg '$selection'.
            Expected $range_string results. Found $result_count results"
      );
      $failures++;
    }
    unless (ok(($content !~ /No (?:case|entr|record)/), "Summary and Drill Down numbers appear to match")) {
      burn(
        "Inconsistency in summary and drill down
            for  $uri
            from $start_url
            $sort_msg '$selection'.
            Expected at least $cases_count results. Found no results"
      );
      $failures++;
    }
  } else {
    unless (ok(($content =~ /No (?:case|entr|record)/), "Summary and Drill Down numbers appear to match")) {
      burn(
        "Inconsistency in summary and drill down
            for  $uri
            from $start_url
            $sort_msg '$selection'.
            Expected no results. Found $result_count results"
      );
      $failures++;
    }
  }

  # Uncomment this and fix failures during 5.3 development
  #  unless(ok(!$guessed, "Result count is displayed in drill down")) {
  #    burn("Result count not displayed in drill down
  #          for  $uri
  #          from $start_url
  #          $sort_msg '$selection',
  #          Perhaps it should be?");
  #  }

  return $failures ? 0 : 1;
}

# Look for links in a page that may be broken by special characters
sub check_for_bad_links {
  my ($mech, $role) = @_;

  my $uri = $mech->uri;
  if ((!grep { $uri =~ /\Q$_\E/ } @no_bad_links_check) &&
      (!$checked{'bad_links'}->{$uri}++) &&
      $uri =~ /((?:ibex|hand|bb|rep|site).+\.(?:mpex|ibx|pl))/) {
    logit("Checking $uri for bad links");
    my $file = $1;
    my @pound_links = (grep { $_->[0] =~ /#/ } $mech->followable_links());
    foreach (@pound_links) {
      next if ($_->[0] eq '#end');

      # If this link contains a pound followed by parameters and goes to a page
      # other than the current page, it might break.
      if ($_->[0] =~ /#.*&/ && $_->[0] !~ /\Q$file/ && $_->[0] !~ /^javascript/i) {
        diag('Link "' . $_->[1] . '" (' . $_->[0] . ") at $uri as role " . ROLE_NAMES->{$role} . " might be broken by special characters");
      }
    }
    logit("Done checking $uri for bad links");
  }
}

# Checks current screen for an edit check message and outputs the message
# content if available
sub check_for_edit_check {
  my ($mech, $msg, $expect_editcheck) = @_;

  if ($expect_editcheck) {
    logit("Checking " . $mech->uri . " for expected edit check");
    return ($mech->content =~ /Edit Check/i);
  } elsif (!grep { $mech->uri =~ /\Q$_/ } @no_edit_check_check) {
    logit("Checking " . $mech->uri . " for unexpected edit check");
    if (!$mech->content_unlike(qr/Edit Check/i, "Content lacks edit check")) {
      burn("$msg claims an edit check");
      diag("Edit check: " . get_edit_check($mech->content));
      return 1;
    }
  }

  return 0;
}

# Check if we get a parameter fault error (parrot/red penguin)
sub check_for_parameter_fault {
  my ($mech, $msg, $expect_error) = @_;

  if ($expect_error) {
    logit("Checked for expected parameter fault");
    return $mech->content =~ /ibex00\.ibx\?.+t=K/ || $mech->content =~ /${\PARAMETER_FAULT()}/;
  } elsif (!$mech->content_lacks(PARAMETER_FAULT)) {
    logit("Checking for unexpected parameter fault");
    burn("$msg got a parameter fault!");
    return 1;
  }
}

# Checks current screen for a polar bear error and a DTFL
sub check_for_polar_bear_and_dtfl {
  my ($mech, $role, $msg, $expect_error, $options) = @_;
  my $error = 0;

  if ($expect_error) {
    logit("Checking for expected polar bear/DTFL error");
    return ($mech->content =~ /${\ERROR()}/ || $mech->content =~ /ibex00\.ibx\?.+t=E/ || $mech->content =~ /${\DTFL()}/);
  } else {
    logit("Checking for unexpected polar bear/DTFL error");
    # Polar bear error if we see the ERROR string or a screen trying to do a
    # JavaScript redirect to ibex00.ibx?t=E
    if (!$mech->content_lacks(ERROR) ||
        !$mech->content_unlike(qr/ibex00\.ibx\?.+t=E/, "Content lacks JS redirect for error")) {
      burn("$msg threw a Polar Bear error as role " . ROLE_NAMES->{$role} . '!');
      $error = 1;
    }

    unless (defined $options->{'ignore_dtfl'} && $options->{'ignore_dtfl'} == 1) {
      unless ($mech->content_lacks(DTFL)) {
        burn("$msg threw a DTFL as role " . ROLE_NAMES->{$role} . '!');
        $error = 1;
      }
    } 


    add_last_modifier($msg) if $error;

    return $error;
  }
}

# If a retrieved page has a header/toolbar, check for certain expected header
# items (hospital name, user name/initials, page title)
sub check_header_items {
  my ($mech, $role) = @_;

  return unless $mech->content =~ /class="header_logo"/i;

  my ($use_org, $use_drs, $error) = ($ORG, $DRS, 0);

  if ($mech eq $mech3) {
    $use_org = $REPORT_ORG;
    $use_drs = $REPORT_DRS;
  }

  logit("Checking header items of " . $mech->uri);
  my $hospital_name = $use_org->{'name'};
  my $user_name = (substr($use_drs->{'shw'}, 20, 1) eq 'I') ? $use_drs->{'init'} : $use_drs->{'first'} . ' ' . $use_drs->{'last'};

  unless ($mech->uri =~ /ibex(?:23|00)/) {
    if (!$mech->content_like(qr/<span(?: (?:id|class)="hospital_name"){2}>[^<]*\Q$hospital_name\E[^<]*<\/span>/mi, "Hospital name ($hospital_name) is present")) {
      burn($mech->uri . " does not appear to have the hospital name in the header bar as role " . ROLE_NAMES->{$role} . '!');
      add_last_modifier($mech->uri);
      $error++;
    }
  }

  if (!$mech->content_like(qr/<span(?: (?:id|class)="page_title"){2}>.*?<\/span>/mi, "Page title is present")) {
    burn($mech->uri . " does not appear to have a page title in the header bar as role " . ROLE_NAMES->{$role} . '!');
    add_last_modifier($mech->uri);
    $error++;
  }

  unless ($mech->uri =~ /ibex(?:23|00)|index/) {
    if (!$mech->content_like(qr/<span(?: (?:id|class)="user_name"){2}>[^<]*\Q$user_name\E[^<]*<\/span>/mi, "User name ($user_name) is present")) {
      burn($mech->uri . " does not appear to have the user name in the header bar as role " . ROLE_NAMES->{$role} . '!');
      add_last_modifier($mech->uri);
      $error++;
    }
  }

  # Check to make sure the page won't time out
  if (!$mech->content_unlike(qr/refresh\(\d+\,\'\/ibex00.ibx/, "Content lacks timeout redirect to ibex00")) {
    burn($mech->uri . " appears to have a timeout redirect to ibex00");
    add_last_modifier($mech->uri);
  }

  return $error;
}

# Check for the lack of a legend on a report screen
sub check_lack_of_legend {
  my ($url, $action_message) = @_;

  return 0 if (grep { $url =~ /\Q$_/ } @skip_reports);
  logit("Verifying lack of legend at $url");
  unless ($mech3->content_unlike(qr/\W+[A-Z]{2}=[A-Z]\w+/, "Report legend is not present")) {
    burn(
      "I think report at
          $url
          SHOULD NOT have a legend$action_message,
          but it appears to"
    );
    return 1;
  }

  return 0;
}

# Check for a legend to be present on a report screen
sub check_legend {
  my ($url, $action_message) = @_;

  return 0 if (grep { $url =~ /\Q$_/ } @skip_reports);
  logit("Verifying presence of legend at $url");
  if ($mech3->content =~ /No (?:case|entr|record)/) {
    my $report_url = $mech3->uri =~ /\?/ ? $mech3->uri : $url;
    return check_lack_of_legend($report_url, " (it has no results)$action_message");
  } else {
    if (!$mech3->content_like(qr/MD=Attending/, "Report legend is present")) {
      burn(
        "I think report at
          $url
          SHOULD have a legend$action_message,
          but it doesn't appear to"
      );
      return 1;
    }
  }

  return 0;
}

# Check reports summary/drill down information
sub check_report {
  my $url = shift;

  eval { fetch($mech3, $url); };
  if ($@) {
    diag("Could not get report $url: $@");
    return;
  }

  logit("Checking report at $url");
  # If this report allows the user to select columns to display on the results
  # screen, make sure the legend shows up on the results screen
  my $content = $mech3->content();
  my $verify_legend = 1 if ($content =~ m/ NAME=['"]?\w{2,}rp['"]?/i);

  my ($vals, $checkbox_query_string) = get_report_inputs($mech3, $url);
  my %vals = %{$vals};

  logit("Got " . keys(%vals) . " report parameters to test");

  return unless %vals;

  # Run the report for a time range that provides data
  my ($end_time, $uses_new_date_format);
  my $time_field_prefix = ($url =~ /rep01/ ? 'tdthru' : 'adthru');
  my $time_field        = $time_field_prefix . '_val';
  my $time_field_dt     = $time_field_prefix . '_dt';

  # Currently if we cannot find an end time this way, the report does not
  # contain anything worth checking (filtering/sorting/links), so we will
  # just skip it.
  eval { $end_time = $mech3->value($time_field); };
  return if ($@);

  eval { my $end_dt = $mech3->value($time_field_dt); };
  $uses_new_date_format = 1 unless ($@);

  my $start_time = $end_time;

  # Run report through 11:59:59, to catch more summary/drill down differences
  $end_time =~ s/\d{6}$/115959/;

  # Create query string from all hidden inputs and submits
  my $qstring = report_query_string($mech3);

  # If this looks like it's trying to go through an Enter/Display drop down,
  # don't let it (it won't work and throws an Edit Check)
  next if $qstring =~ /document=Enter:&display=Display:/;

  $qstring =~ s/$time_field=\d{14}/$time_field=$end_time/g;
  if ($uses_new_date_format) {
    my $end_dt = get_dt($end_time);
    $qstring =~ s/$time_field_dt=[^&]+/$time_field_dt=$end_dt/g;
  }
  my $start_url = $mech3->form_number(1)->{'action'};

  # Check each radio button
  my @options = ($url =~ /rep01/ ? '' : report_options(\%vals));

  foreach my $o (@options) {
    my $this_start_time = $start_time;

    # Check each value for each radio button
    my ($rqstring, $error);
    my $content = "No Records";
    while ($content =~ /No Re(?:cords|sults)/i && $this_start_time > 20050101000000) {
      $this_start_time = get_report_start_time($this_start_time);
      $qstring =~ s/([at])dfrom_val=\d{14}/${1}dfrom_val=$this_start_time/g;
      if ($uses_new_date_format) {
        my $this_start_dt = get_dt($this_start_time);
        $qstring =~ s/([at])dfrom_dt=[^&]+/${1}dfrom_dt=$this_start_dt/g;
      }

      if ($url =~ /rep01/) {
        if ($qstring =~ /stridis/) {
          $qstring =~ s/stridis=./stridis=t/g;
        } else {
          $qstring .= '&stridis=t';
        }
      }

      $rqstring = join('&', $qstring, $o, $checkbox_query_string);
      $rqstring .= '&' . DRILL_DOWN_CHECKBOXES if $verify_legend;
      $rqstring = clean_report_url($rqstring);
      eval { fetch($mech3, $start_url . '?' . $rqstring); };
      if ($@) {
        $error = 1;
        diag("Error while attempting to determine a start time for report at $start_url?$rqstring: $@");
        last;
      }
      $content = $mech3->content();
    }

    next if $checked{'pages'}->{$rqstring}++ || $rqstring !~ /\S/ || $error;

    logit("Performing usual checks on report at $url");

    my $dd_check_url = $start_url . '?' . $rqstring;
    my $thru         = IBEX::Time::date2str($this_start_time) . '\s+(?:\-|thr(?:u|ough))\s+' . IBEX::Time::date2str($end_time);
    my $start_url    = clean_report_url($mech3->uri);

    usual_checks($mech3, $role, $report_site);

    # TODO: These errors can be reported multiple times for the same screen,
    # but that may be necessary because different inputs could trigger errors.
    # Try to come up with a way of eliminating some potential duplicates.
    if (!$mech3->content_unlike(qr/Not a valid date range/i, "Date range is valid")) {
      burn("Submitting to $start_url with $rqstring from $url claims an invalid date range");
      next;
    } elsif (check_for_edit_check($mech3, "Submitting to $start_url with $rqstring from $url")) {
      next;
    } elsif (check_for_polar_bear_and_dtfl($mech3, $role, "While checking reports, submitting to $start_url with $rqstring from $url")) {
      next;
    }

    unless ($rqstring =~ $ignore_date_range_regex) {
      if (!$mech3->content_like(qr/$thru/i, "Report results contain proper date range heading")) {
        burn("Report at $dd_check_url does not appear to have the proper date range heading");
      }
    }

    if ($verify_legend) {
      check_legend($dd_check_url);
    } else {
      my $no_legend_url = $dd_check_url;
      $no_legend_url =~ s/&?\w+rp=(?:Y|on)//g;
      eval { fetch($mech3, $no_legend_url); };
      if ($@) {
        diag("Error attempting to load report at $no_legend_url: $@");
      } else {
        check_lack_of_legend($no_legend_url);
        $mech3->back();
      }
    }

    check_report_columns($dd_check_url, $thru, $verify_legend);

    # Can't drill down without a drill down button
    unless ($content =~ /Drill Down/i) {
      logit("Report at $url does not have a drill down button. No more testing.");
      next;
    }

    # If this screen is Chart Archive or a summary screen with drill down column
    # choices, make sure the legend shows up on the results page
    my $verify_dd_legend;
    if (($content =~ /Info\s+:/i && $content =~ /Account\s+:/i) || $start_url =~ /rep02/) {
      $verify_dd_legend = 1;
    }

    my $radio_name;
    if ($content =~ /<TD CLASS="GRID"><INPUT\s+TYPE\s*=\s*RADIO\s*NAME\s*=\s*(\w+|['"][^'"]*['"])\s+VALUE/i) {
      $radio_name = clean($1);
    }

    # Can't test without radio buttons for drill downs
    next unless ($radio_name =~ /\S/);

    # Grab all of the radio button values in the table
    my @vals = ($content =~ /<TR\s+CLASS\s*=\s*['"]?data_row\d['"]?(?:\s+id="tr_\d{14}")?>\s*<TD\s+CLASS\s*=\s*['"]?GRID['"]?\s*>(?:\s*<INPUT\s+TYPE\s*=\s*['"]?RADIO['"]?.+VALUE\s*=\s*(\w+|['"][^'"]*['"]))?/gi);
    my $rad_count = @vals;

    # Grab all individual result links in the table
    my @cell_links = grep { $_ !~ /ig_s(?:fh)/ } ($content =~ /<TD\s+CLASS\s*=\s*['"]?GRID(?:\w+)?['"]?\s*[^>]+>(<A\s+HREF\s*=\s*['"]?[^'"]+['"]?[^>]*>\d+)<\/A>/gi);

    # Don't drill down on patients
    if ($radio_name ne 'ibex' && $vals[0] !~ /^\d{14}$/) {
      unshift(@vals, '');

      # Special testing for Meaningful Use Reports
      my $te = HTML::TableExtract->new(headers => [qr/^(?:Numerator|Denominator)$/]);
      $te->parse($content);
      my $table = ($te->tables())[0];

      my %matches;
      my $col = 0;
      foreach (@{ $table->{'hrow'} }) {
        if (${$_} =~ /^(Numerator|Denominator)$/) {
          $matches{$1} = $col;
        }
        $col++;
      }

      # Verify that the values in the numerator column add up to the first value
      # displayed in the denominator column, and that all of the values in the
      # denominator column are the same.
      if (keys %matches == 2) {
        my $rnum              = 1;
        my $denominator_value = ${ $table->{'grid'}->[$rnum]->[ $matches{'Denominator'} ] };
        my $numerator_sum     = 0;

        foreach (@{ $table->{'grid'} }) {
          last if ($_ eq $table->{'hrow'});
          $rnum++;
        }
        while ($table->{'grid'}->[$rnum]) {
          my ($numerator_column_value, $denominator_column_value);
          if (defined(${ $table->{'grid'}->[$rnum]->[ $matches{'Numerator'} ] })) {
            $numerator_column_value = ${ $table->{'grid'}->[$rnum]->[ $matches{'Numerator'} ] };
            $numerator_sum += $numerator_column_value;
          }
          if (defined(${ $table->{'grid'}->[$rnum]->[ $matches{'Denominator'} ] })) {
            $denominator_column_value = ${ $table->{'grid'}->[$rnum]->[ $matches{'Denominator'} ] };
            unless (is($denominator_column_value, $denominator_value, "Denominator column values are consistent")) {
              burn("Report at $dd_check_url does not appear to have consistent denominator column values");
            }
          }
          $rnum++;
        }
        unless (is($numerator_sum, $denominator_value, "Numerator sum equals denominator value")) {
          burn("Report at $dd_check_url does not appear to have correct numerator/denominator column values");
        }
      }

      # Pull apart the table looking for a "total" column
      my $te = HTML::TableExtract->new(headers => [$header_re]);
      $te->parse($content);
      my $table = ($te->tables())[0];

      # Can't do anything if we couldn't parse the table.
      unless ($table) {
        diag("Could not parse results table at $dd_check_url. Cannot verify drill down results.");
        next;
      }

      # It's possible that we need to consider multiple columns that match
      # a specific header, or column headings existing as subheadings under
      # multi-column headers. Handle that here.
      my $col = 0;
      my (@matched_cols, @cell_values, %col_names);
      foreach (@{ $table->{'hrow'} }) {
        if (${$_} =~ $header_re) {
          $col_names{$1}++;
          push(@matched_cols, $col);
        }
        $col++;
      }
      if (@matched_cols > 1 && (keys(%col_names) == 1)) {
        my $rnum = 1;
        foreach (@{ $table->{'grid'} }) {
          last if ($_ eq $table->{'hrow'});
          $rnum++;
        }
        while ($table->{'grid'}->[$rnum]) {
          my $value = 0;
          if (defined(${ $table->{'grid'}->[$rnum]->[ $matched_cols[0] ] })) {
            foreach my $c (@matched_cols) {
              $value += int(${ $table->{'grid'}->[$rnum]->[$c] });
            }
            push(@cell_values, $value);
          }
          $rnum++;
        }
      } else {
        foreach ($table->rows()) {
          last if $_->[0] !~ /^\d+$/;
          push(@cell_values, $_->[0]);
        }
      }

      # Generate the base query string for drill downs
      my $qstring = report_query_string($mech3, 1);
      my $i;

      # Loop through the "total" column's cells
      foreach my $cases_count (@cell_values) {
        $i++;

        # Skip over if there were not any results in this cell
        next unless (($cases_count =~ /^\d+$/) && ($i <= $rad_count));
        $vals[$i] = clean($vals[$i]);
        next unless $vals[$i] =~ /\S/;

        # Create the query string necessary for this specific drill down
        my $tqstring = $qstring . '&' . $radio_name . '=' . $vals[$i];

        next if $checked{'drilldowns'}->{$tqstring}++;

        # Select the appropriate form (they start at 1)
        my $form = $mech3->form_number(1);

        my $submit_to = $form->{'action'} . '?' . $tqstring;

        # Get the drill down screen and validate
        my $skip_checks = (grep { $submit_to =~ /\Q$_/ } @skip_reports);

        foreach my $sort_flag (0, 1) {
          eval {
            fetch($mech3, $dd_check_url);

            if ($sort_flag) {

              # Sort by a column before drilling down - QC-1030
              my @column_sorting_links = (grep { $_->[0] =~ /ig_s=/ } $mech3->followable_links())[0];
              fetch($mech3, $column_sorting_links[0]->[0]) if (@column_sorting_links);
            }

            my $form        = $mech3->form_number(1);
            my $radio_value = $vals[$i];
            if ($radio_value =~ /&(?:amp|quot|gt|lt|#39|#96);/i) {
              $radio_value = IBEX::Escape::html_unescape($radio_value);
            }
            $form->push_input('text', { 'name' => $radio_name, 'value' => $radio_value });
            add_url($dd_check_url . $form->action() . "&radio_name=$radio_value");
            $mech3->click('drillb');
          };
          if ($@) {
            diag("Error selecting option and/or submitting report: $@");
            next;
          }

          my $msg = $sort_flag ? " after sorting a column" : "";
          unless ($skip_checks) {
            if (check_for_polar_bear_and_dtfl($mech3, $role, "While checking reports, submitting to $submit_to from $start_url$msg")) {
              next;
            } elsif (check_for_edit_check($mech3, "Submitting to $submit_to from $start_url$msg")) {
              next;
            }

            usual_checks($mech3, $role, $report_site);
          }
          check_drill_down_consistency($mech3, $start_url, $cases_count, "$radio_name=$vals[$i]", $sort_flag);
        }

        usual_checks($mech3, $role, $report_site) unless $skip_checks;
        check_legend($submit_to) if $verify_dd_legend;
        check_report_columns($dd_check_url, $thru, $verify_dd_legend);
        if ($verify_dd_legend) {
          my $no_legend_url = $dd_check_url;
          $no_legend_url =~ s/&?\w+rp=(?:Y|on)//g;
          eval {
            fetch($mech3, $no_legend_url);
            my $form        = $mech3->form_number(1);
            my $radio_value = $vals[$i];
            if ($radio_value =~ /&(?:amp|quot|gt|lt|#39|#96);/i) {
              $radio_value = IBEX::Escape::html_unescape($radio_value);
            }
            $form->push_input('text', { 'name' => $radio_name, 'value' => $radio_value });
            my @checkbox_inputs = grep { $_->{'name'} =~ /rp$/ } ($mech->find_all_inputs(type_regex => qr/^checkbox$/));
            foreach (@checkbox_inputs) {
              $mech->untick($_->{'name'}, $_->{'menu'}->[1]->{'value'})
            }
            add_url($no_legend_url . $form->action());
            $mech3->click('drillb');
          };
          if ($@) {
            diag("Error selecting option and/or submitting report: $@");
            next;
          }
        }
      }
    }

    # Check cell links
    foreach (@cell_links) {
      my ($url, $count) = ($_ =~ /HREF\s*=\s*['"]([^'"]+)['"]>(\d+)/g);
      next unless $count;

      eval { fetch($mech3, $url); };
      if ($@) {
        diag("Error in drill down results link: $@");
        next;
      }

      if (check_for_polar_bear_and_dtfl($mech3, $role, "While checking reports, clicking on $url from $start_url")) {
        next;
      } elsif (check_for_edit_check($mech3, "Clicking on $url from $start_url")) {
        next;
      }

      usual_checks($mech3, $role, $report_site);
      check_drill_down_consistency($mech3, $start_url, $count, $count, undef, 1);
    }
  }
}

# Check for problems in report columns
sub check_report_columns {
  my ($start_url, $thru, $verify_legend) = @_;

  my $start_title;
  if ($mech3->content() =~ /<SPAN CLASS="title_info">(.+)<\/SPAN>/i) {
    $start_title = $1;
  }
  my $check_title = $start_title ? $start_title : $mech3->title;

  logit("Checking report columns from $start_url");

  # Try not to report the same errors over and over again
  if ($checked_columns{$check_title}) {
    logit("This report's columns have already been tested");
    return;
  }

  # May not be able to match date range at all.
  $thru = '.' if ($mech3->content() !~ /$thru/i);

  # Open filters
  my $filter_link = (grep { $_->[0] =~ /ig_sf=/ } $mech3->followable_links())[0];
  if (ref $filter_link eq ref []) {
    my $failed;
    eval { fetch($mech3, $filter_link->[0]); };
    if ($@) {
      diag("Error opening filters for report at $start_url: $@");
    }

    unless ($start_url =~ $ignore_date_range_regex) {
      if (!$mech3->content_like(qr/$thru/i, "Report results contain proper date range heading")) {
        burn(
          "Report at
              $start_url
              does not appear to have the proper date range heading after opening filters"
        );
        $failed++;
      }
    }
    if ($start_title =~ /\S/) {
      if (!$mech3->content_like(qr/>\s*\Q$start_title\E\s*</, "Report title remained")) {
        burn(
          "Report at
              $start_url
              changed or lost its title after opening filters"
        );
        $failed++;
      }
    }
    if (!$mech3->content_like(qr/do_filter/, "Report results filters opened properly")) {
      burn(
        "Report at
            $start_url
            does not appear properly filterable, despite filtering being available"
      );
      $failed++;
    }

    $failed += check_legend($start_url, ' after filtering') if $verify_legend;

    $checked_columns{$check_title}++ if $failed;

    # Remove filters/sorts
    $filter_link->[0] =~ s/ig_sf=\d/ig_sf=0/;
    eval { fetch($mech3, $filter_link->[0]); };
    if ($@) {
      diag("Error removing filters/sorts from $start_url: $@");
    }
  }

  # Test sorting (just click the links).
  my @sort_matches;
  my $original_sort_count = (grep { $_->[0] =~ /ig_s=/ } $mech3->followable_links());
  my @rows = ($mech3->content() =~ /<TR CLASS\s*=\s*"?data_row\d/g);

  my $sort_count;
  foreach my $offset (0 .. 3) {
    my @sorts = (grep { $_->[0] =~ /ig_s=/ } $mech3->followable_links());
    my $col_sort = $sorts[$offset];

    my ($report_col_num, $report_col_name);
    if ($col_sort->[0] =~ /ig_s=(\d+)/) {
      $report_col_num = $1;
    }
    if ($mech3->content() =~ /ig_s=$report_col_num">(.*?)<\/A>/) {
      $report_col_name = $1;
    }

    my $sort_link = $col_sort->[0];
    next unless ($report_col_num =~ /\S/ && $report_col_name =~ /\S/ && $sort_link =~ /dogrid/);
    $sort_count++;

    # If we've already sorted descending, another sort will clear the sort
    # We want to avoid that, so do the next sort here and then test the sort.
    if ($mech3->content() =~ /Sort:.+\, descending/i) {
      eval { fetch($mech3, $sort_link); };
      if ($@) {
        diag("Error resetting sort for testing at $start_url: $@");
        next;
      }
    }
    eval { fetch($mech3, $sort_link); };
    if ($@) {
      diag("Error sorting report column \"$report_col_name\" (column #$report_col_num) at $start_url: $@");
      next;
    }

    # Stop testing each column as soon as one of them fails
    my $failed;

    push(@sort_matches, $report_col_name);
    my $sort_match_string = join(" and then by ", @sort_matches);
    my $sort_description = " after applying $sort_count sort(s) by clicking column(s) " . join(' and then ', map { "'$_'" } @sort_matches);

    unless ($mech3->content_like(qr/Sort: \Q$sort_match_string/, "Sort appears to work properly")) {
      burn(
        "Report at
            $start_url
            column \"$report_col_name\" (column #$report_col_num)
            does not appear to be sorting properly
           $sort_description"
      );
      $failed++;
    }

    unless (is(@sorts, $original_sort_count, "Report column count unchanged after sorting")) {
      burn(
        "Report at
            $start_url
            appears to have changed the number of columns present
           $sort_description"
      );
      $failed++;
    }

    my @current_rows = ($mech3->content() =~ /<TR CLASS\s*=\s*"?data_row\d/g);
    unless (is(@current_rows, @rows, "Report row count unchanged after sorting")) {
      burn(
        "Report at
            $start_url
            appears to have changed the number of result rows present
           $sort_description"
      );
      $failed++;
    }

    unless ($start_url =~ $ignore_date_range_regex) {
      if (!$mech3->content_like(qr/$thru/i, "Report results contain proper date range heading")) {
        burn(
          "Report at
              $start_url
              does not appear to have the proper date range heading
             $sort_description"
        );
        $failed++;
      }
    }

    if ($start_title =~ /\S/) {
      if (!$mech3->content_like(qr/>\s*\Q$start_title\E\s*</, "Report title remained")) {
        burn(
          "Report at
              $start_url
              changed or lost its title
             $sort_description"
        );
        $failed++;
      }
    }

    $failed += check_legend($start_url, $sort_description) if $verify_legend;

    if ($failed) {
      $checked_columns{$check_title}++;
      last;
    }
  }

  # Remove filters/sorts
  my $remove_filter;
  if (ref $filter_link eq ref []) {
    $remove_filter = $filter_link->[0];
    $remove_filter =~ s/ig_sf=\d/ig_sf=0/g;
  }
  if ($remove_filter =~ /\S/) {
    eval { fetch($mech3, $remove_filter); };
    if ($@) {
      diag("Error removing filter from $start_url: $@");
    }
  }

  return;
}

# Check a page's form submissions
sub check_single_page {
  my $mech           = shift;
  my $url            = shift;
  my $skip_url_check = shift;

  # If this page appears to have an ibex number specified and it's not the
  # ibex number of the patient we're testing with, skip it.
  my $ibex = patient_specific_url($url);
  return if ($ibex && $ibex ne $IBEX);

  # Retrieve the page
  return unless get_page($mech, $url, $skip_url_check);

  $checked{'pages'}->{$url}++;

  logit("Checking single page at $url");

  # Submit all forms on the page, unless unable to test this through Mechanize
  my $can_check_submit = 1;
  if ($url =~ $form_submit_regex) {
    my $match = $1;
    if (defined($form_submit_counts{$match})) {
      if ($submit_counts{$match} >= $form_submit_counts{$match}) {
        $can_check_submit = 0;
      }
    }
  }

  if ($can_check_submit) {
    logit("Can check form submission at $url");
    # Check the reports. Only test under one role
    if ($url =~ /rep\d/ && $check_reports && ($role eq DOCTOR) && !patient_specific_url($url)) {
      logit("Calling report checking routine for $url");
      check_report($url);
    }

    my @forms = @{ $mech->forms() };
    foreach my $fn (0 .. $#forms) {
      last unless get_page($mech, $url, 1);
      my $form_action;
      eval {
        logit("Filling in form #$fn on $url");
        my $form = $mech->form_number($fn);
        $form_action = $form->action;

        # Skip this form unless it has at least one input.
        unless(@{$form->{'inputs'}}) {
          logit("  Form lacks inputs and/or submits. Skipping");
          next;
        }

        if ($form_action =~ $form_submit_regex) {
          my $match = $1;
          if (defined($form_submit_counts{$match})) {
            last if ($submit_counts{$match} >= $form_submit_counts{$match});
          }
          $submit_counts{$match}++;
        }

        # Don't change criteria for the Core Measures report
        unless ($url =~ /rep49/ && $fn == 1) {

          # stuff_inputs only does text and text area fields. Check
          # checkboxes and select box options as well
          $mech->stuff_inputs({ fill => FILL_STRING });
          my @checkbox_inputs = grep { $_->{'name'} =~ /\S/ } ($mech->find_all_inputs(type_regex => qr/^checkbox$/));
          my @select_inputs   = grep { $_->{'name'} =~ /\S/ } ($mech->find_all_inputs(type_regex => qr/^option$/));
          foreach (@checkbox_inputs) {
            eval { $mech->tick($_->{'name'}, $_->{'menu'}->[1]->{'value'}) };
          }
          foreach (@select_inputs) {
            next unless $_->{'type'} eq 'option';
            eval { $mech->select($_->{'name'}, { n => [1] }) };
          }
        }

        # Don't dispo our patient!
        $mech->field('inptype', 'dstay') if ($url =~ /ibex11/);

        # Make sure we can Triage, Call In, Greet, etc.
        $mech->set_fields('bed' => [ 'ED|WAIT', 1 ]) if ($url =~ /ibex35/);
        $db->execute("DELETE FROM grt WHERE site=$site") if ($url =~ /ibex2c|ibex3a/);

        logit("Submitting form number $fn on $url");
        $mech->submit('form_number' => $fn);
      };

      if ($@) {
        logit("Form errors: $@");
        next;
      }

      my $options = {};
      if ($url =~ /ibex37/ && $url =~ /document=alg\&doc=alg/) {
        $options->{'ignore_dtfl'} = 1;
      }

      check_for_polar_bear_and_dtfl($mech, $role, "Submitting to $form_action from $url", $options);
      usual_checks($mech, $role, $site);

      # Delete the new external link this script may have just created
      if ($form_action =~ /ibex2h/) {
        $db->execute("DELETE FROM external_links WHERE site=$site AND add_user=$DRS->{'num'}");
        IBEX::PREBUILD::links($db, $DRS->{'num'});

        # Restore modified code sharing settings
      } elsif ($form_action =~ /ibex5i/) {
        $db->execute("UPDATE ORG set " . join(',', map { "$_='$ORG->{$_}'" } grep { $_ =~ /cs$/ } keys %{$ORG}) . " WHERE site=$site");
      }
    }
  }

  # Don't check every link on some screens or the script will go in circles
  if ($url =~ /(?:ibex48|ibex64|ibex78|ibex17|ibex25)/ && $url =~ /t=/) {
    logit("Checking followable links from $url");
    my @followable_links = (grep { $_->[0] =~ /n=/ } $mech->followable_links())[0];
    push(@followable_links, (grep { $_->[1] =~ /^Add \w+/ } $mech->followable_links())[0]);
    foreach (@followable_links) {
      next unless ($_->[0] =~ /\S/);
      logit("Checking link to $_->[0] from $url");
      check_single_page($mech, $_->[0]);
    }
  }
}

# Fix up radio button values pulled from the reports
sub clean {
  my $val = shift;
  $val =~ s/^\s+//;
  $val =~ s/\s+$//;
  $val =~ s/$1//g if ($val =~ /^(\'|\")/ || $val =~ /(\'|\")$/);
  return $val;
}

# Strip meaningless/empty parameters from report URLs
sub clean_report_url {
  my $url = shift;

  $url =~ s/\w+=&//g;    # No empty parameters

  # Out of all adfrom/thru params, only keep [at]dfrom_val, [at]dthru_val, [at]dfrom_dt, and [at]dthru_dt
  while ($url =~ /([at]d(?:from|thru)\w+)=[^&]+&?/g) {
    my $param = $1;
    unless ($param =~ /[at]d(?:from|thru)_(?:val|dt)/) {
      $url =~ s/$param=[^&]+&?/&/g;
    }
  }

  $url =~ tr/&/&/s;      # Remove duplicate delimiters
  $url =~ s/&$//;        # Strip possible trailing &

  return $url;
}

# Clean up after the script
our $called;

sub cleanup {
  return if ($check_spelling || $called++);

  my $visit_count = keys(%urls);

  if ($ROOT) {
    my $run_time = IBEX::Time::diff_minutes($timestamp);
    $investigate ||= 0;
    if ($bugs) {
      diag("\nI visited $visit_count screens and found $bugs 'bugs' and $investigate issues to investigate in $run_time minutes. BURN!");
    } else {
      diag("\nI spent $run_time minutes looking for 'bugs' and other issues to investigate on $visit_count screens, but did not find any!  Good talk.");
    }
  }

  # Replace the chart file with its original contents, otherwise it will continue
  # to grow and processing it gets really slow
  if ($chart && @chart_lines) {
    open my $chart_file, '>', $chart;
    print $chart_file @chart_lines;
    close $chart_file;
  }

  # Rewrite the dictionary with any new words that were learned
  rewrite_dictionary();

  logit("Cleaning up");
  if ($db) {
    foreach(@deletes) {
      my $table = delete($_->{'table'});
      my $sql = "DELETE FROM $table WHERE " . join(' AND ', (map { "$_=?" } keys %{$_}));
      $db->execute($sql, values %{$_});
    }

    my @new_orgs;
    my $new_org_sql = "SELECT site FROM org WHERE useradd=? AND dateadd LIKE '$logdate%'";
    while(my $res = $db->select_rows($new_org_sql, $DRS->{'num'})) {
      push(@new_orgs, $res->{'site'});
    }
    if (@new_orgs) {
      foreach my $tbl ('bed', 'drs', 'dvc', 'org') {
        $db->execute("DELETE FROM $tbl WHERE site IN(" . join(',', @new_orgs) . ')');
      }
    }
    $db->execute("DELETE FROM logg WHERE usr IN(?,?) AND logdate like '$logdate%' AND ip=?",  $DRS->{'num'}, $REPORT_DRS->{'num'}, '127.0.0.1');
    $db->execute("DELETE FROM nct WHERE hname LIKE '" . FILL_MATCH . "%' AND site=?",              $site);
    $db->execute("DELETE FROM trx WHERE site=? AND usr=? AND ibex=? AND sysdate LIKE '$logdate%'", $site,                $DRS->{'num'}, $IBEX);
    $db->execute("DELETE FROM admission_request WHERE site=? AND add_user=? AND add_timestamp LIKE '$logdate%'", $site, $DRS->{'num'});
    $db->execute('DELETE FROM pmt_notice_cfg WHERE site=?', $site);
  }

  # Remove any files created by testing
  foreach my $created_file (@created_files) {
    next unless -e $created_file;
    system("attrib -r $created_file");
    unlink $created_file;
  }

  # Change back to the old valurl.txt file
  rename($VALURLBACKUP, $VALURL) if $VALURLBACKUP;

  foreach my $cm (@core_measures) {
    my $backup_cm = $cm . '.bak';
    next unless -e $backup_cm;
    rename($backup_cm, $cm);
  }

  # Restore compatibility level
  if ($dbi_db && $current_compatibility_level) {
    $dbi_db->do("EXEC sp_dbcmptlevel 'ibex', $current_compatibility_level");
  }
  logit("Done cleaning up");

  close $LOG if ($debug && $LOG);

  exit;
}

# Dump page output to a file for later investigation
sub dump_output {
  my ($content, $url) = @_;

  $url =~ /(ibex|hand|bb|rep|site)(\w+)\.(?:ibx|mpex)/;
  $url = $1 . $2;

  my $file = $TEST_DIR . 'application_walker_' . IBEX::Time::timestamp() . '.' . $url . '.html';
  open my $d, '>', $file;
  print $d $content;
  close $d;

  diag("Page content dumped to $file");

  return 1;
}

# Get the content of a chart file
sub get_chart {
  my $chart_file = shift;

  open my $f, '<', $chart_file;
  my @chart_lines = <$f>;
  close $f;

  return @chart_lines;
}

# Given a timestamp, return a datetime field string
sub get_dt {
  my $timestamp = shift;

  return substr($timestamp, 0, 4) . '-' . substr($timestamp, 4, 2) . '-' . substr($timestamp, 6, 2) . ' ' . substr($timestamp, 8, 2) . ':' . substr($timestamp, 10, 2) . ':' . substr($timestamp, 12, 2);
}

# Pull the edit check message from a screen displaying an edit check
sub get_edit_check {
  my $content = shift;

  $content =~ s/[\n\r]//g;
  if ($content =~ /<div class="edit_check_message">(.*?)<\/div><div class="back">/si) {
    my $message = $1;
    $message =~ s/<(?:br|p)>/. /gi;
    return $message;
  } else {
    return 'FAIL!  [I could not retrieve the message]';
  }
}

# Retrieve a page, check it for DTFLs, CCOW site, and spelling errors
sub get_page {
  my ($mech, $url, $skip_check, $skip_url_check) = @_;

  logit("Get page $url, skip_check: " . ($skip_check ? 1 : 0) . ', skip_url_check: ' . ($skip_url_check ? 1 : 0));

  # Sometimes we need to allow a page to be retrieved multiple times (testing
  # multiple form submissions)
  return 0 if ($checked{'pages'}->{$url} && !$skip_check) || ($url !~ /\S/) || grep { $url =~ /\Q$_\E/ } @no_check;
  logit("Page is valid for check.");

  eval { fetch($mech, $url); };

  # Don't continue if we could not get the requested page
  return 0 if ($@);

  # Sometimes this script gets logged out... Not sure why yet.
  # TODO: Figure out why
  if ($mech->content() =~ /No Cookie Found/) {
    logit("Logged out of site #$site");
    login_to_site($site, $username, $password, $mech);
    get_page($mech, $url, 1);
  }

  check_for_edit_check($mech, $url);
  check_for_polar_bear_and_dtfl($mech, $role, $url);
  usual_checks($mech, $role, $site);

  if (patient_specific_url($url) && (!grep { $url =~ /\Q$_/ } @no_other_site_check) && $mech ne $mech3) {
    logit("Checking $url for error when accessed from other sites");
    my $fatal        = $ROOT . '\\root\\fatal.log';
    my $fatal_backup = $ROOT . '\\root\\fatal.log.aw';

    rename($fatal, $fatal_backup) if (-e $fatal);
    eval { fetch($mech3, $url); };
    unless ($@) {
      unless (ok((check_for_edit_check($mech3, $url, 1) || check_for_polar_bear_and_dtfl($mech3, $role, $url, 1) || check_for_parameter_fault($mech3, $url, 1)), "Error displayed when using ibex number from other site")) {
        burn("[$url], using an ibex number from site $site, can be accessed without error from site $report_site", 1);
        my $content = $mech3->content;
        unless(exists $burns{$content}) {
          diag($mech3->uri);
          diag($content);
          $burns{$content} = 1;
        }
      }
    }
    unlink($fatal) if (-e $fatal);
    rename($fatal_backup, $fatal) if (-e $fatal_backup);
    logit("Done checking $url for error when accessed from other sites");
  }

  # Get the content of the page
  my $content = $mech->content();

  # Make sure we are where we think we should be, skipping errors, logins, signing the chart, and printing
  # Also skipping ibex37 until we can figure out a better way to check it
  my $current_url = $mech->uri;
  unless ($skip_url_check) {
    if ($current_url !~ /ibex(?:00|23)\./ && $url !~ /ibex(?:22|37)/ && $url !~ /ibex5a\.mpex.*w=G/) {
      my $escaped_url = $url;

      # A few links have spaces, so replace them
      $escaped_url =~ s/\s/%20/g;
      like($current_url, qr/\Q$escaped_url\E$/, 'Request and response URLs are the same');
    }
  }

  # Perform spell checking if allowed
  unless ($checked{'spelling'}->{$current_url}++ || grep { $current_url =~ /\Q$_/ } @no_spell_check) {

    my $lookup_count;

    # Remove all <script> and <style> blocks and HTML tags from the content, clean it up a bit
    $content =~ s/<script[^>]*>.+<\/script[^>]*>//gis;
    $content =~ s/<style[^>]*>.+<\/style[^>]*>//gis;
    $content =~ s/<\/?[^>]+>/ /g;
    $content =~ s/^\s+$//gm;
    $content =~ s/\n+/\n/g;

    my @words = split(/\s+/, $content);
    logit("Spell checking on $current_url");
    foreach (@words) {
      next if /\W/ || /^\d+$/ || /_/ || /[A-Z][a-z].*[A-Z]/ || /^[A-Z]$/ || length($_) < 2 || (/\D/ && /\d/) || /px$/i || !/\S/;
      $_ = lc($_);
      next if exists $dictionary{$_};
      if ($lookup_count++ < MAX_LOOKUPS) {
        logit("\tLooking up $_");
        unless (lookup($_)) {
          unless ($reported_in_page{$current_url}->{$_}) {
            burn("$current_url as role " . ROLE_NAMES->{$role} . " has a possible spelling error: $_");
            dump_output($content, $current_url);
            $reported_in_page{$current_url}->{$_} = 1;
          }
        } else {
          $dictionary{ lc $_ } = { 'new' => 1 };
        }
      }
    }
    logit("Done spell checking on $current_url");
  }

  return 1;
}

# Find report inputs on a provided reports screen
sub get_report_inputs {
  my ($mech, $url) = @_;

  my %vals;

  # Check each radio button/select box option from the start screen, or just do
  # a submit
  my @main_options = ($mech->find_all_inputs(type_regex => qr/^(radio|option)$/));
  @main_options = grep { $_->{'name'} !~ /^[at]dthru/ && $_->{'name'} !~ /^[at]dfrom/ } @main_options;
  if (@main_options) {
    foreach (@main_options) {
      push(@{ $vals{ $_->{'name'} } }, map { $_->{'value'} } grep { defined $_->{'value'} } @{ $_->{'menu'} });
    }
  } else {
    foreach ($mech->find_all_submits()) {
      push(@{ $vals{ $_->{'name'} } }, $_->{'value'});
    }
  }

  # Specify sites to check for reports - Run on All Sites, the current site,
  # a random other site, and multiple sites at once
  if (_is_opt(\%vals, 'site')) {
    my @other_opts = grep { $_ } @{ $vals{'site'} };
    $vals{'site'} = [ '0', $report_site, \@other_opts ];
  } elsif (_is_opt(\%vals, 's')) {
    my @other_opts = grep { $_ } @{ $vals{'s'} };
    $vals{'s'} = [ '0', $report_site, \@other_opts ];
  }

  # Limit department and area selections to those from sites we are checking,
  # and only check a few or else this will take too long to complete.
  foreach my $opt_name ('dept', 'area') {
    if (_is_opt(\%vals, $opt_name)) {
      my @options;
      foreach my $s ($report_site) {
        my @site_opts;
        foreach my $re (qr/^$s\|ED\|ED/, qr/^$s\|ED\|/, qr/^$s\|/) {
          last if (@site_opts >= 3);
          push(@site_opts, grep { $_ =~ $re } @{ $vals{$opt_name} });
        }
        @site_opts = @site_opts[ 0 .. 2 ] if (@site_opts > 3);
        push(@options, @site_opts);
      }
      $vals{$opt_name} = \@options;
    }
  }
  my $opt_name = 'deptward';
  if (_is_opt(\%vals, $opt_name)) {
    my @options;
    foreach my $re (qr/^ED\|ED/, qr/^ED\|/, qr/\S/) {
      last if (@options >= 3);
      push(@options, grep { $_ =~ $re } @{ $vals{$opt_name} });
    }
    @options = @options[ 0 .. 2 ] if (@options > 3);
    $vals{$opt_name} = \@options;
  }

  # Limit charge report ranges
  if (_is_opt(\%vals, 'rp')) {
    if (grep { $_ eq 'chg' } @{ $vals{'rp'} }) {
      $vals{'c'} = [ 1 .. 6 ] if _is_opt(\%vals, 'c');
    }
  }

  # Limit Physician Desktop report ranges
  if (_is_opt(\%vals, 'lmt')) {
    $vals{'lmt'} = [ 0 .. 10 ];
  }

  # Limit select box executions for caregivers and other report drop downs
  # that tend to have a lot of options
  foreach ('addrs', 'doctor', 'other', 'nurse', 'person', 'risk_chart') {
    if (_is_opt(\%vals, $_)) {
      $vals{$_} = [ grep { /\S/ } (@{ $vals{$_} }[ 0 .. 3 ], @{ $vals{$_} }[ -3 .. -1 ]) ];
    }
  }

  # Don't print
  if ($url =~ /r=j[gc]?/ && _is_opt(\%vals, 't')) {
    delete $vals{'t'};
    delete $vals{'c'} if _is_opt(\%vals, 'c');
  }

  # If this criteria screen has checkboxes, we're going to submit the report
  # with all checkboxes checked - unless it's Chart Archive, in which case we
  # only want to check the "Show" checkboxes.
  my (%checkbox_vals, $checkbox_query_string);
  my @checkboxes = ($mech->find_all_inputs(type_regex => qr/^checkbox$/));
  if (@checkboxes) {
    foreach (@checkboxes) {
      next if $mech->uri =~ /rep01/ && $_->{'value'} ne 's';
      push(@{ $checkbox_vals{ $_->{'name'} } }, map { $_->{'value'} } grep { defined $_->{'value'} } @{ $_->{'menu'} });
    }

    foreach my $k (keys(%checkbox_vals)) {
      $checkbox_query_string .= '&' . join('&', map { "$k=$_" } @{ $checkbox_vals{$k} });
    }
  }

  return (\%vals, $checkbox_query_string);
}

# Retrieve the start time for a report, based upon the end time
sub get_report_start_time {
  my $end_time = shift;

  # Move start time 3 months before end time
  my $start_time = IBEX::Time::subtract_days(91, $end_time);

  # Make sure the start time hours, minutes, and seconds are zero
  $start_time =~ s/\d{4}$/0000/;

  # Make sure the start time day is the first of the month
  substr($start_time, 6, 2, '01');

  return $start_time;
}

# Create the specified site's org table entry and other db/file system stuff if
# the site does not yet exist, and return the resulting org table information
sub get_site {
  my $site = shift;

  my $sql = 'SELECT * FROM org WHERE site=?';
  my $org = $db->select_row($sql, $site);

  if (!$org->{'site'}) {
    # Still assume that site 1 exists. We need a good site creation routine in core.
    $org = $db->select_row($sql, 1);
    delete $org->{'site'};

    my $ts = IBEX::Time::timestamp_no_seconds();

    $org->{'name'} = "Test Site $site";
    $org->{'site'} = $site;
    $org->{'firstnct'} = '20021023152652';
    $org->{'dateadd'} = $ts;
    $org->{'gotrx'} = 'Y';
    $org->{'gotmeds'} = 'Y';
    $org->{'gotord'} = 'S';
    $org->{'gotrad'} = 'S';
    $org->{'maxdepts'} = 30;
    $org->{'status'} = 'I';
    $org->{'timeout'} = 240;
    $org->{'generic'} = 'Y';
    $org->{'expdays'} = 365;

    table_insert('org', $org);

    $org = $db->select_row($sql, $site);
  }

  if ($org->{'site'}) {
    IBEX::Utils::create_directory($org->{'root'} . '\\inc\\' . $site);

    my $printer = {
      'site'      => $site,
      'status'    => 'Y',
      'type'      => 'N',
      'address'   => '127.0.0.1',
      'dname'     => 'prn',
      'descrip'   => 'Label Printer',
      'tray'      => 'D',
      'ptype'     => 'P',
      'pfunction' => 'X',
      'charthem'  => '06020000',
      'formhem'   => '06020000',
      'debug'     => 'N',
      'vdevice'   => '',
      'location'  => '',
    };

    my $printer_sql = 'SELECT * FROM dvc WHERE site=? AND type=? AND dname=?';
    my $printer_res = $db->select_row($printer_sql, @{$printer}{'site','type','dname'});
    table_insert('dvc', $printer) unless $printer_res->{'dname'};

    $printer->{'type'} = 'D';
    $printer->{'descrip'} = 'PDF Printer';
    $printer_res = $db->select_row($printer_sql, @{$printer}{'site','type','dname'});
    table_insert('dvc', $printer) unless $printer_res->{'dname'};

    my $dept = {
      'dept'   => 'ED',
      'site'   => $site,
      'status' => IBEX::Department::ACTIVE(),
      'name'   => 'Emergency',
      'user'   => 0,
      'date'   => '',
    };

    my $ward = {
      'ward'   => 'WAIT',
      'dept'   => 'ED',
      'site'   => $site,
      'status' => IBEX::Ward::ACTIVE(),
      'name'   => 'Waiting',
      'type'   => IBEX::Ward::HOLDING_AREA(),
      'user'   => 0,
      'date'   => '',
    };

    my $dept_sql = 'SELECT * FROM dept WHERE site=? AND dept=?';
    my $dept_res = $db->select_row($dept_sql, @{$dept}{'site','dept'});
    table_insert('dept', $dept) unless $dept_res->{'name'};

    $dept->{'dept'} = 'FT';
    $dept->{'name'} = 'Fast Track';
    my $dept_res = $db->select_row($dept_sql, @{$dept}{'site','dept'});
    table_insert('dept', $dept) unless $dept_res->{'name'};

    my $ward_sql = 'SELECT * FROM ward WHERE site=? AND dept=? AND ward=?';
    my $ward_res = $db->select_row($ward_sql, @{$ward}{'site','dept','ward'});
    table_insert('ward', $ward) unless $ward_res->{'name'};
  }

  return $org;
}

# Get drs table information for a user on a site, or create the user if the
# specified user cannot be found
sub get_user {
  my ($site, $username, $password) = @_;

  my $sql = 'SELECT * FROM drs WHERE site=? AND loginid=?';
  my $drs = $db->select_row($sql, $site, $username);
  if ($drs->{'num'}) {
    _set_user_defaults($site, $username, $password);
    $drs = $db->select_row($sql, $site, $username);
    return $drs;
  }

  # Still assume that a user exists somewhere in the system
  $drs = $db->select_row('SELECT TOP 1 * FROM drs');
  delete $drs->{'num'};

  my $ts = IBEX::Time::timestamp_no_seconds();

  $drs->{'loginid'} = $username;
  $drs->{'init'} = $username;
  $drs->{'status'} = 'I';
  $drs->{'first'} = 'Application';
  $drs->{'last'} = 'Walker';
  $drs->{'site'} = $site;
  $drs->{'dateadd'} = $ts;
  $drs->{'datesec'} = $ts;
  $drs->{'prn'} = 1;
  $drs->{'ward'} = 'All';
  $drs->{'dept'} = 'ED';
  $drs->{'deptview'} = 'ED';
  $drs->{'shw'} = '0000Y0ALIS21XDD10NXNNHNXPYTXCCQlYX';
  $drs->{'trackcols'} = 'age,comp,md,rn,pmdadm,pmdatt,pmdref,ord,done,dispo,com,los,rtime';

  foreach(keys(%{$drs})) {
    $drs->{$_} = 'Y' if /col$/;
  }

  table_insert('drs', $drs);
  _set_user_defaults($site, $username, $password);
  $drs = $db->select_row($sql, $site, $username);

  return $drs;
}

# Request a URL through the provided Test::WWW::Mechanize object.
sub fetch {
  my ($mech, $url) = @_;

  if ($url !~ /^\Q$url_prefix/) {
    if ($url !~ /\.(?:com|net|gov|edu|org|int|mil|biz|info|jobs|mobi|name|pro|coop|cat|aero|asia|tel)(\.\w{2})?(?:\/|:\d+)?/i) {
      $url =~ s/^.+\//\//;
      $url = $url_prefix . '/' . $url;
    } else {
      die "Application Walker tried to leave PulseCheck and visit $url!";
    }
  }

  add_url($url);

  return $mech->get($url);
}

# Log in to the test site
sub login_to_site {
  my ($site, $username, $password, $mech) = @_;

  set_field('org', "site=$site", 'status', 'A');
  _set_user_defaults($site, $username, $password);
  set_field('drs', "site=$site AND loginid='$username'", 'type', $role) if $role;
  get_page($mech, "$url_prefix/ibex23.mpex?n=$site", 1);
  $mech->field('i',       $username);
  $mech->field('gilmore', $password);
  $mech->field('n',       $site);
  $mech->submit();

  unless ($mech->uri =~ /index|ibex57|bb03|ibex34/) {
    diag("Could not log in to site $site as role " . ROLE_NAMES->{$role} . ". Cannot continue");
    my $error = "[Could not retrieve error message]";
    eval { $error = $mech->value('e'); };
    diag("Error: " . $error);
    return 0;
  }

  return 1;
}

our $last_time;

# Write messages to the log file if debugging
sub logit {
  my $msg      = shift;
  my $cur_time = IBEX::Time::timestamp();

  my $l = (caller())[2];
  my $line = $cur_time . "\t" . IBEX::Time::diff_seconds($cur_time, ($last_time || $cur_time)) . "\t$l\t$msg";

  return unless $debug;

  print $LOG $line, "\n" if $LOG;

  $last_time = $cur_time;

  return;
}

# Look up a word using the specified search options
sub lookup {
  my $word = shift;
  my $for_command_line = shift;

  my @responses;
  foreach my $search (@{ SEARCH_OPTIONS() }) {
    eval { $mech2->get('http://' . $search->[0] . $word); };
    if ($@) {
      if ($for_command_line) {
        diag("Error encountered while checking spelling:");
        diag($@);
        return @responses;
      } else {
        return 0;
      }
    }
    my $result = $mech2->content();
    if ($result =~ $search->[1]) {
      if ($for_command_line) {
        push(@responses, {'site' => $search->[0], 'word' => 1});
      } else {
        diag("New word: '$word'");
        $dictionary{ lc $word } = { 'new' => 1 };
        return 1;
      }
    } elsif ($for_command_line) {
      push(@responses, {'site' => $search->[0], 'word' => 0});
    }
  }

  return $for_command_line ? @responses : 0;
}

# Build a non-capturing regex from a list of possible matches
sub non_capturing_regex {
  return _regex(0, @_);
}

# Check if a provided URL appears to be patient-specific
sub patient_specific_url {
  my $url = shift;

  if (/(?:p|ibex|i)=(\d{14})/) {
    return $1;
  }

  return 0;
}

# Get a list of query strings used to check all report options
sub report_options {
  my %h     = %{ $_[0] };
  my $limit = 1;
  my @keys  = keys(%h);
  my $longest;
  foreach (@keys) {
    my @vals    = @{ $h{$_} };
    my (@refs, @no_refs, %uniq);
    foreach(@vals) {
      if (ref $_) {
        push(@refs, $_);
      } else {
        push(@no_refs, $_);
        $uniq{$_} = 1;
      }
    }
    $h{$_} = [ keys %uniq, @refs ];
    my $c = scalar @{ $h{$_} };
    $longest = $_ if ($c >= scalar @{ $h{$longest} || [] });
    $limit = $limit * $c;
  }
  $limit = $limit / (scalar(@{ $h{$longest} || [] }) || 1);

  my %results;
  while (keys(%results) < $limit) {
    my $res;
    foreach my $k (@keys) {
      next if $k eq $longest;
      my @vals = @{ $h{$k} };
      my $val  = $vals[ int(rand(@vals + 1)) ];
      if (ref $val eq ref []) {
        $val = join('&', map { "$k=$_" } @{$val});
        $res .= '&' . $val;
      } else {
        $res .= '&' . $k . '=' . $val;
      }
    }
    $results{$res} = 1;
  }

  my @results = keys(%results);
  if ($longest) {
    my @new_results;
    foreach my $ev (@{ $h{$longest} }) {
      foreach (@results) {
        push(@new_results, $_ . '&' . $longest . '=' . $ev);
      }
    }
    @results = @new_results;
  }

  return (sort { lc $a cmp lc $b } grep { !/\w+=&/ } @results);
}

# Build a query string for reports using hidden inputs
sub report_query_string {
  my ($mech, $legend_params) = @_;
  my $qstring = join('&',
                     map { "$_->{name}=$_->{value}" }
                       grep { $_->{'value'} =~ /\S/ && ($mech->uri =~ /rep01/ ? ($_->{'name'} ne 'textindexmenu' && $_->{'name'} ne 'prt' && $_->{'name'} !~ /^dd(?:from|thru)/) : 1) }
                       ($mech->find_all_inputs(type => 'hidden'), $mech->find_all_submits()));
  if ($legend_params) {
    $qstring .= '&' . DRILL_DOWN_CHECKBOXES;
  }

  return $qstring;
}

# Rewrite the dictionary
sub rewrite_dictionary {
  logit("Rewriting dictionary");

  if ($dfile) {
    if (grep { $_->{'new'} } values(%dictionary)) {
      #vss_checkout($dfile);
      my @new_words;
      system("attrib -r $dfile");
      open my $d, '>', $dfile;
      foreach my $k (sort { $a cmp $b } keys(%dictionary)) {
        next if $k =~ /\W/;
        print $d lc($k) . "\n" unless ($dictionary{$k}->{'db'});
        push(@new_words, lc($k)) if $dictionary{$k}->{'new'};
      }
      close $d;
      my $comment = "New words from Application Walker: '" . join("', '", @new_words) . "'";
      #vss_checkin($dfile, $comment);
      system("attrib +r $dfile");
    }
  }
  logit("Done rewriting dictionary");
}

# Set site options required for testing
sub set_options {
  my ($opts, $site) = @_;
  substr($opts, IBEX::OrgOptions::BROSELOW(), 1, 'Y');             # Turn on Broselow
  substr($opts, IBEX::OrgOptions::TEMPLATE_BUILDER(), 1, 'N');     # Turn off template builder
  substr($opts, IBEX::OrgOptions::LDAP_AUTHENTICATION(),  1, 'N'); # Turn off LDAP required login
  substr($opts, IBEX::OrgOptions::CHARGE_CALCULATOR(), 1, 'Y');    # Turn on E/Point Integration
  substr($opts, IBEX::OrgOptions::ADMISSION_REQ(), 1, 'C');        # Set Admission Request to core
  substr($opts, IBEX::OrgOptions::CCOW_AVAIL_DEBUG(), 1, 'N');     # Turn off CCOW
  substr($opts, IBEX::OrgOptions::ANONYMOUS_LOGIN(), 1, 'Y');      # Allow anonymous login
  substr($opts, IBEX::OrgOptions::CASE_SENSITIVE_PWD(), 1, 'N');   # Turn off case-sensitive passwords

  set_field('org', "site=$site", 'opts', $opts);
}

# Run checks that are frequently performed on a page
sub usual_checks {
  my ($mech, $role, $site) = @_;

  logit("Running usual checks on " . $mech->uri);
  check_header_items($mech, $role);
  check_ccow($mech, $role, $site);
  check_for_bad_links($mech, $role);
}

# Parse report results count out of the report content
sub _get_result_count {
  my $content = shift;

  my ($result_count, $guessed);
  $content =~ s/<TD\s+CLASS\s*=\s*"GRID"\s*>[^<]+<\/TD>//gi;

  # Some reports have a case listing at the bottom. Try to use that.
  if ($content =~ /(No|\d+)\s+(?:case|result|entr|record)/i) {
    $result_count = $1;

    # If there isn't a case listing, try to determine the number of results
    # by retrieving the count of radio button results
  } else {
    my @matches = ($content =~ /<TD\s+CLASS\s*=\s*"GRID"\s*>\s*<INPUT\s+TYPE\s*=\s*RADIO/gi);
    if (@matches) {
      $result_count = scalar(@matches);
      $guessed      = 1;
    }
  }

  return (int($result_count), $guessed);
}

# Look for a value in a hash to be a defined reference to a list
sub _is_opt {
  my ($store, $name) = @_;

  return (defined $store->{$name} && ref($store->{$name}) eq ref []);
}

# Build a regex
sub _regex {
  my ($capturing, @vals) = @_;

  my $re_string = ($capturing ? '(' : '(?:') . join('|', map { quotemeta } @vals) . ')';

  return qr/$re_string/;
}

# Given a site, username, and password, update the drs table row for that
# username with certain default values that must be set.
sub _set_user_defaults {
  my ($site, $username, $password) = @_;

  my $pw = crypt $password, $password;
  my $grid = IBEX::Permission::WRITE_PERM() x IBEX::Permission::PERM_GRID_SIZE();

  my %settings = (
    'ordonly'   => 'N',
    'grid'      => $grid,
    'ctr'       => 1,
    'timeout'   => 'A',
    'status'    => 'A',
    'datestamp' => $logdate,
    'forcepw'   => 'N',
    'password'  => $pw,
  );
  foreach my $setting (keys %settings) {
    set_field('drs', "site=$site AND loginid='$username'", $setting, $settings{$setting});
  }
}

__DATA__
90|90|47|65|85|105|22|30|62|78|0|120|170|210|22|30|60|75|93|96.8|100.3|104|0|0|6|9|90|0|0|0|1.5|8
180|180|50|69|90|115|30|40|70|90|0|90|140|175|22|30|45|60|93|96.8|100.3|104|0|0|6|9|90|0|0|0|3.5|11
360|360|60|80|99|125|36|50|75|95|0|80|130|160|18|25|40|50|93|96.8|100.3|104|0|0|6|9|90|0|0|0|5|13
1095|1095|65|90|105|134|40|55|80|100|0|70|110|140|15|20|30|38|92|96.8|100.3|102|0|0|6|9|90|0|0|0|7|19
2190|2190|70|95|110|130|41|55|80|100|0|65|110|140|10|15|25|32|93|96.8|100.3|104|0|0|6|9|90|0|0|0|15|50
4380|4380|75|80|130|150|45|61|85|110|0|60|100|125|10|14|22|28|93|96.8|100.3|103|0|0|6|9|90|0|0|0|50|100
364635|364635|75|100|140|180|45|60|89|130|0|55|95|120|8|12|18|24|93|96.8|100.3|103|0|0|6|9|90|0|0|0|50|200
##age|bpsys         |bpdia        |pulse      |resp     |temp         |pain
