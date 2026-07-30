# verify access to the program and all modules for adt_core.pm

use strict;
use SETENV;
use TPED;
use POESIM;
use TPED::Patient;
use IBEX::AlgMed::Allergies;
use TPED::Drug::Allergy;
use TPED::Drug::Medication;
use Data::Dumper;
use Test::More 'no_plan';

use constant FAIL => 0;
use constant SUCCESS => 1;
use constant ALLERGY => 'A';
use constant MEDICATION => 'M';

my ($site,$instance,$type,$path) = (1,1,'inbound','adt');
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};
my $msg    = _get_msg();
my $heap   = $kernel->create_heap($msg,$path,$site,$instance,$type);

my $mod;

use_ok('strict');
use_ok('corelib');
use_ok('TPED::DB');
use_ok('IBEX::DB');
use_ok('libcore01');
use_ok('File::Copy');
use_ok('Time::Local');
use_ok('XML::Simple');
use_ok('Fcntl');
use_ok('IBEX::AlgMed');
use_ok('adt_core');
eval{$mod = adt_core->new();};
ok($@, 'adt_core::new() paths check');
$mod = adt_core->new($paths);
isa_ok($mod,'adt_core');

my $file = "$paths->{'modules'}adt_core.pm";
print "----- FIND ALL SUBROUTINES IN FILE: $file\n";
open (FD, "$file");
my @prgm;
no strict "refs";
while (<FD>) {
	chomp;
	if ($_ =~ /^\s*sub\s+(\w+)/) {
	  push(@prgm,$1);
	} 
}
use strict "refs";

print "----- VERIFY ACCESS TO ALL MODULES\n";
foreach my $sub (@prgm) {
	can_ok($mod, "$sub");
}               
     
my $string = $mod->space_val("this line' is a test");
is($string,"this line' is a test","The space_val routine is ok");
isnt($string,"this mary is a test","The string is not ok but passes");

print "---- Test STR subroutine \n";
my $sqlfields = ();
my $sqlvalues = ();

eval{
($sqlfields,$sqlvalues) = $mod->str("Pulse'", "Pulsing", "first name", "test again","Y", $sqlfields,$sqlvalues );
};
ok(!$@, 'str() test passed');

is(@{$sqlfields}->[0],"first name = ?","The sqlfields returned from str subroutine is ok");
is(@{$sqlvalues}->[0],"Pulse'","The sqlvalues retruned from str subroutine is ok");

$mod->{ 'msh_site' } = 1;
$mod->{ 'options' }  = $heap->{ 'options' };
$mod->{ 'fields' }->{ 'patient' }->{ 'acctnum' } = 'TESTACCTNUM';
$mod->{ 'root' } = TPED::LOCALROOT();
my $algmed_file = TPED::LOCALROOT() . 'link' . $IBEX::DIR . 'alg' . $IBEX::DIR . '1_TESTACCTNUM.txt';

my $alg_object = get_file_entry( ALLERGY() );
eval{
  $mod->write_allergies_medications( get_file_entry( ALLERGY() ) );
};
if ($@) {
  ok($@, 'write_allergies_medications() allergy error: '.$@);
}
ok( validate_entry( $algmed_file, ALLERGY(),$alg_object ), "Triage AlgMed file Allergy entry" );
unlink( $algmed_file );


my $med_object = get_file_entry( MEDICATION() );
eval{
  $mod->write_allergies_medications( get_file_entry( MEDICATION() ) );
};
if ($@) {
  ok($@, 'write_allergies_medications() medication error: '.$@);
}
ok( validate_entry( $algmed_file, MEDICATION(),$med_object ), "Triage AlgMed file Medication entry" );
unlink( $algmed_file );

diag("Allergy build tests");
for my $algtest ( @ { _get_allergy_test_data() } ) {
  $mod->{ 'options' }->{ 'allergycode' }->{ 'val' } = $algtest->{ 'allergycode' };
  $mod->_create_code_system_oid_map($heap);  
  my $array = $mod->build_allergies_medications( [ $algtest ], [] );
  ok( $array->[ 0 ]->{ 'vendor_oid' } == $algtest->{ 'match_vendor_oid' }, "OID lookup - " . $algtest->{ 'match_vendor_oid' } . ' - ' . 'CAT TYPE: ' . $algtest->{ 'cat_type' } ); 
  ok( $array->[ 0 ]->{ 'entered_drug_id' } == $algtest->{ 'code' }, "Entered drug id - " . $algtest->{ 'code' } ); 
}

