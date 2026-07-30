# verify access to the program and all modules for libcore02.pm
use strict; 
use warnings;
use POESIM;
use TPED::DB;
use Test::More qw(no_plan);
use Test::Exception;

use IBEX::DB;
use IBEX::Org;
use IBEX::Transaction;
use IBEX::FinalDiagnosis;
use TestMethods;

# Set up the Default values
my %TRX = (
 # 'service' is not initialized.  If it is not properly passed, this should fail.
    'name'      => '',
    'qty'       => 1,
    'alienkey'  => '',
    'dispense'  => '',
    'amt'       => 0,
    'face'      => '',
    'svctype'   => 0,
    'apc'       => '',
    'rvu'       => 0,
    'lvlpts'    => 0,
    'cpt'       => '',
    'riskred'   => '',
    'riskgreen' => '',
    'type'      => 'Q'
);

my ($site,$instance,$type,$path) = (1,1,'outbound','ecd');

my $DBH = TPED::DB->new();
my $org = IBEX::Org->new($site);
my $idb = IBEX::DB->create();

my $msg      = '';
my $kernel   = POESIM->new($type,$path);  
my $session  = $kernel;
my $paths    = $kernel->{'paths'};
my $results  = [];
my $pieroot  = $paths->{'pieroot'};
my $ibexroot = $paths->{'ibexroot'};
my $heap       = $kernel->create_heap($msg,$path,$site,$instance,$type);
my $alias_list = $kernel->alias_list();

print "----- VERIFY INITIALIZATION...\n";
is($kernel->alias_list(),'outbound_ecd_1',"Alias List: $alias_list");
is(ref($heap),'HASH', 'Heap is a HASH');
is(ref($kernel),'POESIM', 'Kernel is a HASH');
my @args = $kernel->get_poe_args(); 

$kernel->cleanup();

my $module = 'libcore02.pm';
my $package = 'PIE::OUTBOUND';


require_ok($module);
my $mod = $package->new();
isa_ok($mod,$package);

my $file = "$paths->{'modules'}libcore02.pm";
print "----- FIND ALL SUBROUTINES IN FILE: $file\n";
open (FD, "$file");
my @prgm;
while (<FD>) {
	chomp;
	if ($_ =~ /^\s*sub\s+(\w+)/) {
	  push(@prgm,$1);
	} 
}

print "----- VERIFY ACCESS TO ALL MODULES\n";
foreach my $sub (@prgm) {
	can_ok($mod, "$sub");
}

ok(exists $heap->{'options'}->{'lynx'},"option Lynx is set" );

eval {$mod->get_cptcodes($heap)};
ok(! $@,"get_cptcodes called successfully");
ok(exists $mod->{data}->{temp}->{ftctrin} > 0, "Charge counter exists") ;
ok($mod->{data}->{temp}->{cptcodesctr} == 0, "CPT counter exists");

print "----- TEST SELECT STATEMENT\n";
my $ibex   = POESIM::PATIBEX();
my $sav_site = 1; # $patdata->{'site'} ? $patdata->{'site'} : 1;
my $return;

my $sql = 
"SELECT alienkey FROM trx WHERE site  = $sav_site AND ibex = '$ibex' ".
"AND type = 'Q' AND service = 210 AND face    = 'S' AND status  = 'S' ".
"AND (cr <> 'R' and cr <> 'Y')";

eval {$results = $heap->{dbh}->exec_sql("$sql");};
ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(! $@,"TRX read for $ibex in site $sav_site successful");

eval {$mod->get_svccodes($heap)};
ok(! $@,"get_svccodes called successfully");
ok(exists $mod->{data}->{temp}->{ftctrin} > 0, "Charge counter exists") ;
ok(exists $mod->{data}->{temp}->{svccodesctr}, "SRV counter exists");

$mod->{heap} = $heap;
$mod->{ 'options' }->{ 'icd' }->{ 'val' } = 'Y';

