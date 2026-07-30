# Validate the XML schema of ibex5l (Patient Chart) XML output using Altova's
# free XML validation engine
use strict;
use Test::More 'no_plan';

use constant {
  XML_VALIDATOR => 'c:/progra~1/altova/altovaxml2007/altovaxml.exe',
  VALIDATOR_ARGUMENTS => '-validate %s -schema %s',
  SCHEMA_FILE => 'ibex5l.xsd',
  TMP_XML => 'ibex5l_tmp',
  SAVE_TIME_MINUTES => 2880,   # Save old XML output for 2 days
};

use_ok('IBEX::Time');
use_ok('IBEX::DB');
require_ok('lib34.ibx');

my $site = 1;

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

unless(-e XML_VALIDATOR) {
  diag("XML validator not found.  Cannot execute tests without validator");
  exit;
}

my $db = IBEX::DB->create();
my @ibex;
my $sql = 'SELECT ibex FROM pat where site=?';
while(my $res = $db->select_rows($sql, $site)) {
  push(@ibex, $res->{'ibex'});
}

$sql = 'SELECT root FROM org where site=?';
my $res = $db->select_rows($sql, $site);
my $root = $res->{'ibex'};
my $emr_opts = {
  'idb'            => $db,
  'keep_raw_lines' => 1,
};
foreach my $aibex (@ibex) {
  # First avoid test/bad patients that would cause this test to fail because
  # of invalid chart files.
  my $emr = IBEX::EMR->new($site, $aibex, $emr_opts);
  next unless $emr;
  my $found_triage;
  my $emr_lines = $emr->get_raw_lines();
  foreach my $line (@$emr_lines) {
    if ($line =~ /\|TRIAGE\|/) {
      $found_triage = 1;
      last;
    }
  }
  #close $chart_fh;
  next unless $found_triage;
  my $new = TMP_XML . IBEX::Time::timestamp() . '.xml';
  unlink $new if (-e $new);

  my $p = "perl -I$root\\root ..\\ibex5l.ibx \"p=$aibex\" 1 > " . $new;
  next unless(!system($p)); # System command returns 0 on success

  unless(ok(-e $new, "Temporary XML from ibex5l exists")) {
    diag("Temporary XML for $aibex was not generated");
    next;
  }

  my $valid_prog;
  ok( open($valid_prog, sprintf(XML_VALIDATOR . ' ' . VALIDATOR_ARGUMENTS, $new, SCHEMA_FILE) . ' 2>&1 |'), "Execute XML validator" );
  my $valid_output = join('', <$valid_prog>);
  close $valid_prog;

  if($valid_output =~ /A sharing violation occurred/i) {
    diag("Error from XML Output: $valid_output");
  } elsif(!like($valid_output, qr/The XML data is valid/, "Chart XML for $aibex is valid per schema " . SCHEMA_FILE)) {
    diag("OUTPUT (ibex = $aibex): $valid_output\nSee $new for problem XML file");
    last; # Don't process any more ibex numbers after first error
  }
  unlink $new;
}

sub cleanup {
  # Clean up old XML output files
  opendir(TEST, '.');
  my @files = grep { /^${\TMP_XML}\d{14}\.xml/ } readdir(TEST);
  closedir(TEST);

  foreach(@files) {
    my ($timestamp) = (/(\d{14})/);
    if (IBEX::Time::diff_minutes($timestamp) >= SAVE_TIME_MINUTES) {
      unlink $_;
    }
  }
}