diag("Medication build tests");
for my $medtest ( @ { _get_medication_test_data() } ) {
  $mod->{ 'options' }->{ 'allergycode' }->{ 'val' } = $medtest->{ 'allergycode' };
  $mod->_create_code_system_oid_map($heap);   
  my $array = $mod->build_allergies_medications( [], [ $medtest ] );
  ok( $array->[ 0 ]->{ 'vendor_oid' } == $medtest->{ 'match_vendor_oid' }, "OID lookup - " . $medtest->{ 'match_vendor_oid' } . ' - ' . 'TYPE CODE: ' . $medtest->{ 'type_code' } ); 
  ok( $array->[ 0 ]->{ 'entered_drug_id' } == $medtest->{ 'code' }, "Entered drug id - " . $medtest->{ 'code' } ); 
}

sub _get_allergy_test_data {

  return [
    {
     'code'             => '6301',
     'cat_type'         => '99DNID',
     'name'             => 'Drisdol',
     'allergycode'      => 'fdb',
     'match_vendor_oid' => '2.16.840.1.113883.3.567.12.2',
   },
    {
     'code'             => '10117',
     'cat_type'         => '99HICL',
     'name'             => 'Valtrex',
     'allergycode'      => 'fdb',
     'match_vendor_oid' => '2.16.840.1.113883.6.288',
   },
    {
     'code'             => '863',
     'cat_type'         => '99HIC',
     'name'             => 'Phosphorus',
     'allergycode'      => 'fdb',
     'match_vendor_oid' => '2.16.840.1.113883.4.65',
   },
    {
     'code'             => '863',
     'cat_type'         => '99AGID',
     'name'             => 'Heparin Antagonists',
     'allergycode'      => 'fdb',
     'match_vendor_oid' => '2.16.840.1.113883.4.296',
   },
    {
     'code'             => '01058693',
     'cat_type'         => 'ATESTRHICL',
     'name'             => 'valACYclovir',
     'allergycode'      => 'fdb',
     'match_vendor_oid' => '2.16.840.1.113883.3.567.12.5',
   },
    {
     'code'             => '00185012201',
     'cat_type'         => 'NDC',
     'name'             => 'nitrofurantoin',
     'allergycode'      => 'ndc',
     'match_vendor_oid' => '2.16.840.1.113883.6.69',
   },
    {
     'code'             => '73645',
     'cat_type'         => 'RXNORM',
     'name'             => 'Valtrex',
     'allergycode'      => 'rxnorm',
     'match_vendor_oid' => '2.16.840.1.113883.6.88',
   },
    {
     'code'             => 'd00022',
     'cat_type'         => 'MDRUG',
     'name'             => 'Coumadin',
     'allergycode'      => 'dnum',
     'match_vendor_oid' => '2.16.840.1.113883.6.314',
   },
    {
     'code'             => '3',
     'cat_type'         => 'MCAT',
     'name'             => 'Coumadin',
     'allergycode'      => 'dnum',
     'match_vendor_oid' => '2.16.840.1.113883.6.313',
   },   
  ];
    
}

sub _get_medication_test_data {

  return [
    {
     'code'             => '00338087302',
     'type_code'         => 'NDC',
     'name'             => 'Sodium Chloride, Injectable',
     'allergycode'      => 'ndc',
     'match_vendor_oid' => '2.16.840.1.113883.6.69',
   },
    {
     'code'             => '73645',
     'type_code'         => 'RXNORM',
     'name'             => 'Valtrex',
     'allergycode'      => 'rxnorm',
     'match_vendor_oid' => '2.16.840.1.113883.6.88',
   },
    {
     'code'             => '009433',
     'type_code'         => 'GCNSEQNO',
     'name'             => 'nitrofurantoin',
     'allergycode'      => 'fdb',
     'match_vendor_oid' => '2.16.840.1.113883.4.64',
   },
    {
     'code'             => '500022',
     'type_code'         => 'MMDRUG',
     'name'             => 'Coumadin',
     'allergycode'      => 'dnum',
     'match_vendor_oid' => '2.16.840.1.113883.6.311',
   },

  ];
}

