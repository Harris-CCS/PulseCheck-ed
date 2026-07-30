#!/usr/bin/perl
use strict;

use Test::More tests => 76;
use Test::Output;
use File::Temp qw/ tempdir :POSIX /;
use Test::Exception;
use Fcntl qw(:flock);
use Win32;
use File::Basename;
use POE;

# Add link\pie\modules and ibex\root\t to program
use lib '..\modules';
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use_ok('generic_transfer');
use_ok('IBEX::DB');
use_ok('IBEX::Patient');
use_ok('TransferTool::Logger');
use_ok('TransferTool::POE::Queue');
use_ok('TransferTool::Config::Interface');

use TestMethods;

use constant {
  QUEUE        => tempdir(),
  CURRENT_TIME => time,
};

use constant FILES => {
  '65_000000000000006'   => CURRENT_TIME() - ( 60 * 9 ),
  '2a_000000000000007'   => CURRENT_TIME() - ( 60 * 8 ),
  '36_000000000000001'   => CURRENT_TIME() - ( 60 * 7 ),
  '38_R_000000000000004' => CURRENT_TIME() - ( 60 * 6 ),
  '65_000000000000008'   => CURRENT_TIME() - ( 60 * 5 ),
  '36_000000000000002'   => CURRENT_TIME() - ( 60 * 4 ),
  '2a_000000000000009'   => CURRENT_TIME() - ( 60 * 3 ),
  '36_000000000000003'   => CURRENT_TIME() - ( 60 * 2 ),
  '38_R_000000000000005' => CURRENT_TIME() - ( 60 * 1 ),
};

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'configuration'     => undef,
  'cmdqueue'          => undef,
  'db'                => undef,
  'instance'          => undef,
  'local_root'        => undef,
  'logger'            => undef,
  'patient'           => undef,
  'root'              => undef,
  'staging_directory' => undef,
  'trigger_directory' => undef,
};

# Test Arguments
use constant TEST_ARGUMENTS => {
  'configuration'     => undef,
  'cmdqueue'          => tempdir(),
  'db'                => undef,
  'instance'          => 255,
  'local_root'        => tempdir(),
  'logger'            => undef,
  'patient'           => undef,
  'root'              => tempdir(),
  'staging_directory' => tempdir(),
  'trigger_directory' => tempdir(),
};

# Constructor - Arguments hashref
my $generic_transfer;
lives_ok { $generic_transfer = generic_transfer->new() }
'Constructor - No Arguments';
isa_ok( $generic_transfer, 'generic_transfer' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
  is(
    $generic_transfer->$key(),
    DEFAULT_ARGUMENTS()->{ $key },
    "Verifying default '$key' value"
  );
}

# Verify setter check
my $result;
lives_ok { $result = $generic_transfer->validate() }
'Verify validate() fails without configuration';

# Verify setter check
dies_ok { $generic_transfer->patient($generic_transfer) }
'Verify patient() only accepts IBEX::Patient';

# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok { $generic_transfer = generic_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $generic_transfer, 'generic_transfer' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $generic_transfer->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# Constructor - Arguments hashref
my $arguments_no_patient = create_test_arguments();
delete $arguments_no_patient->{ patient };
lives_ok { $generic_transfer = generic_transfer->new($arguments_no_patient) }
'Constructor - Arguments hashref (no patient)';
isa_ok( $generic_transfer, 'generic_transfer' );
lives_ok { $result = $generic_transfer->validate() }
'Verify validate() success';
is( $result, generic_transfer::SUCCESS(), "Verify validate as a success" );

# get_files() and sort_files;
my $files;
dies_ok { $files = $generic_transfer > get_files('bad directory') }
'Verify get_files dies when directory is invalid';
my $directory = tempdir();
lives_ok { create_files($directory) } 'Creating test files for sort test';
lives_ok { mkdir sprintf( '%s\%s', $directory, 'temporaray' ) }
'Creating a temporary directory';
lives_ok { $files = $generic_transfer->get_files($directory) }
'Call get_files()';
is_deeply( trigger_files($directory),
  $files, 'Checking results from get_files()' );

# -- Verify validate results with errors (added blank configuration)
lives_ok { $generic_transfer = generic_transfer->new($arguments) }
'Constructor - Arguments hashref';
lives_ok { $result = $generic_transfer->validate() }
'Attempting to validate generic_transfer (valid configuration)';
is(
  $result,
  generic_transfer::SUCCESS(),
  'Verify call to validate results in a SUCCESS'
);
is_deeply( [], $generic_transfer->errors(), 'Check errors.' );
lives_ok { $generic_transfer->create_session() } 'Creating POE session';

