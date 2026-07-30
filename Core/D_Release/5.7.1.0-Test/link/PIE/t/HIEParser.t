## HIEParser used for mapping XPATH values to a 
## list of hash references.  Each section of XML
## document has its own unique mapping based on
## a configuration file hiemap.xml.  This test
## program uses a local copy of hiemap.xml from the
## \t\ directory.
##
## written by: brad harum
##
## this will do unit testing for all methods
##
use POESIM;
use TPED::DB;
use XML::Simple;
use Data::Dumper;
use Test::More 'no_plan';

my ($site,$instance,$type,$path) = (1,6,'outbound','ccd');

my $VIEW_STDERRS = 0;

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path,$VIEW_STDERRS);  
my $paths  = $kernel->{'paths'};
my $TPATH  = $paths->{'pieroot'}."t\\";
my $PATH = $paths->{'root'};

my $heap = $kernel->create_heap('',$path,$site,$instance,$type);
my @args = $kernel->get_poe_args();

my $module = 'HIEParser';

use_ok($module);
my $obj = $module->new();

$obj = $module->new($PATH);

isa_ok($obj,$module);
can_ok($obj, 'new');
can_ok($obj,'_init_rules');
$obj->{'args'}->{'root'} = $TPATH.'\\not\\a\\directory\\';
ok(! defined $obj->_init_rules(),"_init_rules() bad directory argument");

$obj->{'args'}->{'root'} = $PATH;
ok($obj->_init_rules(),"_init_rules() config hiemap.xml loaded");
ok(ref $obj->{'xml_parser'} eq 'XML::Simple',"_init_rules() xml_parser set");

for my $key1 (keys %{$obj->{'maprules'}->{'ccd'}}) {
	ok(exists $obj->{'maprules'}->{'ccd'}->{$key1}->{'map'},"_init_rules() mapping check section: $key1");
	ok(scalar(@{$obj->{'maprules'}->{'ccd'}->{$key1}->{'map'}}),"_init_rules() map rules set for section: $key1");
}

for my $key1 (keys %{$obj->{'rootpaths'}->{'ccd'}}) {
	next if ( $key1 =~ /header/i );
	ok(exists $obj->{'rootpaths'}->{'ccd'}->{$key1}->{'root0'},"_init_rules() rootpaths check root0 section: $key1");
}

ok(exists $obj->{'tablemaps'}->{'ccd'}->{'medications'}->{'hie_meds'},"_init_rules() tablemaps hie_meds section: medications");
ok(exists $obj->{'tablemaps'}->{'ccd'}->{'allergies'}->{'hie_algs'},"_init_rules() tablemaps hie_algs section: allergies");
can_ok($obj,'_set_xml_parser');
ok(ref $obj->_set_xml_parser() eq 'XML::Simple',"_set_xml_parser() xml simple object set");

can_ok($obj,'_seterror');
can_ok($obj,'lasterror');
diag("_seterror() and lasterror() currently are failing need FIX");

can_ok($obj,'_strip_comments');
$obj->{'xmldata'} = _get_xmldata("$TPATH\\ccdcda_XML_Test_Docs\\comments_ccd.xml");
ok($obj->{'xmldata'} =~ /<\!--.*-->/sg,"_strip_comments() document has comments");
ok($obj->_strip_comments() !~  /<\!--.*-->/sg,"_strip_comments() comments were removed");

can_ok($obj,'_parse_xml');
$obj->{'filepath'} = "$TPATH\\ccdcda_XML_Test_Docs\\badfilename.xml";
ok(! $obj->_parse_xml(),"_parse_xml() caught bad file name");
$obj->{'xpath_obj'} = '';
$obj->{'filepath'} = "$TPATH\\ccdcda_XML_Test_Docs\\comments_ccd.xml";
eval{$obj->_parse_xml()};
ok($obj->{'xmldata'} !~ /<\!--.*-->/sg,"_parse_xml() document has been parsed - comments removed");
ok(ref $obj->{'xpath_obj'} eq 'XML::XPath',"_parse_xml() XML::XPath object set");

my $obj = $module->new($PATH);
ok(ref $obj eq $module,'object re-initialized');

my $parameters = {
	'type'     => 'ccd',
	'site'     => 1,
	'acctnum'  => 'ACCTTPED99',
	'personid' => 'PERSONTPED99',
	'filename' => "$TPATH\\ccdcda_XML_Test_Docs\\cda_test_doc.xml",
	'sections' => []
};

my $alg_expected = {
	'codesystemname' => 'TESTSYSTEM',
	'name' => 'Epinephrinee',
	'displayname' => 'RXNORM',
	'codesystem' => '2.16.840.1.113883.6.88',
	'originaltext' => 'TESTORIGTEXT',
 	'code' => 'IGNORE'
};

ok($obj->parse_xmldata($parameters) ,"parse_xmldata()h returned");
_validate_allergies($obj->get_parsed_document(),$alg_expected,'parse_xmldata()');

can_ok($obj,'_map_data_values');
ok($obj->_map_data_values(),"_map_data_values()");
_validate_allergies($obj->get_parsed_document(),$alg_expected,'_map_data_values()');

sub _validate_allergies {
	my $results    = shift;
	my $validhash  = shift;
	my $methodname = shift;

	for my $algkey (keys %{$results->{'allergies'}->[0]->{'playingentity'}->[0]}) {
		my $value = $results->{'allergies'}->[0]->{'playingentity'}->[0]->{$algkey};
		ok($validhash->{$algkey} eq $value,"$methodname xml path name:$algkey value:$value");
	}
}

sub _get_xmldata {
	my $file = shift;
	my $data;
	unless(open(FH,"$file")) {
		return;
	}
	while(<FH>) {
		$data .= $_;
	}
	close FH;

	return $data;
}
