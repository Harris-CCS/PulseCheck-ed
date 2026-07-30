#################################################################
#                                                               #
#                        lib11.t                                #
#                                                               #
#   This program uses the Test::More module to test the         #
#   socketinfo and socket_listen modules.                       #
#                                                               #
#   1. Test that use lib40 was successful                       #
#   2. Test that Win32::ODBC was successful                     #
#   3. Test that database was opened                            #
#   4. Test that server IP was retrieved for 'bio'              #
#   5. Test that server port was retrieved for 'bio'            #
#                                                               #
#      Program Flow:                                            #
#   Point to parent directory                                   #
#   Test use of lib40                                           #
#   Require lib11.ibx                                           #
#   Test use of Win32::ODBC                                     #
#   Test database handle                                        #
#   Call to socketinfo for bio                                  #
#   Verify socketinfo call returned a valid value for server ip #
#   Verify socketinfo call returned a valid value for port      #
#                                                               #
#   P. Milindawad  11/01/2007                                   #
#                                                               #
#################################################################

use strict;

use XML::Simple;
use Test::More 'no_plan';
use Test::Exception;

use TestMethods;
use IBEX::DB;
use IBEX::Org;
use IBEX::Transaction;
use IBEX::FinalDiagnosis;


# Set up the Default values
use constant DEFAULT_TRX_VALUES => {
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
};

use_ok('IBEX::Time');
use_ok('IBEX::FinalDiagnosis');
use_ok('IBEX::ProblemList');
require_ok('lib11.ibx');

my $root = get_root();

# Call socketinfo for bio
my ($serverip, $serverport) = socketinfo('bio', undef);
is($serverip, 0, 'Got expected error return from socketinfo when path is invalid');

my ($serverip, $serverport) = socketinfo('interface_dne', get_root());
unlike($serverip, qr/\S/, 'Got empty server IP back for interface that does not exist');
unlike($serverport, qr/\S/, 'Got empty server port back for interface that does not exist');

my ($serverip, $serverport) = socketinfo('bio', get_root());
like($serverip, qr/\S/, "A server IP was retrieved: $serverip");
ok($serverport > 0, "socketinfo returned server port: $serverport");

# Call socketinfo for ibexadt
my (undef, $serverport,undef,$serverdesc) = socketinfo('ibexadt', get_root());
like($serverdesc, qr/\S/, "A server description was retrieved: $serverdesc");
ok($serverport > 0, "socketinfo returned server port: $serverport");

my $log_string = 'Log message';
my $log_string2 = 'Different message';
my $log_type = 'F';

is($IBEX::NETWORK::ibex_root, undef, 'Do not yet have root set');
my $out = redirect_stderr();
is(print_log($log_type, $log_string), undef, 'Calling print_log without root set did nothing');
like(${$out}, qr/\Q$log_string/, 'Printed message to STDERR when log file unavailable');

my ( $sec, $min, $hour, $day, $month, $year ) = IBEX::Time::formatted_times();
my $log_date = $year . $month . $day;
my $log_file =
    $root . 'link'
  . $IBEX::DIR . ''
  . $log_date
  . $log_type . '.txt';
unlink($log_file);
set_log_root($root);
print_log($log_type, $log_string);
ok(-s $log_file, 'Log file now exists and has content');
open my $f, '<', $log_file;
my $content = join('', <$f>);
close($f);
like($content, qr/\Q$log_string/, 'Printed message to log file');
unlink($log_file);

print_log($log_type, $log_string2);
ok(-s $log_file, 'Log file now exists and has content');
open my $f, '<', $log_file;
my $content = join('', <$f>);
close($f);
like($content, qr/\Q$log_string/, 'Printed different message to log file');
unlink($log_file);

# ---------------------------- CODE SYSTEMS -----------------------------
# There should be an entry for each code system type.  If new one gets
# added we need to add the key to CODE_SYSTEM_OPTIONS constants
my $config = get_config();
my @systems = get_icd_code_systems();
foreach my $system (@systems) {
	my $description =  sprintf("Verify CODE_SYSTEM_OPTIONS key exists for code system: %s", $system);
	ok( exists IBEX::HL7Helper::CODE_SYSTEM_OPTIONS()->{ $system }, $description);
        
        my $diagnsosis = { 'code' => { 'type' => $system  } };
        my $message = "Verify configuration file setting exists for $system";
        ok( length(IBEX::HL7Helper::get_icd_code_type( $config, $diagnsosis ) ), $message );
}

