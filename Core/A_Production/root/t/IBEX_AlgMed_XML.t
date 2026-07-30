#!/usr/bin/perl
use strict;

use Test::More tests => 82;
use Test::Exception;
use File::Temp qw/ tempfile /;

use IBEX::DB;
use IBEX::Patient;
use XML::Simple;

use TestMethods;

# Add link\pie\modules and ibex\root\t to program
use lib '..\..\..\root\t';

use constant DEFAULT_ARGUMENTS => { 'db' => undef, };

use constant TEST_ARGUMENTS => { 'db' => undef, };

BEGIN {
  use_ok('IBEX::AlgMed::XML');
}

my $xml;
lives_ok {
  $xml = IBEX::AlgMed::XML->new();
}
'Constructor - No Arguments';
isa_ok( $xml, 'IBEX::AlgMed::XML' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
$defaults{ db } = $xml->db();
foreach my $key ( keys %defaults ) {
  is(
    $xml->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

# --- Verify getters/setters
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{ db } = IBEX::DB->create();
foreach my $key ( keys %arguments ) {
  lives_ok { $xml->$key( $arguments{ $key } ) }
  "Verifying IBEX::AlgMed::XML::$key setter";
  is(
    $xml->$key(),
    $arguments{ $key },
    "Verifying IBEX::AlgMed::XML::$key getter"
  );
}
lives_ok {
  $xml = IBEX::AlgMed::XML->new( \%arguments );
}
'Constructor - Arguments';
isa_ok( $xml, 'IBEX::AlgMed::XML' );

dies_ok {  $xml->db( $xml ); } 'Verify dies db is not a Database';

my $simple = XML::Simple->new();
my $xml_hash;
my $result;


dies_ok { $result = $xml->generate_xml(); } 'Verify dies when no drug is passed';
dies_ok { $result = $xml->generate_xml('bad'); } 'Verify dies when drug is not an integer';
dies_ok { $result = $xml->generate_medication_xml(); } 'Verify dies when no medication is passed';
dies_ok { $result = $xml->generate_medication_xml('bad'); } 'Verify dies when medication is not an integer';
dies_ok { $result = $xml->generate_medication_xml('9999999999999'); } 'Verify dies when medication is not an integer';
dies_ok { $result = $xml->generate_allergy_xml(); } 'Verify dies when no allergy is passed';
dies_ok { $result = $xml->generate_allergy_xml('bad'); } 'Verify dies when drug is not an integer';

my $db = IBEX::DB->create();
my $medication = get_active_medication($db );
my $medication_site = get_site( $db , $medication->{ usr } ) ;
lives_ok {
  $result = $xml->generate_xml( $medication->{ num }, $medication_site );
}
'Call IBEX::AlgMed::XML with valid medication IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1) } 'Verify valid XML was returned';
is ($xml_hash->{medication}->{ id }, $medication->{ num }, 'Verify id exists');
is ($xml_hash->{medication}->{ inactive_user }, undef, 'Verify inactive_user does not exist');

lives_ok {
  $result = $xml->generate_medication_xml( $medication->{ num }, $medication_site );
}
'Call IBEX::AlgMed::XML with valid medication IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1) } 'Verify valid XML was returned';
is ($xml_hash->{medication}->{ id }, $medication->{ num }, 'Verify id exists');
foreach my $action (keys %{ IBEX::AlgMed::XML::ACTION_VALUES() }) {
  lives_ok { $result = $xml->generate_xml( $medication, $medication_site  , $action ) } "Calling generate_xml with medication and action $action";
  lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1) } 'Verify valid XML was returned';
  is ($xml_hash->{medication}->{ action }, IBEX::AlgMed::XML::ACTION_VALUES()->{ $action }, sprintf("Verify action is set correctly '%s'", $xml_hash->{medication}->{ action }));
}

$medication = get_inactive_medication($db );
$medication_site = get_site( $db , $medication->{ usr } ) ;
lives_ok {
  $result = $xml->generate_xml( $medication->{ num }, $medication_site );
}
'Call IBEX::AlgMed::XML with valid medication IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1) } 'Verify valid XML was returned';
is ($xml_hash->{medication}->{ id }, $medication->{ num }, 'Verify id exists');
ok ( defined $xml_hash->{medication}->{ inactive_user }, 'Verify inactive_user does exist');

my $allergy = get_active_allergy($db );
my $allergy_site = get_site( $db , $allergy->{ usr } ) ;
lives_ok {
  $result = $xml->generate_xml( $allergy->{ num }, $allergy_site );
}
'Call IBEX::AlgMed::XML with valid allergy IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1 ) } 'Verify valid XML was returned';
is ($xml_hash->{allergy}->{ id }, $allergy->{ num }, 'Verify id exists');
is ($xml_hash->{allergy}->{ inactive_user }, undef, 'Verify inactive_user does not exist');

lives_ok {
  $result = $xml->generate_allergy_xml( $allergy->{ num }, $allergy_site );
}
'Call IBEX::AlgMed::XML with valid allergy IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1 ) } 'Verify valid XML was returned';
is ($xml_hash->{allergy}->{ id }, $allergy->{ num }, 'Verify id exists');

foreach my $action (keys %{ IBEX::AlgMed::XML::ACTION_VALUES() }) {
  lives_ok { $result = $xml->generate_xml( $allergy, $allergy_site  , $action ) } "Calling generate_xml with medication and action $action";
  lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1) } 'Verify valid XML was returned';
  is ($xml_hash->{allergy}->{ id }, $allergy->{ num }, 'Verify id exists');
  is ($xml_hash->{allergy}->{ action }, IBEX::AlgMed::XML::ACTION_VALUES()->{ $action }, sprintf("Verify action is set correctly '%s'", $xml_hash->{allergy}->{ action }));
}