# -- get_ibex test
my $match;
lives_ok{ $match = $generic_transfer->get_ibex("_12345678901234") } 'Calling generic_transfer::get_ibex() with valid legacy filename';
is($match, "12345678901234", 'Verifying results');
lives_ok{ $match = $generic_transfer->get_ibex("_123456789012345") } 'Calling generic_transfer::get_ibex() with invalid legacy filename';
is($match, undef, 'Verifying results');
lives_ok{ $match = $generic_transfer->get_ibex("12345678901234.xml", qr/^(\d{14})\.xml$/) } 'Calling generic_transfer::get_ibex() with valid filename and regex';
is($match, '12345678901234', 'Verifying results');
lives_ok{ $match = $generic_transfer->get_ibex("12345678901234", qr/^\d{14}$/) } 'Calling generic_transfer::get_ibex() with regex and no group match';
is($match, undef, 'Verifying results');
lives_ok{ $match = $generic_transfer->get_ibex("123456789012345.xml", qr/^(\d{14})\.xml$/) } 'Calling generic_transfer::get_ibex() with invalid filename and regex';
is($match, undef, 'Verifying results');
lives_ok{ $match = $generic_transfer->get_ibex("123456789012345.xml", qr/^(\d{15})\.xml$/) } 'Calling generic_transfer::get_ibex() with invalid filename and regex';
is($match, undef, 'Verifying results');

# -- process_trigger tests
my $error;
my $test_patient = get_test_patient({},1);
my $trigger = {
  filename => $test_patient->ibex() . '.xml',
  regex => '',
};
lives_ok{ $error = $generic_transfer->process_trigger( {}, $trigger) } 'Calling process_trigger with no matching ibex';
is($error, sprintf( generic_transfer::ERROR_UNABLE_DETERMINE_IBEX(), $trigger->{ filename } ), 'Verifying error');
$trigger->{regex} = '^(\d{14})\.xml';
inactive_patient($test_patient);
lives_ok{ $error = $generic_transfer->process_trigger( {}, $trigger) } 'Calling process_trigger with inactive patient';
is($error, generic_transfer::ERROR_PATIENT_IS_INACTIVE(), 'Verifying error');


POE::Session->create(
  inline_states => {
    _start       => \&start_poe_test,
    create_files => \&create_poe_test_files,
    _stop        => \&stop_poe_test,
  }
);

POE::Kernel->run();
exit;

sub start_poe_test {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP ];
  $kernel->delay( create_files => 30 );
  $kernel->delay( _stop        => 60 );
}

sub stop_poe_test {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP ];

  my $session = $kernel->alias_resolve('test');
  if ( defined $session ) {
    my $result = $kernel->call( $session, 'shutdown' );
  }

}

