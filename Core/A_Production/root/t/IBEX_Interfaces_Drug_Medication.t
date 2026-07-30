#!/usr/bin/perl
use strict;

BEGIN {
  use File::Spec;
  use File::Basename;
  use Data::Dumper;

  my @directories = File::Spec->splitdir( File::Spec->rel2abs(__FILE__) );
  my $root = join( '\\', @directories[ 0 .. scalar(@directories) - 5 ] );

  # Include required modules directories
  #use lib sprintf '%s\root\IBEX', $root;

  push @INC, sprintf( '%s\root',             $root );
  push @INC, sprintf( '%s\root\t',           $root );
  push @INC, sprintf( '%s\link\pie',         $root );
  push @INC, sprintf( '%s\link\pie\modules', $root );

  #use lib sprintf '%s\root\IBEX\t', ROOT;
  #use lib "$root/root/IBEX/t";
  #use lib "$root/link/pie";

}

use constant {
  SUCCESS => 1,
  FAILURE => 0,
  TRUE    => 1,
  FALSE   => 0,
};

use Test::More qw(no_plan);
use Test::Exception;

use_ok('IBEX::AlgMed');
use_ok('IBEX::CodeSystem::Searcher');

use_ok('IBEX::Interfaces::Drug');
use_ok('IBEX::Interfaces::Drug::Medication');

my %default_arguments = (
  %{ IBEX::Interfaces::Drug::DEFAULT_ARGUMENTS() },
  %{ IBEX::Interfaces::Drug::Medication::DEFAULT_ARGUMENTS() }
);

my $medication;
ok(
  $medication = IBEX::Interfaces::Drug::Medication->new(),
  'Creating IBEX::Interfaces::Drug::Medication object (defaults)'
);
ok( check_arguments( $medication, {} ), 'Checking default arguments' );

my $arguments_test = get_test_arguments();
my $arguments      = {};
foreach my $key ( sort keys %default_arguments ) {
  $arguments->{ $key } = $arguments_test->{ $key };
  my $arguments_string = join( ',', sort keys %{ $arguments } );
  ok( $medication = IBEX::Interfaces::Drug::Medication->new($arguments),
    "Creating IBEX::Interfaces::Drug::Medication object (Arguments: $arguments_string)" );
  ok( check_arguments( $medication, $arguments ), 'Checking Arguments' );
}

my @properties = keys %default_arguments;
foreach my $property ( sort @properties ) {
  my $original = $arguments->{ $property };
  my $parsed   = $medication->$property();
  my $message  = "Verifying IBEX::Interfaces::Drug::Medication->%s() value: %s";
  cmp_ok( $original, 'eq', $parsed, sprintf( $message, $property, $parsed ) );
}

ok(
  $medication = IBEX::Interfaces::Drug::Medication->new(),
  'Creating IBEX::Interfaces::Drug::Medication object (defaults)'
);
my $setter_values = get_test_arguments();
foreach my $property ( sort @properties ) {
  my $value   = $setter_values->{ $property };
  my $message = 'Setting value IBEX::Interfaces::Drug::Medication->%s(%s)';
  lives_ok { $medication->$property($value) }
  sprintf( $message, $property, $value );

  my $parsed = $medication->$property();
  $message = 'Verifying IBEX::Interfaces::Drug::Medication->%s() value: %s';
  cmp_ok(
    $value, 'eq', $parsed,
    sprintf( $message,
      $property, is_blank($parsed) ? 'EMPTY STRING' : $parsed )
  );
}
dies_ok { $medication->action('INVALID VALUE') }
"Verifying action only accepts 'A' and 'I'";
dies_ok { $medication->write_to_chart('INVALID VALUE') }
"Verifying write_to_chart only accepts 'Y' and 'N'";

my $algmed_hash;
lives_ok { $algmed_hash = $medication->algmed_hash }
'Calling IBEX::Interfaces::Drug::Medication->algmed_hash()';
my %algmed_hash_map = (
  %{ IBEX::Interfaces::Drug::ALGMED_HASH() },
  %{ IBEX::Interfaces::Drug::Medication::ALGMED_HASH() }
);
foreach my $key ( sort keys %algmed_hash_map ) {
  my $property = $algmed_hash_map{ $key };
  my $original = $medication->$property();
  my $parsed   = $algmed_hash->{ $key };
  my $message =
'Verifying $algmed_hash->{%s} matches IBEX::Interfaces::Drug::Medication->%s() value: %s';
  cmp_ok( $original, 'eq', $parsed,
    sprintf( $message, $key, $key, $parsed ) );
}

