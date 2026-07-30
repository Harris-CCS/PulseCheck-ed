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
$| = 1;

use Test::More qw(no_plan);
use Test::Exception;

use_ok('IBEX::AlgMed');
use_ok('IBEX::CodeSystem::Searcher');

use_ok('IBEX::Interfaces::Drug');
use_ok('IBEX::Interfaces::Drug::Allergy');

my %default_arguments = (
  %{ IBEX::Interfaces::Drug::DEFAULT_ARGUMENTS() },
  %{ IBEX::Interfaces::Drug::Allergy::DEFAULT_ARGUMENTS() }
);

my $allergy;
ok(
  $allergy = IBEX::Interfaces::Drug::Allergy->new(),
  'Creating IBEX::Interfaces::Drug::Allergy object (defaults)'
);
ok( check_arguments( $allergy, {} ), 'Checking default arguments' );

my $arguments_test = get_test_arguments();
my $arguments      = {};
foreach my $key ( sort keys %default_arguments ) {
  $arguments->{ $key } = $arguments_test->{ $key };
  my $arguments_string = join( ',', sort keys %{ $arguments } );
  ok( $allergy = IBEX::Interfaces::Drug::Allergy->new($arguments),
    "Creating IBEX::Interfaces::Drug::Allergy object (Arguments: $arguments_string)" );
  ok( check_arguments( $allergy, $arguments ), 'Checking Arguments' );
}

my @properties = keys %default_arguments;
foreach my $property ( sort @properties ) {
	$property eq 'reaction' ? $property = 'reaction_code' : $property;
  my $original = $arguments->{ $property };
  my $parsed   = $allergy->$property();
  my $message  = "Verifying IBEX::Interfaces::Drug::Allergy->%s() value: %s";
  cmp_ok( $original, 'eq', $parsed, sprintf( $message, $property, $parsed ) );
}

ok(
  $allergy = IBEX::Interfaces::Drug::Allergy->new(),
  'Creating IBEX::Interfaces::Drug::Allergy object (defaults)'
);
my $setter_values = get_test_arguments();
foreach my $property ( sort @properties ) {
  my $value   = $setter_values->{ $property };
  my $message = 'Setting value IBEX::Interfaces::Drug::Allergy->%s(%s)';
  lives_ok { $allergy->$property($value) }
  sprintf( $message, $property, $value );

  my $parsed = $allergy->$property();
  $message = 'Verifying IBEX::Interfaces::Drug::Allergy->%s() value: %s';
  cmp_ok(
    $value, 'eq', $parsed,
    sprintf( $message,
      $property, is_blank($parsed) ? 'EMPTY STRING' : $parsed )
  );
}
dies_ok { $allergy->action('INVALID VALUE') }
"Verifying action only accepts 'A' and 'I'";
dies_ok { $allergy->write_to_chart('INVALID VALUE') }
"Verifying write_to_chart only accepts 'Y' and 'N'";

my $algmed_hash;
my %algmed_hash_map = (
  %{ IBEX::Interfaces::Drug::ALGMED_HASH() },
  %{ IBEX::Interfaces::Drug::Allergy::ALGMED_HASH() }
);
lives_ok { $algmed_hash = $allergy->algmed_hash };
foreach my $key ( sort keys %algmed_hash_map ) {
  my $property = $algmed_hash_map{ $key };
  my $original = $allergy->$property();
  my $parsed   = $algmed_hash->{ $key };
  my $message =
'Verifying $algmed_hash->{%s} matches IBEX::Interfaces::Drug::Allergy->%s() value: %s';
  cmp_ok( $original, 'eq', $parsed,
    sprintf( $message, $key, $key, $parsed ) );
}

my @test_allergies = get_test_allergies();
foreach my $test_allergy (@test_allergies) {
  ok(
    $allergy = IBEX::Interfaces::Drug::Allergy->new(),
    'Creating IBEX::Interfaces::Drug::Medication object (defaults)'
  );
  foreach my $property ( sort keys %{ $test_allergy } ) {
    my $value   = $test_allergy->{ $property };
    my $message = 'Setting value IBEX::Interfaces::Drug::Allergy->%s(%s)';
    lives_ok { $allergy->$property($value) }
    sprintf( $message, $property, $value );

    my $parsed = $allergy->$property();
    $message = 'Verifying IBEX::Interfaces::Drug::Allergy->%s() value: %s';
    cmp_ok(
      $value, 'eq', $parsed,
      sprintf( $message,
        $property, is_blank($parsed) ? 'EMPTY STRING' : $parsed )
    );

  }
  lives_ok { $allergy->populate_drug_columns() }
  "Calling IBEX::Interfaces::Drug::Allergy->populate_drug_columns()";

  my $oid    = $test_allergy->{ 'vendor_oid' };
  my $system = IBEX::CodeSystem::Searcher::find_by_drug_oid($oid);

  ok( defined $system && $system->isa('IBEX::CodeSystem::Drug'),
    "Getting vendor oid code system ($oid)" );
  if ( defined( my $drug_columns = $system->get_drug_column() ) ) {
    my @columns = split( ',', $drug_columns );
    foreach my $column (@columns) {
      my $drug_id = $test_allergy->{ 'entered_drug_id' };
      if ( defined( my $format = $system->get_format() ) ) {
        $drug_id = sprintf $format, $drug_id;
      }
      cmp_ok( $allergy->$column(), 'eq', $drug_id,
        sprintf "Verifying drug column was populated correctly" );
    }
  }
}