sub valid_interface {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'queue'   => { 'directory' => QUEUE() },
      'options' => {
        'sort'            => 'directory',
        'scan_on_startup' => {
          'val'    => 'YES',
          'label'  => 'Scan on startup',
          'select' => 'YES|NO'
        },
        'clean_up' => {
          'val'    => '7',
          'label'  => 'Scan on startup',
          'select' => '1|2|3|4|5|6|7',
        },
        'interval' => {
          'val' => '20',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'priority'   => 1,
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'val'        => 'TRIAGE',
          'type'       => 'trigger',
          'file_regex' => '36_\\d{14}',
          'module'     => 'TransferTool::Trigger::Generic'
        },
        'remove_from_er' => {
          'priority'   => 2,
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'val'        => 'REMOVE_FROM_ER',
          'type'       => 'trigger',
          'file_regex' => '38_R_\\d{14}',
          'module'     => 'TransferTool::Trigger::Generic'
        },
        'update_staff_information' => {
          'label'      => 'Update Staff Information Trigger Type - 65_{IBEX}',
          'val'        => 'UPDATE_STAFF_INFORMATION',
          'type'       => 'trigger',
          'file_regex' => '65_\\d{14}',
          'module'     => 'TransferTool::Trigger::Generic'
        },
        'cancel_discharge' => {
          'label'      => 'Cancel Discharge Trigger Type - 2a_{IBEX}',
          'val'        => 'CANCEL_DISCHARGE',
          'type'       => 'trigger',
          'file_regex' => '2a_\\d{14}',
          'module'     => 'TransferTool::Trigger::Generic'
        },
        'require_acctnum' => {
          'val'    => '0',
          'label'  => 'Require Account number to send',
          'select' => '1:YES|0:NO'
        },
        'require_medrec' => {
          'val'    => '0',
          'label'  => 'Require Medcal Record number to send',
          'select' => '1:YES|0:NO'
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub create_test_arguments {

  # -- Verify pass arguemnts to constructor as hashref
  my %arguments = %{ TEST_ARGUMENTS() };
  lives_ok { $arguments{ db } = IBEX::DB->create() }
  'Creating IBEX::DB object';
  lives_ok {
    $arguments{ patient } = IBEX::Patient->new( db => $arguments{ db } );
  }
  'Creating IBEX::Patient object';
  lives_ok {
    $arguments{ logger } =
        TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
  }
  'Creating TransferTool::Logger object';

my $logfile = tmpnam();
lives_ok { $arguments{ logger }->redirect_output( $logfile ) } 'Redirecting STDOUT to logfile';

  lives_ok {
    $arguments{ configuration } =
        TransferTool::Config::Interface->new( 'name', 'test' );
  }
  'Creating TransferTool::Config::Interface object';
  my $result;
  lives_ok {
    $result = $arguments{ configuration }->parse( valid_interface() );
  }
  'Calling TransferTool::Config::Interface::parse with valid configuration';
  is(
    $result,
    TransferTool::Config::Interface::SUCCESS(),
    'Verify TransferTool::Config::Interface::parse was successful'
  );

  return \%arguments;
}

sub create_poe_test_files {
  my $directory = QUEUE();

  my $test_patient = get_test_patient();

  my @files;
  push @files, '36_' . $test_patient->ibex();
  push @files, '65_' . $test_patient->ibex();
  push @files, '36_XXX';
  push @files, '65_00000000000006';

  foreach my $file (@files) {

    my $filename = sprintf( '%s\%s', $directory, $file );
    open( OUT, '>', $filename ) || die "Cannot open file: $filename";
    print OUT "test";
    close(OUT);

  }

}

sub create_files {
  my ( $directory, $extend ) = @_;

  $extend = 0 unless defined $extend;

  # Clean up directory
  opendir( my $dh, $directory )
      || die "can't opendir " . $directory . ": $!";
  while ( defined( my $filename = readdir($dh) ) ) {
    next if $filename =~ /^\.\.?$/;    # Skip . and ..

    my $full_path = sprintf( '%s\%s', $directory, $filename );
    next unless -f $full_path;
    unlink($full_path);

  }

  foreach my $key ( keys %{ FILES() } ) {

    my $filename = sprintf( '%s\%s', $directory, $key );
    open( OUT, '>', $filename ) || die "Cannot open file: $filename";
    print OUT "test";
    close(OUT);

    my $time = FILES()->{ $key } - $extend;
    utime $time, $time, $filename;

  }

}

sub trigger_files {
  my $directory = shift;
  return [
    { 'filename' => sprintf( '%s\%s', $directory, '36_000000000000001' ),
      'type'     => 'TRIAGE',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/36_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '36_000000000000002' ),
      'type'     => 'TRIAGE',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/36_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '36_000000000000003' ),
      'type'     => 'TRIAGE',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/36_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '38_R_000000000000004' ),
      'type'     => 'REMOVE_FROM_ER',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/38_R_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '38_R_000000000000005' ),
      'type'     => 'REMOVE_FROM_ER',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/38_R_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '65_000000000000006' ),
      'type'   => 'UPDATE_STAFF_INFORMATION',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/65_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '2a_000000000000007' ),
      'type'     => 'CANCEL_DISCHARGE',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/2a_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '65_000000000000008' ),
      'type'   => 'UPDATE_STAFF_INFORMATION',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/65_\d{14}/,
    },
    { 'filename' => sprintf( '%s\%s', $directory, '2a_000000000000009' ),
      'type'     => 'CANCEL_DISCHARGE',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/2a_\d{14}/,
    }
  ];

}

sub inactive_patient {
  my $patient = shift;
  
  my $dbh = DBI->connect('dbi:ODBC:IBEX')
      || die "Unable to connect to IBEX database: $DBI::errstr";
      
  $dbh->do('UPDATE hst set site = ? where ibex = ?', {}, "-".$patient->get_field('site'), $patient->ibex())
    || die "cannot execute query: " . $dbh->errstr;
}