$allergy = get_inactive_allergy($db );
$allergy_site = get_site( $db , $allergy->{ usr } ) ;
lives_ok {
  $result = $xml->generate_xml( $allergy->{ num }, $allergy_site );
}
'Call IBEX::AlgMed::XML with valid allergy IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1 ) } 'Verify valid XML was returned';
is ($xml_hash->{allergy}->{ id }, $allergy->{ num }, 'Verify id exists');
ok (defined $xml_hash->{allergy}->{ inactive_user }, 'Verify inactive_user does exist');

delete $allergy->{ usr };
lives_ok {
  $result = $xml->generate_xml( $allergy, $allergy_site );
}
'Call IBEX::AlgMed::XML with valid allergy IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1 ) } 'Verify valid XML was returned';
is ($xml_hash->{allergy}->{ id }, $allergy->{ num }, 'Verify id exists');

$allergy->{ usr } = 99999999999;
lives_ok {
  $result = $xml->generate_xml( $allergy, $allergy_site );
}
'Call IBEX::AlgMed::XML with valid allergy IBEX.alg num';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1 ) } 'Verify valid XML was returned';


$allergy = get_allergy_default_user($db );
$allergy_site = get_site( $db , $allergy->{ usr } ) ;
lives_ok {
  $result = $xml->generate_xml( $allergy->{ num }, $allergy_site );
}
'Call IBEX::AlgMed::XML with valid allergy IBEX.alg num that has usr = 0';
lives_ok { $xml_hash = $simple->XMLin($result, KeepRoot => 1 ) } 'Verify valid XML was returned';
is ($xml_hash->{allergy}->{ id }, $allergy->{ num }, 'Verify id exists');
is_deeply($xml_hash->{allergy}->{ entry_user },{
  'first' => 'System',
  'num' => '0',
  'content' => 'System, System',
  'last' => 'System',
  'init' => 'System'
  }, 'Verify entry_user contains default values');


sub check_trigger_value {
  my ( $xml, $action ) = @_;

  # create object
  my $simple = new XML::Simple;

  # read XML file
  my $data;
  lives_ok { $data = $simple->XMLin($xml) }
  'Verify XML is valid XML document.';

  return 1;
}

sub get_active_medication {
  my $db = shift;

  my $query = "select top 1 * from alg where type = 'M' and status = 'A' and drug <> ''";
  return $db->select_row($query);
}

sub get_inactive_medication {
  my $db = shift;

  my $query = "select top 1 * from alg where type = 'M' and status = 'I' and rxcui <> '' and form_id <> ''";
  return $db->select_row($query);
}

sub get_active_allergy {
  my $db = shift;

  my $query = "select top 1 * from alg where type = 'A' and status = 'A' and rxcui <> '' and alg_drug_id <> ''";
  return $db->select_row($query);
}

sub get_inactive_allergy {
  my $db = shift;

  my $query = "select top 1 * from alg where type = 'A' and status = 'I' and drug = '' and rxcui <> ''";
  return $db->select_row($query);
}

sub get_allergy_default_user {
  my $db = shift;

  my $query = "select * from alg where type = 'A'  and usr = 0";
  return $db->select_row($query);
}

sub get_site {
  my ($db, $usr) = @_;
  
  my $query = "select site from drs where num = ?";
  return $db->select_row($query, $usr)->{ site };
}
