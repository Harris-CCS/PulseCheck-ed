# verify access to the program and all modules for DBUpdates.pm

use strict; 
use POESIM;
use TPED::DB;
use File::Path;
use Test::More 'no_plan';
use Data::Dumper;
use IBEX::CodeSystem::Searcher;

my ($site,$instance,$type,$path) = (1,5,'outbound','ccd');

my $VIEW_STDERRS = 0;

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path,$VIEW_STDERRS);  
my $paths  = $kernel->{'paths'};
my $TPATH  = $paths->{'pieroot'}."t\\";

my $heap = $kernel->create_heap('',$path,$site,$instance,$type);
$heap->{'queuelist'}->{'queue'} = $TPATH."\\queue\\";
if (! -d $heap->{'queuelist'}->{'queue'} ) {
	mkpath($heap->{'queuelist'}->{'queue'}) || die "Cannot create queue directory: $!";
}
my @args = $kernel->get_poe_args();

my $module = 'DBUpdates';

use_ok('outbound::'.$module);
my $obj = $module->new();
$obj->{'dbh'} = $dbh;
can_ok($obj,'new');
isa_ok($obj,$module);

my $testibex = 99999999999999;

can_ok($obj,'requeue');
$obj->requeue($heap,$testibex);
ok(-e "$TPATH\\queue\\$testibex","requeue() requeued test ibex");
ok(unlink("$TPATH\\queue\\$testibex"),"requeue() requeued test ibex removed");

can_ok($obj,'_create_sql_insert');

my $hash = {
	'col1' => "o\'reilly",
	'col2' => "odarn",
	'col3' => "who cares"
};

ok($obj->_create_sql_insert($hash,'table') =~ /\Q'o''reilly'/i,"_get_sql_insert() quote ' escaped");

can_ok($obj,'requeue_patients');
my $sourcequeue = $heap->{queuelist}->{sourcequeue} = $TPATH."\\sourcequeue";
mkpath("$sourcequeue") unless( -d "heap->{queuelist}->{sourcequeue}" );
ok( -d "$sourcequeue","created sourcequeue test directory");
my $testfile = 'test_hl7_file.hl7';

$heap->{'files'}->{$testfile}->{'ack'} = 'PE_72';
_create_sourcequeue_file($testfile);

$obj->requeue_patients($heap);
ok(! -e "$sourcequeue\\$testfile","requeue_patients() test file deleted");

$heap->{'files'}->{$testfile}->{'ack'} = 'PE_00';
$obj->requeue_patients($heap);
ok(! exists $heap->{'files'}->{$testfile},"requeue_patients() test file deleted from hash");

$heap->{queuelist}->{queue}                = $TPATH."\\queue";
$heap->{'files'}->{$testfile}->{'ack'}     = 'PE_00';
$heap->{'files'}->{$testfile}->{$testibex} = '';
$obj->requeue_patients($heap);
ok( -e "$heap->{queuelist}->{queue}\\$testibex","requeue_patients() ibex requeue");
ok(unlink("$heap->{queuelist}->{queue}\\$testibex"),"requeue() requeued test ibex removed");

can_ok($obj,'_add_logger_info');
$obj->_add_logger_info('','999999999999',$heap);
ok($kernel->get_update_hl7()->{'message_event'} =~ /\QROUTER (http)/i,"_add_logger_info() message_event update hl7");
ok($kernel->get_update_hl7()->{'site'} == 0,"_add_logger_info() site update hl7");


sub _create_sourcequeue_file {
	my $file = shift;
	open(FO,">$sourcequeue\\$file");
	print FO "\n";
	close FO;
	ok(-e "$sourcequeue\\test_hl7_file.hl7","test file created");
}

can_ok($obj,'process_dbupdates');
can_ok($obj,'update_all');
can_ok($obj,'_update_ack_info');
can_ok($obj,'_update_lynx_billing');
can_ok($obj,'_update_trx_billing');
can_ok($obj,'update_hie_tables');
can_ok($obj,'_update_hie_alg');
can_ok($obj,'_update_hie_meds');

use TestMethods;
$heap->{ 'site' }     = get_test_site(1);
$heap->{ 'acctnum' }  = generate_random_string(10);
$heap->{ 'personid' } = generate_random_string(10);

my @test_allergies = get_test_allergies_ccd();
ok( $obj->_update_hie_alg( $heap, \@test_allergies ), "Adding allergies" );

