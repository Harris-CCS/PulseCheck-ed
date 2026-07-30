#!/usr/bin/perl
use strict;

use Test::More tests => 65;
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

use_ok('delay_transfer');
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
my $delay_transfer;
lives_ok { $delay_transfer = delay_transfer->new() }
'Constructor - No Arguments';
isa_ok( $delay_transfer, 'delay_transfer' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
  is(
    $delay_transfer->$key(),
    DEFAULT_ARGUMENTS()->{ $key },
    "Verifying default '$key' value"
  );
}

# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok { $delay_transfer = delay_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $delay_transfer, 'delay_transfer' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $delay_transfer->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}
my $result;
lives_ok { $result = $delay_transfer->validate() }
'Verify validate() success';
is( $result, delay_transfer::SUCCESS(), "Verify validate was successful." );
is_deeply( [], $delay_transfer->errors(), 'Checking for errors' );

# Check trigger_delay
my $filepath;
my $directory = tempdir();
lives_ok { $filepath = create_file( QUEUE(), '38_R_000000000000005', 5 ) }
'Creating test file';
lives_ok { $result = $delay_transfer->delay_trigger($filepath) }
"Calling delay_transfer::delay_trigger( $filepath) ";
is( $result, delay_transfer::TRUE(),
  'Verifying result delay_transfer::delay_trigger' );
lives_ok { $filepath = create_file( QUEUE(), '38_R_000000000000006', 6 ) }
'Creating test file';
sleep 1;
lives_ok { $result = $delay_transfer->delay_trigger($filepath) }
"Calling delay_transfer::delay_trigger( $filepath) ";
is( $result, delay_transfer::FALSE(),
  'Verifying result delay_transfer::delay_trigger' );

# # get_files() and sort_files;
my $files;
lives_ok { $filepath = create_file( QUEUE(), '38_R_000000000000007', 6 ) } 'Creating test file';
dies_ok { $files = $delay_transfer->get_files( 'BAD_DIRECTORY' ) } 'Calling delay_transfer::get_files with a bad directory';
mkdir sprintf ('%s/%s', QUEUE(), 'subdirectory');
lives_ok { $files = $delay_transfer->get_files( QUEUE() ) } 'Calling delay_transfer::get_files';
is_deeply(
  [ { 'filename' => sprintf( '%s\%s', QUEUE(), '38_R_000000000000006' ),
      'type'     => 'REMOVE_FROM_ER',
      'module'   => 'TransferTool::Trigger::Generic',
      'regex'    => qr/38_R_\d{14}/,
    },
   { 'filename' => sprintf( '%s\%s', QUEUE(), '38_R_000000000000007' ),
      'type'     => 'REMOVE_FROM_ER',
      'module'   => 'TransferTool::Trigger::Generic',
      'regex'    => qr/38_R_\d{14}/,
   },
  ],
  $files, 'Comparing file results'
);

# Test delay greater than cleanup
$arguments->{ configuration }->{ options }->{ clean_up } = 6;
lives_ok { $delay_transfer = delay_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $delay_transfer, 'delay_transfer' );
lives_ok { $result = $delay_transfer->validate() }
'Verify validate() success';
is( $result, delay_transfer::FAILURE(), "Verify validate failed." );
is_deeply(
  [ sprintf( delay_transfer::ERROR_DELAY_IS_GREATER_THAN_CLEANUP(), 6, 6 ) ],
  $delay_transfer->errors(),
  'Checking for errors'
);

# Test delay greater than cleanup
$arguments->{ configuration }->{ options }->{ clean_up } = 0;
$arguments->{ configuration }->{ options }->{ trigger_delay } = 1;
lives_ok { $delay_transfer = delay_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $delay_transfer, 'delay_transfer' );
lives_ok { $result = $delay_transfer->validate() }
'Verify validate() success';
is( $result, delay_transfer::SUCCESS(), "Verify validate was successful." );
is_deeply( [], $delay_transfer->errors(), 'Checking for errors' );

# Test delay greater than cleanup
$arguments->{ configuration }->{ options }->{ clean_up } = 1;
$arguments->{ configuration }->{ options }->{ trigger_delay } = 0;
lives_ok { $delay_transfer = delay_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $delay_transfer, 'delay_transfer' );
lives_ok { $result = $delay_transfer->validate() }
'Verify validate() success';
is( $result, delay_transfer::SUCCESS(), "Verify validate was successful." );
is_deeply( [], $delay_transfer->errors(), 'Checking for errors' );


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
        'trigger_delay' => {
          'val'    => '6',
          'label'  => 'Trigger Delay',
          'select' => '1|2|3|4|5|6|7',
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

sub create_file {
  my ( $directory, $filename, $offset ) = @_;

  $offset = 0 unless defined $offset;

  my $full_path = sprintf( '%s\%s', $directory, $filename );
  open( OUT, '>', $full_path ) || die "Cannot open file: $full_path";
  print OUT "test";
  close(OUT);

  my $time = time - ( $offset * delay_transfer::SECONDS_IN_DAY() );
  utime $time, $time, $full_path;

  return $full_path;

}