# ---------------------------- build_DG1 -----------------------------
my $site = 1;
my $org = IBEX::Org->new($site);

foreach my $system ( @systems ) {
    
    my $ibex = get_random_ibex_without_diagnoses($site);
    
    my $doctor = get_random_doctor_id($site);
    my $nurse = get_random_nurse_id($site);
    
    # Add FACILITY Diagnosis
    lives_ok { add_diagnoses( $org, $site, $ibex, $system, $doctor, $nurse ) }
        "Creating FACILITY $system diagnoses for patient: $ibex";
    
    # Add PROFEE Diagnosis
    lives_ok { add_profee_diagnoses( $org, $site, $ibex, $system, $doctor ) }
        "Creating PROFEE $system diagnoses for patient: $ibex";
    
    # Get Final diagnoses
    my $final_diagnosis = IBEX::FinalDiagnosis->new(
      'org' => { site => $site },
      'pat' => { ibex => $ibex }
    );
    my $diagnoses = $final_diagnosis->get_diagnoses();
    my $count = scalar @{ $diagnoses };
    
    # Build DG1 segements
    my $string = IBEX::HL7Helper::build_DG1($site, $ibex, $config);
    my @segements = split(IBEX::HL7Helper::CARRIAGE_RETURN(), $string );
    
    ok( IBEX::HL7Helper::has_admitting_diagnosis( $site, $ibex ),
       'Check for admitting diagnosis (has_admitting_diagnosis).' );
    
    # Verify all DG1 segements have been populated
    my $message = sprintf( 'Verifying number of segements equal diagnosis (%s == %s)',
        scalar @segements, $count);
    cmp_ok( scalar @segements , '==', $count, $message );
    
    # Verify ADMITING ONLY
    $string = IBEX::HL7Helper::build_DG1($site, $ibex, $config, { admitting_only => 1 } );
    @segements = split(IBEX::HL7Helper::CARRIAGE_RETURN(), $string );
    
    # Verify all DG1 segements have been populated
    $message = sprintf( 'ADMITTING ONLY: Verifying only admitting DG1 segement is sent. (%s == 1)',
        scalar @segements);
    cmp_ok( scalar @segements , '==', 1, $message );
    
    # Verify FACILTY ONLY
    $diagnoses = $final_diagnosis->get_diagnoses( { profee => 0 } );
    $count = scalar @{ $diagnoses };
    $string = IBEX::HL7Helper::build_DG1($site, $ibex, $config, { profee => 0 } );
    @segements = split(IBEX::HL7Helper::CARRIAGE_RETURN(), $string );
    
    # Verify all DG1 segements have been populated
    $message = sprintf( 'FACILITY ONLY: Verifying number of segements equal diagnosis (%s == %s)',
        scalar @segements, $count);
    cmp_ok( scalar @segements , '==', $count, $message );
    
    
    # Remove Diagnosis
    lives_ok { remove_diagnoses($site, $ibex) }
        "Removing $system diagnoses for patient: $ibex";
        
}

#=== FUNCTION =============================================
#         NAME: get_icd_code_systems
#  DESCRIPTION: Returns list of ICD coding systems
#      RETURNS: array of coding systems 
#   PARAMETERS: none
#==========================================================
sub get_icd_code_systems {
    my $db = IBEX::DB->create();
    my $sql =
      q{SELECT DISTINCT display FROM code_systems WHERE display LIKE 'ICD%'};
    
    my @systems;
    while(defined ( my $result = $db->select_rows( $sql ) ) ) {
        push @systems, $result->{display};
    }

    return @systems;
}