# ---------------------------- CONSTANTS -----------------------------
# Verify get_doctorinfo poplulates the
# $self->{ data }->{ doctors } hashkey
print format_header( 'Verify Constants' ),"\n";
ok(IBEX::FinalDiagnosis::PRIMARY, sprintf ("%s -> %s", 'IBEX::FinalDiagnosis::PRIMARY',IBEX::FinalDiagnosis::PRIMARY) );
ok(IBEX::FinalDiagnosis::ADMITTING, sprintf ("%s -> %s", 'IBEX::FinalDiagnosis::ADMITTING',IBEX::FinalDiagnosis::ADMITTING) );
ok(IBEX::FinalDiagnosis::ADDITIONAL, sprintf ("%s -> %s", 'IBEX::FinalDiagnosis::ADDITIONAL',IBEX::FinalDiagnosis::ADDITIONAL) );
ok(IBEX::FinalDiagnosis::PROFEE, sprintf ("%s -> %s", 'IBEX::FinalDiagnosis::PROFEE',IBEX::FinalDiagnosis::PROFEE) );
ok(IBEX::FinalDiagnosis::FACILITY, sprintf ("%s -> %s", 'IBEX::FinalDiagnosis::FACILITY',IBEX::FinalDiagnosis::FACILITY) );
my @systems = get_icd_code_systems();
foreach my $system (@systems) {
	my $description =  sprintf("Verify constant exists for code system: %s", $system);
	ok(exists PIE::OUTBOUND::CODE_SYSTEM_OPTIONS()->{ $system }, $description);
}

# -------------------------- get_doctorinfo --------------------------
# Verify get_doctorinfo poplulates the
# $self->{ data }->{ doctors } hashkey
print format_header( 'get_doctorinfo' ),"\n";
$mod->{db} =$DBH;
lives_ok { $mod->get_doctorinfo() } 'get_doctorinfo - Populates $self->{ data }->{ doctors }';
ok(defined $mod->{ data }->{ doctors }, '$self->{ data }->{ doctors } is defined' );
cmp_ok( keys %{ $mod->{ data }->{ doctors } }, '>=', 0, '$self->{ data }->{ doctors} contains results');

# ---------------------------- is_lynx -----------------------------
# Verify is_lynx poplulates the correctly reads option table
print format_header( 'is_lynx' ),"\n";

# No (no value defined)
delete $mod->{ 'options' }->{ 'lynx' };
ok(! $mod->is_lynx, 'Not a lynx. No option defined');

# No (value = 'N') 
delete $mod->{ 'is_lynx' };
$mod->{ 'options' }->{ 'lynx' }->{ 'val' } = 'N';
ok(! $mod->is_lynx, "\$self->{ 'options' }->{ 'lynx' }->{ 'val' } = 'N' " );
delete $mod->{ 'is_lynx' };

# Yes (value = 'Y') 
delete $mod->{ 'is_lynx' };
$mod->{ 'options' }->{ 'lynx' }->{ 'val' } = 'Y';
ok( $mod->is_lynx, "\$self->{ 'options' }->{ 'lynx' }->{ 'val' } = 'N' " );

# -------------------------- get_icdcodes --------------------------
# Create diagnosis and verify  get_icdcodes correctly populates
# and indentifies codes
print format_header( 'get_icdcodes' ),"\n";

# Reset fields hashref
$mod->{ 'data' }->{ 'fields' } = {};
my $fields = $mod->{ 'data' }->{ 'fields' };