@test_allergies = get_test_allergies_ccd();
foreach my $test_allergy (@test_allergies) {
  ok(
    $allergy = IBEX::Interfaces::Drug::Allergy->new(),
    'Creating IBEX::Interfaces::Drug::Allergy object (defaults)'
  );
  $allergy->parse_hie($test_allergy);

  if ( defined $test_allergy->{ 'check' } ) {
    my %check = %{ $test_allergy->{ 'check' } };
    foreach my $property ( sort keys %check ) {
    	next if $property eq 'comment'; 	# Comment is not populated by parse_hie
      my $original = $check{ $property };
      my $parsed   = $allergy->$property();
      my $message  = 'Verifying IBEX::Interfaces::Drug::Allergy->%s() value: %s';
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
        my $parsed  = $allergy->$column();
        my $drug_id = $check{ 'entered_drug_id' };
        if ( defined( my $format = $system->get_format() ) ) {
          $drug_id = sprintf $format, $drug_id;
        }
        my $message = 'Verifying IBEX::Interfaces::Drug::Allergy->%s() value: %s';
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
  my ( $allergy, $arguments ) = @_;

  my $result = SUCCESS();
  foreach my $key ( keys %default_arguments ) {
    if ( defined $arguments->{ $key } ) {
      if ( $arguments->{ $key } ne $allergy->{ $key } ) {
        print sprintf "MISMATCH ARGUMENT %s: %s ne %s\n", $key,
            $arguments->{ $key }, $allergy->{ $key };
        $result = FAILURE();
      }
    }
    elsif ( $default_arguments{ $key } ne $allergy->{ $key } ) {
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

sub get_test_allergies {
  my @allergies;

  push @allergies,
      {
    'entered_name'    => 'Valtrex',
    'entered_drug_id' => '13216',
    'vendor'          => 'fdbMedNameID',
    'vendor_oid'      => '2.16.840.1.113883.3.567.12.2',
      };

  push @allergies,
      {
    'entered_name'    => 'valACYclovir',
    'entered_drug_id' => '1058693',
    'vendor'          => 'fdbRoutedGenID',
    'vendor_oid'      => '2.16.840.1.113883.3.567.12.5',
      };

  push @allergies,
      {
    'entered_name'    => 'Mesalamine/Facial-Body Wipes',
    'entered_drug_id' => '35675',
    'vendor'          => 'fdbHICL-SEQNO',
    'vendor_oid'      => '2.16.840.1.113883.6.288',
      };

  push @allergies,
      {
    'entered_name'    => 'Heparin Antagonists',
    'entered_drug_id' => '2552',
    'vendor'          => 'fdb-AGID',
    'vendor_oid'      => '2.16.840.1.113883.4.296',
      };

  push @allergies,
      {
    'entered_name'    => 'Timolol',
    'entered_drug_id' => '4741',
    'vendor'          => 'hic-SEQN',
    'vendor_oid'      => '2.16.840.1.113883.4.65',
      };

  push @allergies,
      {
    'entered_name'    => 'Aventyl HCl',
    'entered_drug_id' => 'd00144',
    'vendor'          => 'multum-drug-id',
    'vendor_oid'      => '2.16.840.1.113883.6.314',
      };

  push @allergies,
      {
    'entered_name'    => 'PENICILLINS',
    'entered_drug_id' => '13',
    'vendor'          => 'multum-allergy-category-id',
    'vendor_oid'      => '2.16.840.1.113883.6.313',
      };

  return @allergies;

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
      'code'        => 'SEV'
    },
    'allergytype' =>
        [ { 'displayname' => 'Propensity to adverse reactions (disorder)' } ],
    'effectivetime' => [ { 'low' => '' } ],
    'check'         => {
      entered_name    => 'Cephalexin',
      entered_drug_id => '2231',
      vendor_oid      => '2.16.840.1.113883.6.88',
      vendor          => 'RXNORM',
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('Active') },
      statusdt        => '',
      severity        => 'SEV',
      severity_desc   => '',
      algtype         => 'Propensity to adverse reactions (disorder)',
      comment         => ''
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
      'displayname' => 'Severity',
      'code'        => 'SEV'
    },
    'allergytype' =>
        [ { 'displayname' => 'Propensity to adverse reactions (disorder)' } ],
    'effectivetime' => [ { 'low' => '1234567891234' } ],
    'check'         => {
      entered_name    => 'sulfacetamide',
      entered_drug_id => '10169',
      vendor_oid      => '2.16.840.1.113883.6.88',
      vendor          => 'RXNORM',
      status          => IBEX::Interfaces::Drug::STATUS_CODES()->{ uc('UNKNOWN') },
      statusdt        => '123456789123',
      severity        => 'SEV',
      severity_desc   => 'Severity',
      algtype         => 'Propensity to adverse reactions (disorder)',
      comment        => 'reaction',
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
      'code'        => 'SEV'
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

sub is_blank {
  my $value = shift;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}