sub validate_entry {
  my ( $file, $type, $orig_object) = @_;

  my $fh;
  unless( open($fh,"$file") ) {
  	print STDOUT " not able to open $file\n";
    return undef;
  }
  
 my $comp_object;
  	  while (<$fh>) {
	    chomp();
            my @values = split( /\|/, $_ );
            $comp_object =
             $values[0] eq IBEX::AlgMed::ALLERGIES
             ? TPED::Drug::Allergy->new()
             : TPED::Drug::Medication->new();
	          $comp_object->parse_algmed_file(@values);
          }
           
  if ($type eq 'A') { 
  foreach my $property (TPED::Drug::Allergy::ALGMED_FILE_ORDER ) {
      next if (!defined $property);
      if ($orig_object->[0]->$property() ne $comp_object->$property() ) {
      	return FAIL;
      }
    }
  }  	
  
  if ($type eq 'M') { 
  	foreach my $property (TPED::Drug::Medication::ALGMED_FILE_ORDER ) {	
      next if (!defined $property);	
      if ($orig_object->[0]->$property() ne $comp_object->$property() ) { 	
      	return FAIL;
      }
    }
  }  	

  close $fh;

  return SUCCESS;
}

sub get_file_entry {
  my $type = shift;

  if ($type eq ALLERGY()) {
    ## Set TPED::Drug::Allergy object properties
    ##
    my $allergy = TPED::Drug::Allergy->new( drug_database => '' );
    $allergy->comment( 'cmt' );
    $allergy->entered_drug_id( '1234');
    $allergy->entered_name( 'name' );
    $allergy->entered_parent_id( 'parent_code' );
    $allergy->entered_parent_name( 'parent_name' );
    $allergy->parent_vendor( 'RXNORM'  );
    $allergy->parent_vendor_oid( '2.16.840.1.113883.6.88' );
    $allergy->reaction_name( 'reaction' );
    $allergy->severity( 'severity' );
    $allergy->source( 'source' );
    $allergy->status( 'action' );
    $allergy->vendor( 'cat_type' );
    $allergy->vendor_oid( '1.2.3.4' );

    my @allergies;
    push @allergies,$allergy;
    return \@allergies;
  }
  
 
  if ($type eq MEDICATION()) {
  	# Set the TPED::Drug::Medication object property
    #
    my $medication = TPED::Drug::Medication->new( drug_database => '' );
    $medication->unit( 'units' );
    $medication->sched( 'schedule' );
    $medication->entered_drug_id( 'code' );
    $medication->entered_name( 'name' );
    # The comment mapped field in libcore01 is reaction
    $medication->comment( 'reaction' );
    $medication->dose( 'dose' );
    $medication->route( 'route' );
    $medication->taken( 'last_taken' );
    $medication->status( 'action' );
    $medication->vendor( 'type_code' );
    $medication->vendor_oid( '1.2.3.4' );
  
    my @medications;
    push @medications,$medication;
    return \@medications;   
  }  
}

sub _get_msg {

	my $msg .= 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3'."\x0D";
	$msg .= 'EVN|A04|20100101010101'."\x0D";
	$msg .= 'PID||PID1|MRN0101^^^^MR~corid1234|PID12345|ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||ACCT0101^^^B|111220101'."\x0D";
	return $msg;
}

## Test HL7 2.x message map
##
sub _get_hl7_mapping {

  my $hash = { 'problem' => [ {
    'comment'        => 'a test comment',
    'actioncode'     => 'AD',
    'onsetdate'      => '201101',
    'actiondate'     => '',
    'resolutiondate' => '201102',
    'codesource'     => '2.16.840.1.113883.6.103',
    'instanceid'     => 'TESTADTEXTID',
    'code'           => '824.2',
    'episodeid'      => 'TESTADTEPISODE',
    'statussystem'   => '2.16.840.1.113883.6.96',
    'statusdisplay'  => 'Resolved',
    'statuscode'     => '413322009',
    'description'    => 'Ankle fracture - lateral malleous, closed'  } ] } ;

 return $hash;

}