foreach my $system ( @systems ) {
    
    # Create test patient
    my $site = get_test_site();
    # Force TestMethods sub get_test_patient to use a test site e.g. 255
    my $pat = get_test_patient({'site' => $site}, 1);
    my $ibex = $pat->ibex();

    remove_diagnoses($site, $ibex);
    
    my $doctor = get_random_doctor_id($site);
    my $nurse = get_random_nurse_id($site);
    
    print "### CREATE DIAGNOSES FOR PATIENT: $ibex ###\n";
    my $primary = add_diagnoses( $site, $ibex, $system, $doctor, $nurse );
    
    # Load Patient
    $fields->{ 'patient' } = $pat->get_all_fields();
    
    my $final_diagnosis = IBEX::FinalDiagnosis->new(
    'org' => { site => $fields->{ 'patient' }->{ 'site' } },
    'pat' => { ibex => $fields->{ 'patient' }->{ 'ibex' } }
	);

    # Process each diagnois
    my $diagnoses = $final_diagnosis->get_diagnoses();
    
    my $diagnosis_variable = "\$self->{ 'data' }->{ 'fields' }->{ 'diagnosis' }";
    my $message = sprintf( '%s: get_icdcodes - Populates %s',  $system, $diagnosis_variable);
    lives_ok { $mod->get_icdcodes( {} ) } $message;
    
    $message = sprintf( '%s: %s is defined',  $system, $diagnosis_variable);
    ok(defined $fields->{ 'diagnosis' }, $message );
    $message = sprintf( '%s: %s is ARRAYREF',  $system, $diagnosis_variable);
    cmp_ok( ref( $fields->{ 'diagnosis' } ), 'eq', 'ARRAY', $message );
    
    my $count = scalar @{ $diagnoses };
    $message = sprintf( '%s: %s contains %d values',  $system, $diagnosis_variable, $count);
    cmp_ok( scalar @{ $fields->{ 'diagnosis' } }, '==', $count, $message );
    
    $message = sprintf( '%s: Verify primary diagnosis is defined correctly', $system );
    ok(is_icd_match($primary, $mod->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' } ), $message);
    
    # Reset diagnosis
    clear_diagnoses_data();
    
    print "### ADD PROFEE DIAGNOSES FOR PATIENT: $ibex ###\n";    
    $primary = add_profee_diagnoses( $site, $ibex, $system, $doctor );
    
    # Process each diagnois
    $diagnoses = $final_diagnosis->get_diagnoses();
    
    $message = sprintf( '%s: get_icdcodes - Populates %s',  $system, $diagnosis_variable);
    lives_ok { $mod->get_icdcodes( {} ) } $message;
    
    $message = sprintf( '%s: %s is defined',  $system, $diagnosis_variable);
    ok(defined $fields->{ 'diagnosis' }, $message );
    $message = sprintf( '%s: %s is ARRAYREF',  $system, $diagnosis_variable);
    cmp_ok( ref( $fields->{ 'diagnosis' } ), 'eq', 'ARRAY', $message );
    
    $count = scalar @{ $diagnoses };
    $message = sprintf( '%s: %s contains %d values',  $system, $diagnosis_variable, $count);
    cmp_ok( scalar @{ $fields->{ 'diagnosis' } }, '==', $count, $message );
    
    $message = sprintf( '%s: Verify primary diagnosis is defined correctly', $system );
    ok(is_icd_match($primary, $mod->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' } ), $message);
    
    # Reset diagnosis
    clear_diagnoses_data();
    remove_diagnoses($site, $ibex);
    
}


$site = get_test_site();
# Force TestMethods sub get_test_patient to use a test site e.g. 255
$ibex = get_test_patient({'site' => $site},1)->ibex();

my $greet_time;
lives_ok{ $greet_time= $mod->get_greet_time($site,$ibex)} 'Greet time does not exist';
ok( ! defined $greet_time, 'Greet time is valid' );
lives_ok{ create_greet_time( $site, $ibex ) } 'expecting to live';
lives_ok{ $greet_time = $mod->get_greet_time($site,$ibex) } "Getting greet time";
ok( $greet_time, 'Greet time is valid' );


sub create_greet_time {
  my ( $site, $ibex ) = @_;
  
  # Load Patient
  my $pat = IBEX::Patient->new($ibex);
  my $doctor = get_random_doctor_id($site);
  
  my $gtime = IBEX::Time::timestamp();
  my $mins  = IBEX::Time::diff_minutes( $gtime, $pat->ibex() ) || 1;
  my $trx   = {
    'mins'     => $mins,
    'type'     => 'S',
    'name'     => "Time of Greet",
    'service'  => 1,
    'trxdate'  => $gtime,
    'thrudate' => $pat->ibex(),
  };
  
  my %options;
  $options{nowlr} = 1;

  return IBEX::Transaction::add_transaction( $idb, $site, $pat->ibex(), $doctor,
    $pat, $trx,  \%options );

}

#=== FUNCTION =============================================
#         NAME: clear_diagnoses_data
#  DESCRIPTION: Clears the hashkeys in the libcore2.pm
#               related to diagnoses
#      RETURNS: none
#   PARAMETERS: none
#==========================================================
sub clear_diagnoses_data {

    delete $mod->{'data'}->{'fields'}->{'diagnosis'};
    delete $mod->{'data'}->{'temp'}->{'primary_diagnosis'};
    delete $mod->{'data'}->{'temp'}->{'linkedicds'};
    delete $mod->{'data'}->{'temp'}->{'counts'}
      ->{ $mod->{'options'}->{'icdflag'}->{'val'} };

}

#=== FUNCTION =============================================
#         NAME: is_icd_match 
#  DESCRIPTION: Compare icd values to see if they are a
#               match (only comparse code and type)
#      RETURNS: 1: match undef: no match 
#   PARAMETERS: none
#==========================================================
sub is_icd_match {
    my ( $primary_icd_code, $primary_diagnosis ) = @_;

    if ( $primary_icd_code->{code} ne $primary_diagnosis->{code} ) {
        return;
    }
    elsif ( $primary_icd_code->{type} ne $primary_diagnosis->{type} ) {
        return;
    }

    return 1;
}

#=== FUNCTION =============================================
#         NAME: get_icd_code_systems
#  DESCRIPTION: Returns list of ICD coding systems
#      RETURNS: array of coding systems 
#   PARAMETERS: none
#==========================================================
sub get_icd_code_systems {
    my $sql =
      q{SELECT DISTINCT display FROM code_systems WHERE display LIKE 'ICD%' and display <> 'ICD-10-CA'};
    my $results = $DBH->exec_sql($sql);

    my @systems;
    foreach my $result ( @{$results} ) {
        push @systems, $result->{display};
    }

    return @systems;
}

#=== FUNCTION =============================================
#         NAME: format_header
#  DESCRIPTION: Returns a formated string
#      RETURNS: string 
#   PARAMETERS: string
#==========================================================
sub format_header {
    my $string = shift;
    
    my $max_length = 40;
    my $string_length = length( $string );
    my $padding = ($max_length - $string_length);
    
    return ('-' x $padding) . " $string " . ('-' x $padding);
}

#=== FUNCTION =============================================
#         NAME: add_diagnoses
#  DESCRIPTION: Inserts diagnoses to trx table
#      RETURNS: hashref contain code information
#   PARAMETERS: $site - site ID
#               $ibex - Patient's IBEX number
#               $coding_system - ICD Coding System
#               $doctor - Doctor's ID (will be used
#                 who enter the diagnoses)
#               $nurse - Nurses's ID (will be used
#                 who enter the diagnoses)
#==========================================================
sub add_diagnoses {
    my ( $site, $ibex, $coding_system, $doctor, $nurse ) = @_;

    # Load Patient
    my $pat = IBEX::Patient->new($ibex);

    my @diagnosis_types = keys %{ IBEX::FinalDiagnosis::DIAGNOSIS_TYPES() };
    my $icd_codes =
      get_random_diagnosis_code( $coding_system, scalar @diagnosis_types );
    my $primary;

    my $counter = 0;
    foreach my $type (@diagnosis_types) {

        my $icd_code = $icd_codes->[ $counter++ ];

        my %trx = %TRX;
        $trx{'name'}      = substr( $icd_code->{'name'}, 0, 80 );
        $trx{'service'}   = $type;
        $trx{'alienkey'}  = $icd_code->{'code'};
        $trx{'svctype'}   = $org->get_field('mdvisitsvc');
        $trx{'riskgreen'} = $icd_code->{'oid'};

        # Have admitting diagnosis enter by nurse
        my $enter_by = $doctor;
        if ( IBEX::FinalDiagnosis::ADMITTING_DIAGNOSIS eq $type ) {
            $enter_by = $nurse;
        }

        if ( IBEX::FinalDiagnosis::PRIMARY_DIAGNOSIS eq $type ) {
            $icd_code->{'type'} =
              PIE::OUTBOUND::BILL_TYPE()->{IBEX::FinalDiagnosis::FACILITY};
            $primary = $icd_code;
        }

        my %options;
        $options{nowlr} = 1;

        if (
            !IBEX::Transaction::add_transaction(
                $idb, $site, $ibex, $enter_by, $pat->get_all_fields(), \%trx,
                \%options
            )
          )
        {
            die "Unable to enter transaction\n";
        }

    }

    return $primary;

}

#=== FUNCTION =============================================
#         NAME: add_profee_diagnoses
#  DESCRIPTION: Inserts profee diagnoses to trx table
#      RETURNS: hashref contain code information
#   PARAMETERS: $site - site ID
#               $ibex - Patient's IBEX number
#               $coding_system - ICD Coding System
#               $doctor - Doctor's ID (will be used
#                 who enter the diagnoses)
#==========================================================
sub add_profee_diagnoses {
    my ( $site, $ibex, $coding_system, $doctor ) = @_;

    # Load Patient
    my $pat = IBEX::Patient->new($ibex);

    my @diagnosis_types = keys %{ IBEX::FinalDiagnosis::PROFEE_TYPES() };
    my $icd_codes =
      get_random_diagnosis_code( $coding_system, scalar @diagnosis_types );
   
    my $primary;
    my $counter = 0;
    foreach my $type (@diagnosis_types) {

        my $icd_code = $icd_codes->[ $counter++ ];

        my %trx = %TRX;
        $trx{'name'}      = substr( $icd_code->{'name'}, 0, 80 );
        $trx{'service'}   = $type;
        $trx{'alienkey'}  = $icd_code->{'code'};
        $trx{'svctype'}   = $org->get_field('mdvisitsvc');
        $trx{'riskgreen'} = $icd_code->{'oid'};

        # Have admitting diagnosis enter by nurse
        if ( IBEX::FinalDiagnosis::PRIMARY_PROFEE eq $type ) {
            $icd_code->{'type'} =
              PIE::OUTBOUND::BILL_TYPE()->{IBEX::FinalDiagnosis::PROFEE};
            $primary = $icd_code;
        }

        my %options;
        $options{nowlr} = 1;

        if (
            !IBEX::Transaction::add_transaction(
                $idb, $site, $ibex, $doctor, $pat->get_all_fields(), \%trx,
                \%options
            )
          )
        {
            die "Unable to enter transaction\n";
        }

    }

    return $primary;

}

#=== FUNCTION =============================================
#         NAME: get_random_diagnosis_code
#  DESCRIPTION: Selects random diagnosis codes using
#               a certain coding system 
#      RETURNS: hashref contain code information
#   PARAMETERS: $coding_system - coding system ID
#               $quantity - Number of codes to return
#==========================================================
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
ORDER BY NEWID();
SQL

    my $results = $DBH->exec_sql($sql);

    return $results;

}

#=== FUNCTION =============================================
#         NAME: get_random_ibex_without_diagnoses
#  DESCRIPTION: Selects a patient who has been entered
#               in the hst table in the last 6 months
#               who has no diagnoses
#      RETURNS: ibex number
#   PARAMETERS: $site - Site ID
#==========================================================
sub get_random_ibex_without_diagnoses {
    my $site = shift;

    my $epoch = time - ( ( ( ( 60 * 60 ) * 24 ) * 30 ) * 6 );
    my $year  = ( localtime($epoch) )[5];
    my $date  = ( $year + 1900 ) . "0101010101";

    my $service_ids = join ',',
      keys %{ IBEX::FinalDiagnosis::DIAGNOSIS_TYPES() },
      keys %{ IBEX::FinalDiagnosis::PROFEE_TYPES() };

    my $sql = <<SQL;
SELECT TOP 1 ibex
FROM   hst
WHERE  ibex NOT IN ( SELECT DISTINCT ibex
                     FROM   trx
                     WHERE  type = 'Q'
                            AND status = 'A'
                            AND site = '$site'
                            AND service IN ( $service_ids ))
       AND ibex > $date
       AND site = '$site'
ORDER BY NEWID()
SQL

    my $results = $DBH->exec_sql($sql);
    if ( !scalar @{$results} ) {
        die "Unable to find random ibex without any diagnoses.";
    }

    return $results->[0]->{ibex};
}

#=== FUNCTION =============================================
#         NAME: get_random_doctor_id
#  DESCRIPTION: Selects a doctor randomly and return
#               his/her num
#      RETURNS: num
#   PARAMETERS: $site - Site ID
#==========================================================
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

    my $results = $DBH->exec_sql($sql);
    if ( !scalar @{$results} ) {
        die "Unable to find random nurse id.";
    }

    return $results->[0]->{num};
}

#=== FUNCTION =============================================
#         NAME: get_random_nurse_id
#  DESCRIPTION: Selects a nurse randomly and return
#               his/her num
#      RETURNS: num
#   PARAMETERS: $site - Site ID
#==========================================================
sub get_random_nurse_id {
    my $site = shift;

    my $sql = <<SQL;
SELECT   TOP 1 num
FROM     drs
WHERE    type = 'N'
         AND status = 'A'
         AND site = $site
ORDER BY NEWID()

SQL
    my $results = $DBH->exec_sql($sql);

    if ( !scalar @{$results} ) {
        die "Unable to find random nurse id.";
    }

    return $results->[0]->{num};
}

#=== FUNCTION =============================================
#         NAME: remove_diagnoses
#  DESCRIPTION: Removes diagnoses from trx table using
#               patients ibex number
#      RETURNS: array of results
#   PARAMETERS: $elements - number of random elements to
#               	select
#               @array - array of elements
#==========================================================
sub remove_diagnoses {
    my $site = shift;
    my $ibex = shift;
    my $service_ids = shift;
    
    # If no service ids are defined, use default of all
    # types
    if (! defined $service_ids ) {
	$service_ids = join ',',
          keys %{ IBEX::FinalDiagnosis::DIAGNOSIS_TYPES() },
          keys %{ IBEX::FinalDiagnosis::PROFEE_TYPES() };
    }

    my $sql = <<SQL;
DELETE trx
WHERE  ibex = '$ibex'
       AND type = 'Q'
       AND status = 'A'
       AND site = '$site'
       AND service IN ( $service_ids );
SQL

    my $results = $DBH->exec_sql($sql);

}