foreach my $test_allergy (@test_allergies) {
  if ( defined $test_allergy->{ 'check' } ) {
    my $sql =
        sprintf
"SELECT 1 as found FROM hie_alg where acctnum = '%s' and site = '%s' and person = '%s'",
        $heap->{ 'acctnum' }, $heap->{ 'site' }, $heap->{ 'personid' };
    my %check = %{ $test_allergy->{ 'check' } };
    foreach my $property ( sort keys %check ) { 
      $sql .= sprintf ' AND %s = %s', $property,
          $obj->{ 'dbh' }->quote( $check{ $property } );
    }

    my $system = get_code_system( $check{ 'vendor_oid' } );
    if ( defined $system
      && defined( my $drug_columns = $system->get_drug_column() ) )
    {
      my @columns = split( ',', $drug_columns );

      foreach my $column (@columns) {
        my $drug_id = $check{ 'entered_drug_id' };
        if ( defined( my $format = $system->get_format() ) ) {
          $drug_id = sprintf $format, $drug_id;
        }
        $sql .= sprintf " AND %s = %s", $column,
            $obj->{ 'dbh' }->quote($drug_id);
      }
    }
    
    ok(
      entry_exists( $obj->{ 'dbh' }, $sql ),
      "Verifying allergy exists in hie_alg table"
    );
  }
}
my $sql =
    sprintf
"DELETE FROM hie_alg where acctnum = '%s' and site = '%s' and person = '%s'",
    $heap->{ 'acctnum' }, $heap->{ 'site' }, $heap->{ 'personid' };

$dbh->exec_sql($sql); 

my @test_medications = get_test_medication_ccd();
ok( $obj->_update_hie_meds( $heap, \@test_medications ),
  "Adding medications" );

foreach my $test_medication (@test_medications) {
  if ( defined $test_medication->{ 'check' } ) {
    my $sql =
        sprintf
"SELECT 1 as found FROM hie_meds where acctnum = '%s' and site = '%s' and person = '%s'",
        $heap->{ 'acctnum' }, $heap->{ 'site' }, $heap->{ 'personid' };
    my %check = %{ $test_medication->{ 'check' } };
    foreach my $property ( sort keys %check ) {
      $sql .= sprintf ' AND %s = %s', $property,
          $obj->{ 'dbh' }->quote( $check{ $property } );

    }

    my $system = get_code_system( $check{ 'vendor_oid' } );
    if ( defined $system
      && defined( my $drug_columns = $system->get_drug_column() ) )
    {
      my @columns = split( ',', $drug_columns );

      foreach my $column (@columns) {
        my $drug_id = $check{ 'entered_drug_id' };
        if ( defined( my $format = $system->get_format() ) ) {
          $drug_id = sprintf $format, $drug_id;
        }
        $sql .= sprintf " AND %s = %s", $column,
            $obj->{ 'dbh' }->quote($drug_id);
      }
    }

    ok(
      entry_exists( $obj->{ 'dbh' }, $sql ),
      "Verifying medication exists in hie_meds table"
    );
  }
}
my $sql =
    sprintf
"DELETE FROM hie_meds where acctnum = '%s' and site = '%s' and person = '%s'",
    $heap->{ 'acctnum' }, $heap->{ 'site' }, $heap->{ 'personid' };

$dbh->exec_sql($sql); 

sub entry_exists {
  my ( $dbh, $sql ) = @_;

  my $results;
  eval { $results = $dbh->exec_sql($sql); };

  # Log error message
  if ($@) {
    return 0;
  }
  if ( ref($results) eq 'ARRAY' && scalar( @{ $results } ) ) {
    if ( $results->[0]->{ 'found' } eq '1' ) {
      return 1;
    }
  }
  return 0;

}

