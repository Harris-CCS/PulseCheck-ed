# Automated tests for IBEX::AdmissionRequestDiagnosis

use strict;
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

use_ok('IBEX::AdmissionRequestDiagnosis');
use_ok('IBEX::DB');
use_ok('IBEX::Org');
use_ok('IBEX::Time');
use_ok('IBEX::Patient');

my $db = IBEX::DB->create();

# Verify constants
my @diagonsis_code_constants =
  qw(ADDITIONAL_DIAGNOSIS PRIMARY_DIAGNOSIS ADMITTING_DIAGNOSIS ADDITIONAL_PROFEE PRIMARY_PROFEE);
foreach my $constant ( sort @diagonsis_code_constants ) {
  $constant = sprintf( 'IBEX::AdmissionRequestDiagnosis::%s', $constant );
  ok( is_valid_constant($constant),
    sprintf "Verifying constant %s", $constant );
}

my @diagonsis_status = qw(ARCHIVED PENDING CANCELLED );
foreach my $constant ( sort @diagonsis_status ) {
  $constant = sprintf( 'IBEX::AdmissionRequestDiagnosis::%s', $constant );
  ok( is_valid_constant($constant),
    sprintf "Verifying constant %s", $constant );
}

my @diagonsis_type_constants = qw(PRIMARY ADDITIONAL ADMITTING);
foreach my $constant ( sort @diagonsis_type_constants ) {
  $constant = sprintf( 'IBEX::AdmissionRequestDiagnosis::%s', $constant );
  ok( is_valid_constant($constant),
    sprintf "Verifying constant %s", $constant );
}

my @other_constants =
  qw(DIAGNOSIS_TYPES PROFEE_TYPES TRIM_DIAGNOSIS_FIELDS ADMISSION_REQUEST_DIAGNOSIS_MAP );
foreach my $constant ( sort @other_constants ) {
  $constant = sprintf( 'IBEX::AdmissionRequestDiagnosis::%s', $constant );
  ok( is_valid_constant($constant),
    sprintf "Verifying constant %s", $constant );
}

# Create test patient
my $site = get_test_site();
my $ibex = get_test_patient({'site' => $site, 'ibex' => IBEX::Time::timestamp()}, 1)->ibex();
ok( $ibex, sprintf "Created test patient: %s", $ibex );

# Create diagnosis (Facility only) for test patient
my $system;
lives_ok { $system = get_random_icd_code_system() } "Finding a coding system";
lives_ok { add_diagnoses( $site, $ibex, $system ) }
  "Adding $system diagonses to IBEX: $ibex";

# Verify diagnosis are returned
my $admission_request_diagnosis;
lives_ok {
  $admission_request_diagnosis = IBEX::AdmissionRequestDiagnosis->new(
    'org' => { site => $site },
    'pat' => { ibex => $ibex },
  );
} "Creating AdmissionRequestDiagnosis Object for IBEX $ibex";

my $diagnoses;
lives_ok { $diagnoses = $admission_request_diagnosis->get_diagnoses() }
  "Getting admitting diagnoses ...";

my $diagnosis_count =
  scalar( keys %{ IBEX::AdmissionRequestDiagnosis::DIAGNOSIS_TYPES() } );
my $message = sprintf(
  'Verifying number diagnoses (%s == %s)',
  scalar( @{ $diagnoses } ),
  $diagnosis_count
);
cmp_ok( scalar( @{ $diagnoses } ), '==', $diagnosis_count, $message );

# Create test PROFEE diagnoses
lives_ok { add_profee_diagnoses( $site, $ibex, $system ) }
  "Adding Profee $system diagonses to IBEX: $ibex";

# Verify all diagnoses (FACILITY AND PROFEE) are returned
lives_ok { $diagnoses = $admission_request_diagnosis->get_diagnoses() }
  "Getting admitting diagnoses ...";

my $profee_count =
  scalar( keys %{ IBEX::AdmissionRequestDiagnosis::PROFEE_TYPES() } );
$message = sprintf(
  'Verifying number diagnoses (%s == %s)',
  scalar( @{ $diagnoses } ),
  $diagnosis_count + $profee_count
);
cmp_ok(
  scalar( @{ $diagnoses } ),        '==',
  $diagnosis_count + $profee_count, $message
);

