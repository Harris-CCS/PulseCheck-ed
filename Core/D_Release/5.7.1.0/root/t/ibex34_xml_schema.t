#validate the xml schema of ibex34 (PulseCheck screen) xml output using Altova's free XML validation engine

use Test::More tests => 7;
use IBEX::Time;


use constant XML_VALIDATOR => 'c:/progra~1/altova/altovaxml2007/altovaxml.exe';
use constant VALIDATOR_ARGUMENTS => '-validate %s -schema %s';
use constant SCHEMA_FILE => 'ibex34.xsd';
use constant TMP_XML => 'ibex34_tmp.xml';
use constant SAVE_TIME_MINUTES => 2880;   # Save old XML output for 2 days

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

unless(-e XML_VALIDATOR) {
  diag("XML validator not found.  Cannot execute tests without validator");
  exit;
}

ok(chdir('..'), "change dir to ibex/root");
ok(! system('perl ibex34.ibx 1 t/' . TMP_XML), "launch ibex34 on command line xml mode");		#system command returns 0 on success

ok(chdir('t'),"chdir back to test directory");
ok(-e TMP_XML, "temp XML from ibex34 exists");

my $valid_prog;
ok( open($valid_prog, sprintf(XML_VALIDATOR . ' ' . VALIDATOR_ARGUMENTS, TMP_XML, SCHEMA_FILE) . ' 2>&1 |'), "execute xml validator" );
my $valid_output = join('', <$valid_prog>);
close($valid_prog);

if(! ok($valid_output =~ /The XML data is valid/, "ibex34 xml is valid per schema " . SCHEMA_FILE)){
	my $new = IBEX::Time::timestamp() . TMP_XML;
	diag("OUTPUT: $valid_output error is in file $new");
	ok(rename(TMP_XML, $new ), "bad XML filed renamed");
} else {
	ok(unlink(TMP_XML),"delete tmp xml file");
}

sub cleanup {
  # Clean up old XML output files
  opendir(TEST, '.');
  my @files = grep { /^\d{14}${\TMP_XML}/ } readdir(TEST);
  closedir(TEST);

  foreach(@files) {
    my ($timestamp) = (/(\d{14})/);
    if (IBEX::Time::diff_minutes($timestamp) >= SAVE_TIME_MINUTES) {
      unlink $_;
    }
  }
}