#=== FUNCTION =============================================
#         NAME: is_valid_constant
#  DESCRIPTION: Returns true if constant is valid.
#      RETURNS: 1: true undef: false
#   PARAMETERS: constant name
#==========================================================
sub is_valid_constant {
    my $name = shift;
    
    use constant;
    if (defined $constant::declared{ $name } ) {
        return 1;
    }
    return;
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

    my $ibex = IBEX::DB->create()->select_row($sql)->{ibex};
    if ( ! defined $ibex ) {
        die "Unable to find random ibex without any diagnoses.";
    }

    return $ibex;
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
    my ( $org, $site, $ibex, $coding_system, $doctor ) = @_;

    # Load Patient
    my $pat = IBEX::Patient->new($ibex);

    my @diagnosis_types = keys %{ IBEX::FinalDiagnosis::PROFEE_TYPES() };
    my $icd_codes =
      get_random_diagnosis_code( $coding_system, scalar @diagnosis_types );
    my $primary;

    my $counter = 0;
    foreach my $type (@diagnosis_types) {

        my $icd_code = $icd_codes->[ $counter++ ];
        $icd_code->{'name'} ||= "$coding_system - $type profee diagnosis";

        my %trx = %{ DEFAULT_TRX_VALUES() };
        $trx{'name'}      = substr( $icd_code->{'name'}, 0, 80 );
        $trx{'service'}   = $type;
        $trx{'alienkey'}  = $icd_code->{'code'};
        $trx{'svctype'}   = $org->get_field('mdvisitsvc');
        $trx{'riskgreen'} = $icd_code->{'oid'};
        
        my %options;
        $options{nowlr} = 1;

        my $db = IBEX::DB->create();
        if (
            !IBEX::Transaction::add_transaction(
                $db, $site, $ibex, $doctor, $pat->get_all_fields(), \%trx,
                \%options
            )
          )
        { 
            die "Unable to enter transaction\n";
        }

    }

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
    my ( $org, $site, $ibex, $coding_system, $doctor, $nurse ) = @_;

    # Load Patient
    my $pat = IBEX::Patient->new($ibex);

    my @diagnosis_types = keys %{ IBEX::FinalDiagnosis::DIAGNOSIS_TYPES() };
    my $icd_codes =
      get_random_diagnosis_code( $coding_system, scalar @diagnosis_types );
    my $primary;

    my $counter = 0;
    foreach my $type (@diagnosis_types) {

        my $icd_code = $icd_codes->[ $counter++ ];
        $icd_code->{'name'} ||= "$coding_system - $type diagnosis";

        my %trx = %{ DEFAULT_TRX_VALUES() };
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
        
        my %options;
        $options{nowlr} = 1;

        my $db = IBEX::DB->create();
        if (
            !IBEX::Transaction::add_transaction(
                $db, $site, $ibex, $enter_by, $pat->get_all_fields(), \%trx,
                \%options
            )
          )
        { 
            die "Unable to enter transaction\n";
        }

    }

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

    my $results = IBEX::DB->create()->execute($sql);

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

      my $num = IBEX::DB->create()->select_row($sql)->{num};
    if ( ! defined $num ) {
        die "Unable to find random doctor id.";
    }

    return $num;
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
    
    my $num = IBEX::DB->create()->select_row($sql)->{num};
    if ( ! defined $num ) {
        die "Unable to find random nurses id.";
    }

    return $num;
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

    my @codes;
    my $db = IBEX::DB->create();
    while(defined ( my $result = $db->select_rows( $sql ) ) ) {
        push @codes, $result;
    }

    return \@codes;

}

#=== FUNCTION =============================================
#         NAME: get_config
#  DESCRIPTION: Selects random diagnosis codes using
#               a certain coding system 
#      RETURNS: hashref contain code information
#   PARAMETERS: $coding_system - coding system ID
#               $quantity - Number of codes to return
#==========================================================
sub get_config {
    
    my $config_file = sprintf ('%sinc\1\ip.xml', get_root() );
    if (! -e $config_file ) {
        die "Unable to read configuration file: $config_file";
    }
    
    my $ref = XMLin($config_file,KeyAttr=>{'face'=>'name','set'=>'name'},
          ForceArray=>['face'],
          SuppressEmpty=>'');
    
    return $ref->{'options'}->{ 'ibextri' }->{'set'};
   
    
}