sub get_test_allergies_ccd {
  my @allergies;
  push @allergies,
      {
    'playingentity' => [
      { 'codesystemname' => 'RXNORM',
        'displayname'    => 'Cephalexin',
        'codesystem'     => '2.16.840.1.113883.6.88',
        'originaltext'   => 'Keflex',
        'code'           => '2231'
      }
    ],
    'status' => {
      'displayname' => 'Active',
      'code'        => 'Status'
    },
    'value'    => [               { 'displayname' => 'Drug Allergy' } ],
    'reaction' => { 'displayname' => '' },
    'severity' => {
      'displayname' => '',
      'code'        => 'M'
    },
    'allergytype' =>
        [ { 'displayname' => 'Propensity to adverse reactions (disorder)' } ],
    'effectivetime' => [ { 'low' => '' } ],
    'check'         => {
      entered_name    => 'Cephalexin',
      entered_drug_id => '2231',
      vendor_oid      => '2.16.840.1.113883.6.88',
      vendor          => 'RXNORM',
      status          => TPED::Drug::STATUS_CODES()->{ uc('Active') },
      statusdt        => '',
      severity        => 'M',
      severity_desc   => '',
      algtype         => 'Propensity to adverse reactions (disorder)',
    },
      };
  push @allergies, {
    'playingentity' => [
      { 'codesystemname' => 'RXNORM',
        'name'           => 'sulfacetamide',
        'displayname'    => undef,
        'codesystem'     => '2.16.840.1.113883.6.88',
        'originaltext'   => 'sulfacetamide',
        'code'           => '10169',
      }
    ],
    'status' => {

      #'displayname' => 'Active',
      'code' => 'Status'
    },
    'value'    => [               { 'displayname' => 'Drug Allergy' } ],
    'reaction' => { 'displayname' => 'reaction' },
    'severity' => {
      'displayname' => 'High',
      'code'        => 'H'
    },
    'allergytype' =>
        [ { 'displayname' => 'Propensity to adverse reactions (disorder)' } ],
    'effectivetime' => [ { 'low' => '1234567891234' } ],
    'check'         => {
      entered_name    => 'sulfacetamide',
      entered_drug_id => '10169',
      vendor_oid      => '2.16.840.1.113883.6.88',
      vendor          => 'RXNORM',
      status          => TPED::Drug::STATUS_CODES()->{ uc('UNKNOWN') },
      statusdt        => '123456789123',
      severity        => 'H',
      severity_desc   => 'High',
      algtype         => 'Propensity to adverse reactions (disorder)',
      sensitive       => 'reaction',
      sensitive_desc  => 'reaction',
    },
  };
  push @allergies,
      {
    'playingentity' => [
      { 'codesystemname' => 'fdbMedNameID',
        'name'           => '',
        'displayname'    => '',
        'codesystem'     => '2.16.840.1.113883.3.567.12.2',
        'originaltext'   => 'Valtrex',
        'code'           => '13216'
      }
    ],
    'status' => {
      'displayname' => 'Active',
      'code'        => 'Status'
    },
    'value'    => [               { 'displayname' => 'Drug Allergy' } ],
    'reaction' => { 'displayname' => '' },
    'severity' => {
      'displayname' => '',
      'code'        => 'L'
    },
    'allergytype' =>
        [ { 'displayname' => 'Propensity to adverse reactions (disorder)' } ],
    'effectivetime' => [ { 'low' => '123456' } ],
    'check'         => {
      entered_name    => 'Valtrex',
      entered_drug_id => '13216',
      vendor_oid      => '2.16.840.1.113883.3.567.12.2',
      vendor          => 'fdbMedNameID',
      statusdt        => '123456',
      algtype         => 'Propensity to adverse reactions (disorder)',
    },
      };

  return @allergies;

}

sub generate_random_string {
  my $length_of_randomstring = shift;

  my @chars = ( 'a' .. 'z', 'A' .. 'Z', '0' .. '9', '_' );
  my $random_string;
  foreach ( 1 .. $length_of_randomstring ) {

    $random_string .= $chars[ rand @chars ];
  }
  return $random_string;
}

sub get_code_system {
  my $oid = shift;

  return unless defined $oid && $oid =~ /\S/;

  my $system = IBEX::CodeSystem::Searcher::find_by_drug_oid($oid);
  return unless defined $system;
  return unless $system->isa('IBEX::CodeSystem::Drug');

  return $system;

}