# Verfiy Option ( profee => 0 ) returns only facility diagnoses
my $options = {
  'type'      => 1,
  'code'      => 1,
  'user'      => 1,
  'profee'    => 0,
  'archived'  => 1,
  'pending'   => 1,
  'cancelled' => 0,
};
lives_ok {
  $diagnoses = $admission_request_diagnosis->get_diagnoses($options);
} "Getting admitting diagnoses (NOT PROFEE)...";

$message = sprintf(
  'Verifying number diagnoses (%s == %s)',
  scalar( @{ $diagnoses } ),
  $diagnosis_count
);
cmp_ok( scalar( @{ $diagnoses } ), '==', $diagnosis_count, $message );

# Change status of two diagosis to test cancelled only and archived only
change_status($diagnoses->[0], $site, $ibex, IBEX::AdmissionRequestDiagnosis::CANCELLED() );
change_status($diagnoses->[1], $site, $ibex, IBEX::AdmissionRequestDiagnosis::ARCHIVED() );

# Verfiy Option ( cancelled => 1 ) returns only canceled diagnoses
$options->{'profee'} = 1;
$options->{'cancelled'} = 1;
$options->{'pending'} = 0;
$options->{'archived'} = 0;
lives_ok {
  $diagnoses = $admission_request_diagnosis->get_diagnoses($options);
} "Getting admitting diagnoses (cancelled only)...";

$message = sprintf(
  'Verifying number diagnoses (1 == %s)',
  scalar( @{ $diagnoses } )
);
cmp_ok( scalar( @{ $diagnoses } ), '==', 1, $message );

# Verfiy Option ( archived => 1 ) returns only archived diagnoses
$options->{'cancelled'} = 0;
$options->{'archived'} = 1;
lives_ok {
  $diagnoses = $admission_request_diagnosis->get_diagnoses($options);
} "Getting admitting diagnoses (archived only)...";

$message = sprintf(
  'Verifying number diagnoses (1 == %s)',
  scalar( @{ $diagnoses } )
);
cmp_ok( scalar( @{ $diagnoses } ), '==', 1, $message );

lives_ok { delete_diagnosis($ibex, $site) } "Deleting test diagnoses.";

sub delete_diagnosis {
    my ($ibex, $site) = @_;
    
    my $sql = q{DELETE from admission_request_diagnosis WHERE site = ? AND ibex = ?};
    $db->execute($sql, $site, $ibex);
    my $err = $db->error();
    if ($err) {
      die "Unable to delete diagnoses - $err";
    }
}


sub change_status {
    my ($diagnosis, $site, $ibex, $status) = @_;
    
    my $sql = q{UPDATE admission_request_diagnosis SET status = ? WHERE site = ? AND ibex = ? AND alienkey = ?};

    $db->execute($sql, $status, $site, $ibex, $diagnosis->{'code'}->{'code'});
    my $err = $db->error();
    if ($err) {
      die "Unable to change status of diagnosis - $err";
    }
}

sub is_valid_constant {
  my $name = shift;

  use constant;
  if ( defined $constant::declared{ $name } ) {
    return 1;
  }
  return;
}

sub add_diagnoses {
  my ( $site, $ibex, $coding_system ) = @_;

  my @diagnosis_types =
    keys %{ IBEX::AdmissionRequestDiagnosis::DIAGNOSIS_TYPES() };
  my $icd_codes =
    get_random_diagnosis_code( $coding_system, scalar @diagnosis_types );

  my $counter         = 0;
  my $doctor_id       = get_random_doctor_id($site);
  my $fake_request_id = get_fake_request_id($site);
  foreach my $type (@diagnosis_types) {

    my $icd_code = $icd_codes->[ $counter++ ];
    $icd_code->{'name'} ||= "$coding_system - $type diagnosis";

    my $sql = <<SQL;
            INSERT INTO admission_request_diagnosis (id, status, site, ibex, service, alienkey, name, add_user, add_timestamp, code_system)
            VALUES ( ?, ?, ?, ?, ?, ?, ?, ?, ?, ? )
SQL
    my @values = (
      $fake_request_id,
      IBEX::AdmissionRequestDiagnosis::PENDING(),
      $site,
      $ibex,
      $type,
      $icd_code->{'code'},
      substr( $icd_code->{'name'}, 0, 80 ),
      $doctor_id,
      substr( IBEX::Time::timestamp(), 0, 12 ),
      $icd_code->{'oid'},
    );

    $db->execute($sql, @values);
    my $err = $db->error();
    if ($err) {
      die "Unable to insert admitting diagnosis for IBEX $ibex - $err. SQL: $sql, params: " . join(',',@values);
    }
  }
}