my @test_medications = get_test_medication();
foreach my $test_medication (@test_medications) {
  ok(
    $medication = IBEX::Interfaces::Drug::Medication->new(),
    'Creating IBEX::Interfaces::Drug::Medication object (defaults)'
  );
  foreach my $property ( sort keys %{ $test_medication } ) {
    my $value   = $test_medication->{ $property };
    my $message = 'Setting value IBEX::Interfaces::Drug::Medication->%s(%s)';
    lives_ok { $medication->$property($value) }
    sprintf( $message, $property, $value );

    my $parsed = $medication->$property();
    $message = 'Verifying IBEX::Interfaces::Drug::Medication->%s() value: %s';
    cmp_ok(
      $value, 'eq', $parsed,
      sprintf( $message,
        $property, is_blank($parsed) ? 'EMPTY STRING' : $parsed )
    );

  }
  lives_ok { $medication->populate_drug_columns() }
  "Calling IBEX::Interfaces::Drug::Medication->populate_drug_columns()";

  my $oid    = $test_medication->{ 'vendor_oid' };
  my $system = IBEX::CodeSystem::Searcher::find_by_drug_oid($oid);

  ok( defined $system && $system->isa('IBEX::CodeSystem::Drug'),
    "Getting vendor oid code system ($oid)" );
  if ( defined( my $drug_columns = $system->get_drug_column() ) ) {
    my @columns = split( ',', $drug_columns );
    foreach my $column (@columns) {
      my $drug_id = $test_medication->{ 'entered_drug_id' };
      if ( defined( my $format = $system->get_format() ) ) {
        $drug_id = sprintf $format, $drug_id;
      }
      cmp_ok( $medication->$column(), 'eq', $drug_id,
        sprintf "Verifying drug column was populated correctly" );
    }
  }
}

@test_medications = get_test_medication_ccd();
foreach my $test_medication (@test_medications) {
  ok(
    $medication = IBEX::Interfaces::Drug::Medication->new(),
    'Creating IBEX::Interfaces::Drug::Medication object (defaults)'
  );
  $medication->parse_hie($test_medication);

  if ( defined $test_medication->{ 'check' } ) {
    my %check = %{ $test_medication->{ 'check' } };
    foreach my $property ( sort keys %check ) {
      my $original = $check{ $property };
      my $parsed   = $medication->$property();
      my $message  = 'Verifying IBEX::Interfaces::Drug::Medication->%s() value: %s';
      cmp_ok(
        $original,
        'eq', $parsed,
        sprintf( $message,
          $property, is_blank($parsed) ? 'EMPTY STRING' : $parsed )
      );
    }

    my $system = get_code_system( $check{ 'vendor_oid' } );
    if ( defined $system
      && defined( my $drug_columns = $system->get_drug_column() ) )
    {
      my @columns = split( ',', $drug_columns );

      foreach my $column (@columns) {
        my $parsed  = $medication->$column();
        my $drug_id = $check{ 'entered_drug_id' };
        if ( defined( my $format = $system->get_format() ) ) {
          $drug_id = sprintf $format, $drug_id;
        }
        my $message = 'Verifying IBEX::Interfaces::Drug::Medication->%s() value: %s';
        cmp_ok(
          $drug_id, 'eq', $parsed,
          sprintf( $message,
            $column, is_blank($parsed) ? 'EMPTY STRING' : $parsed )
        );

      }
    }
  }
}

sub get_code_system {
  my $oid = shift;

  return unless defined $oid && $oid =~ /\S/;

  my $system = IBEX::CodeSystem::Searcher::find_by_drug_oid($oid);
  return unless defined $system;
  return unless $system->isa('IBEX::CodeSystem::Drug');

  return $system;

}

sub get_test_arguments {

  my $arguments = {};
  foreach my $key ( keys %default_arguments ) {
    if ( $key eq 'action' ) {
      $arguments->{ $key } = IBEX::AlgMed::INACTIVE();
    }
    elsif ( $key eq 'write_to_chart' ) {
      $arguments->{ $key } = IBEX::Interfaces::Drug::NO();
    }
    else {
      $arguments->{ $key } = generate_random_string(5);
    }

  }

  return $arguments;
}

sub check_arguments {
  my ( $medication, $arguments ) = @_;

  my $result = SUCCESS();
  foreach my $key ( keys %default_arguments ) {
    if ( defined $arguments->{ $key } ) {
      if ( $arguments->{ $key } ne $medication->{ $key } ) {
        print sprintf "MISMATCH ARGUMENT %s: %s ne %s\n", $key,
            $arguments->{ $key }, $medication->{ $key };
        $result = FAILURE();
      }
    }
    elsif ( $default_arguments{ $key } ne $medication->{ $key } ) {
      $result = FAILURE();
    }
  }
  return $result;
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

sub get_test_medication {
  my @medications;
  push @medications,
      {
    'entered_name'    => 'levothyroxine Tab',
    'entered_drug_id' => '6648',
    'vendor'          => 'gcn-seqno',
    'vendor_oid'      => '2.16.840.1.113883.4.64',
      };

  push @medications, {
    'entered_name'    => 'nitrofurantoin (macrocryst25)',
    'entered_drug_id' => '16598',
    'vendor'          => 'multum-main-drug-code',
    'vendor_oid'      => '2.16.840.1.113883.6.311',

  };

  return @medications;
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
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('completed') },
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
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('completed') },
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
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('completed') },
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
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('completed') },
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
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('completed') },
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
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('completed') },
      statusdt        => '201208141514',
      comment         => '',
      dose            => '200',
      route           => 'PO',
      unit            => 'mg',
    },
      };

  return @medications;
}

sub is_blank {
  my $value = shift;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