sub get_test_medication_ccd {
  my @medications;
  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'name'         => 'Haldol Tab',
      'displayname'  => 'Haloperidol',
      'codesystem'   => '2.16.840.1.113883.6.88',
      'originaltext' => 'Haldol Tab',
      'code'         => '5093'
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'Oral',
      'comment'       => '',
      'dose'          => '200',
      'route'         => 'PO'
    },
    'effectivetime' => { 'low'  => '20120814151400' },
    'condition'     => { 'code' => '' },
    'check'         => {
      entered_name    => 'Haloperidol',
      entered_drug_id => '5093',
      vendor_oid      => '2.16.840.1.113883.6.88',
      vendor          => '',
      status          => TPED::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141514',
      comment         => '',
      dose            => '200',
      route           => 'PO',
      unit            => 'mg',
    },
      };
  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'name'         => 'heparin (porcine) Injection',
      'originaltext' => 'heparin (porcine)',
      'code'         => ''
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'IM',
      'comment'       => 'this is a comment',
      'dose'          => '200',
      'route'         => 'IM'
    },
    'effectivetime' => { 'low'  => '20120814153200' },
    'condition'     => { 'code' => '' },
    'check'         => {
      entered_name    => 'heparin (porcine) Injection',
      entered_drug_id => '',
      vendor_oid      => '',
      vendor          => '',
      status          => TPED::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141532',
      comment         => 'this is a comment',
      dose            => '200',
      route           => 'IM',
      unit            => 'mg',
    },
      };
  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'name'         => '',
      'displayname'  => undef,
      'codesystem'   => '2.16.840.1.113883.6.88',
      'originaltext' => 'Tylenol 8 Hour',
      'code'         => '161'
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'Nebulizer',
      'comment'       => '',
      'dose'          => '200',
      'periodunit'    => 'h',
      'periodvalue'   => '12',
      'route'         => 'NEB',
      'precondition'  => 'this is a precondition',
    },
    'effectivetime' => { 'low'  => '20120814153100' },
    'condition'     => { 'code' => '' },
    'check'         => {
      entered_name    => 'Tylenol 8 Hour',
      entered_drug_id => '161',
      vendor_oid      => '2.16.840.1.113883.6.88',
      vendor          => '',
      status          => TPED::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141531',
      comment         => 'this is a precondition',
      dose            => '200',
      route           => 'NEB',
      unit            => 'mg',
    },
      };
  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'codesystemname' => 'gcn-seqno',
      'name'           => 'levothyroxine Tab',
      'displayname'    => 'levothyroxine Tab',
      'codesystem'     => '2.16.840.1.113883.4.64',
      'originaltext'   => 'levothyroxine Tab',
      'code'           => '6648'
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'Oral',
      'comment'       => ' plus a comment',
      'dose'          => '200',
      'route'         => 'PO',
      'precondition'  => 'this is a precondition',
    },
    'effectivetime' => { 'low'  => '20120814151400' },
    'condition'     => { 'code' => '' },
    'check'         => {
      entered_name    => 'levothyroxine Tab',
      entered_drug_id => '6648',
      vendor_oid      => '2.16.840.1.113883.4.64',
      vendor          => 'gcn-seqno',
      status          => TPED::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141514',
      comment         => 'this is a precondition plus a comment',
      dose            => '200',
      route           => 'PO',
      unit            => 'mg',
    },
      };
  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'codesystemname' => 'multum-main-drug-code',
      'name'           => 'nitrofurantoin (macrocryst25)',
      'displayname'    => 'nitrofurantoin (macrocryst25)',
      'codesystem'     => '2.16.840.1.113883.6.311',
      'originaltext'   => 'nitrofurantoin (macrocryst25)',
      'code'           => '16598'
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'Oral',
      'comment'       => '',
      'dose'          => '200',
      'route'         => 'PO'
    },
    'effectivetime' => { 'low'  => '20120814151400' },
    'condition'     => { 'code' => '' }
      };
  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'name'         => 'Unknown OID',
      'displayname'  => 'Unknown OID',
      'codesystem'   => '22.16.840.1.113883.6.311',
      'originaltext' => 'Unknown OID',
      'code'         => '16598'
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'Oral',
      'comment'       => '',
      'dose'          => '200',
      'route'         => 'PO'
    },
    'effectivetime' => { 'low'  => '20120814151400' },
    'condition'     => { 'code' => '' },
    'check'         => {
      entered_name    => 'Unknown OID',
      entered_drug_id => '16598',
      vendor_oid      => '22.16.840.1.113883.6.311',
      vendor          => '',
      status          => TPED::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141514',
      comment         => '',
      dose            => '200',
      route           => 'PO',
      unit            => 'mg',
    },
      };

  push @medications,
      {
    'status'               => { 'code' => 'completed' },
    'manufacturedmaterial' => {
      'name'         => 'No drug id',
      'displayname'  => 'No drug id',
      'codesystem'   => '',
      'originaltext' => 'No drug id',
      'code'         => ''
    },
    'instruction' => {
      'admindoseunit' => 'mg',
      'routename'     => 'Oral',
      'comment'       => '',
      'dose'          => '200',
      'route'         => 'PO'
    },
    'effectivetime' => { 'low'  => '20120814151400' },
    'condition'     => { 'code' => '' },
    'check'         => {
      entered_name    => 'No drug id',
      entered_drug_id => '',
      vendor_oid      => '',
      vendor          => '',
      status          => TPED::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141514',
      comment         => '',
      dose            => '200',
      route           => 'PO',
      unit            => 'mg',
    },
      };

  return @medications;
}