sub add_profee_diagnoses {
  my ( $site, $ibex, $coding_system ) = @_;

  my @diagnosis_types =
    keys %{ IBEX::AdmissionRequestDiagnosis::PROFEE_TYPES() };
  my $icd_codes =
    get_random_diagnosis_code( $coding_system, scalar @diagnosis_types );

  my $counter         = 0;
  my $doctor_id       = get_random_doctor_id($site);
  my $fake_request_id = get_fake_request_id($site);
  foreach my $type (@diagnosis_types) {

    my $icd_code = $icd_codes->[ $counter++ ];
    $icd_code->{'name'} ||= "$coding_system - $type profee diagnosis";
    
    my $sql = <<SQL;
            INSERT INTO admission_request_diagnosis (id, status, site, ibex, service, alienkey, name, add_user, add_timestamp, code_system)
            VALUES ( ?, ?, ?, ?, ?, ?, ?, ?, ?, ? )
SQL
    my @values = (
      $fake_request_id,
      IBEX::AdmissionRequestDiagnosis::PENDING(),
      $site,
      $ibex,
      $type,
      $icd_code->{'code'},
      substr( $icd_code->{'name'}, 0, 80 ),
      $doctor_id,
      substr( IBEX::Time::timestamp(), 0, 12 ),
      $icd_code->{'oid'},
    );
    
    $db->execute($sql, @values);
    my $err = $db->error();
    if ($err) {
      die "Unable to insert admitting diagnosis for IBEX $ibex - $err. SQL: $sql, params: " . join(',',@values);
    }
  }
}

sub get_fake_request_id {
  my $site = shift;

  my $range   = 1000000;
  my $minimum = 9999999;

  my $id = int( rand($range) ) + $minimum;
  my $sql = "SELECT id FROM admission_request_diagnosis WHERE id = $id and site = '$site'";
  if ( defined $db->select_row($sql)->{ id } ) {
    $id = int( rand($range) ) + $minimum;
    $sql = "SELECT id FROM admission_request_diagnosis WHERE id = $id and site = '$site'";
  }

  return $id;
}

sub get_random_diagnosis_code {
  my ( $coding_system, $quantity ) = @_;

  my $sql = <<SQL;
SELECT   TOP $quantity icd.code, icd.name,
               icd.valid,
               icd.code_system,
               NULLIF (code_systems.oid, '') AS oid
FROM     icd, code_systems
WHERE    icd.code_system IN (SELECT id
                             FROM   code_systems
                             WHERE  display = '$coding_system')
         AND icd.code_system = code_systems.id
         AND code_systems.oid IS NOT NULL
         AND icd.code > ''
ORDER BY NEWID();
SQL

  my @codes;
  while ( defined( my $result = $db->select_rows($sql) ) ) {
    push @codes, $result;
  }

  return \@codes;

}

sub get_random_doctor_id {
  my $site = shift;

  my $sql = <<SQL;
SELECT   TOP 1 num
FROM     drs
WHERE    type = 'D'
         AND status = 'A'
         AND site = $site
ORDER BY NEWID()

SQL

  my $num = $db->select_row($sql)->{ num };
  if ( !$num ) {
    die "Unable to find random doctor id.";
  }

  return $num;
}

sub get_random_icd_code_system {
  my $sql = q{SELECT TOP 1 display FROM code_systems,icd WHERE display LIKE 'ICD%' AND icd.code_system=code_systems.id ORDER BY NEWID()};

  my $system = $db->select_row($sql)->{ display };
  if ( !$system ) {
    die "Unable to find random coding system.";
  }

  return $system;
}
