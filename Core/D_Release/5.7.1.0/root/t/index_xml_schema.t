#validate the xml schema of index (Tracking board) xml output using Altova's free XML validation engine
use strict;
use Test::More 'no_plan';

use Config;
use XML::LibXML;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');

my $DB = IBEX::DB->create();
my $SITE = 1;
my $ORG = $DB->select_row("SELECT root,substring(opts,38,1) as anon FROM org WHERE site=$SITE");
my $ROOT = $ORG->{'root'};
if ($ORG->{'anon'} ne 'Y') {
	diag("anonymous login turned off");
	exit 1;
}

ok(chdir('..'), "change dir to ibex/root");

$ENV{'HTTP_COOKIE'} = IBEX::AUTH::get_cookie_name() . "=s$SITE";
$ENV{'QUERY_STRING'} = "xml=1";
$ENV{'REQUEST_METHOD'} = "GET";

my $PATHPROG = $Config{'perlpath'} . ' %s -I'.$ROOT.'root ' . $ROOT . 'root\\';
my $tmp_xml = "$ROOT\\root\\t\\index_tmp.xml";
my $run = sprintf($PATHPROG, '') . "index.mpex 1>" . $tmp_xml;
open PROG, "$run |";
close PROG;

open my $F, "<",  $tmp_xml;
my @lines = grep(/\S/, <$F>);
close $F;

ok(@lines > 0, "got some XML lines");

open $F, ">", $tmp_xml;
print $F join("", @lines[4 .. $#lines]);
close $F;

ok(-e $tmp_xml && -s $tmp_xml, "temp XML from index exists and has content");

my $valid_prog;
my $schema_file = "$ROOT\\root\\index.xsd";
my $schema = XML::LibXML::Schema->new(location => $schema_file);
my $parser = XML::LibXML->new;
my $doc    = $parser->parse_file($tmp_xml);
eval { $schema->validate($doc) };
my $valid_output = $@;
if(! ok($valid_output eq "", "index xml is valid per schema " . $schema_file)){
  print "XML validation error(s):\n$valid_output\n";
	my $new = $tmp_xml . IBEX::Time::timestamp() . '.xml';
	diag("OUTPUT: $valid_output see $new for more information");
	ok( rename($tmp_xml, $new), "rename bad XML file" );
} else {
	ok(unlink($tmp_xml),"delete tmp xml file");
}
