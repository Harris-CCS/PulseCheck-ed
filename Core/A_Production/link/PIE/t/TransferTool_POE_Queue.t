#!/usr/bin/perl
use strict;

use lib '..\..\..\root';

use Test::More tests => 80;
use Test::Output;
use File::Temp qw/ tempdir :POSIX /;
use Test::Exception;
use Fcntl qw(:flock);
use Win32;
use File::Basename;

use_ok('TransferTool::Logger');
use_ok('TransferTool::POE::Queue');
use_ok('TransferTool::Config::Interface');

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'configuration'     => undef,
  'cmdqueue'          => undef,
  'db'                => undef,
  'instance'          => undef,
  'local_root'        => undef,
  'logger'            => undef,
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
  'root'              => tempdir(),
  'staging_directory' => tempdir(),
  'trigger_directory' => tempdir(),
};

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

# Constructor - No Arguments
my $queue;
lives_ok { $queue = TransferTool::POE::Queue->new() }
'Constructor - No Arguments';
isa_ok( $queue, 'TransferTool::POE::Queue' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
  is(
    $queue->$key(),
    DEFAULT_ARGUMENTS()->{ $queue },
    "Verifying default '$key' value"
  );
}

# Verify setter check
dies_ok { $queue->configuration($queue) }
'Verify configuration() only accepts TransferTool::Config::Interface';

# Verify errors is empty
is_deeply( [], $queue->errors(), 'Verify errors are empty' );

# _add_error and _reset_errors
my $message = 'Testing 123....';
lives_ok { $queue->_add_error($message) }
'Verify _add_error does lazy instantiation';
is_deeply( [$message], $queue->errors(), 'Verify error was added' );
lives_ok { $queue->_reset_errors() } 'Reset errors';
is_deeply( [], $queue->errors(), 'Verify errors are empty' );
lives_ok { $queue->_log_configuration() } 'Verify _log_configuration does not if a configuration is not defined.';

# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok { $queue = TransferTool::POE::Queue->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $queue, 'TransferTool::POE::Queue' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $queue->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# clean_up_directory
my $directory = tempdir();
my $logfile = tmpnam();
lives_ok { $queue->logger->redirect_output( $logfile ) } 'Redirecting STDOUT to logfile';
lives_ok { $queue->cleanup_directory('invalid path', 7) } 'Call cleanup (invalid_path)';

lives_ok { create_files($directory, 6 * TransferTool::POE::Queue::SECONDS_IN_DAY() ) } 'Creating test files for cleanup test';
lives_ok { mkdir sprintf('%s\%s', $directory, 'temporaray') } 'Creating a temporary directory';

lives_ok { $queue->cleanup_directory($directory) } 'Call directory_cleanup';
is( count_files($directory), 9, 'Verify no files were removed ($number_of_days not defined)' );

lives_ok { $queue->cleanup_directory($directory,0) } 'Call directory_cleanup';
is( count_files($directory), 9, 'Verify no files were removed ($number_of_days is 0)' );

lives_ok { $queue->cleanup_directory($directory,'seven') } 'Call directory_cleanup';
is( count_files($directory), 9, 'Verify no files were removed ($number_of_days is not an integer)' );

lives_ok { $queue->cleanup_directory($directory,'seven') } 'Call directory_cleanup';
is( count_files($directory), 9, 'Verify no files were removed ($number_of_days is not an integer)' );

lives_ok { $queue->cleanup_directory($directory, 7) } 'Call cleanup';
is( count_files($directory), 9, 'Verify no files were removed (none were expired)' );

lives_ok { $queue->cleanup_directory($directory, 6) } 'Call cleanup (all files should be removed)';
is( count_files($directory), 0, 'Verify all files were removed' );

#my $username = Win32::LoginName;
#my $icacls = icacls_path();
#my $filename = create_delete_test_file();
#$directory = dirname($filename);
#system("$icacls $filename /deny $username:(d)");
#my $result;
#lives_ok { $result = $queue->stage_file( { filename => $filename }) } 'Call stage (unable to move file because of permissions)';
#is($result, undef, 'Verify no stage file was created');
#lives_ok { $queue->cleanup_directory($directory, 6) } 'Call cleanup (cannot remove file because of permissions)';
#is( count_files($directory), 1, 'Verify one file still exists' );
#system("$icacls $filename /grant $username:(d) > NUL");
#lives_ok { $queue->cleanup_directory($directory, 6) } 'Call cleanup (all files should be removed)';
#is( count_files($directory), 0, 'Verify all files were removed' );
#unlink $directory;

my $result;
my $filename = sprintf('%s\stage.txt', QUEUE() );
create_file( $filename );
lives_ok { $result = $queue->stage_file( { filename => $filename } ) } 'Call stage with valid trigger file';
ok ( -e sprintf('%s\stage.txt', $arguments->{staging_directory}));

# -- Verify validate results with errors (missing all settings)
lives_ok { $queue = TransferTool::POE::Queue->new() }
  'Creating object to test TransferTool::POE::Queue::validate';
lives_ok { $result = $queue->validate() }
  'Attempting to validate generic_trigger';
is(
  $result,
  TransferTool::POE::Queue::FAILURE(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [ TransferTool::POE::Queue::ERROR_MISSING_LOGGER(),
    TransferTool::POE::Queue::ERROR_MISSING_ROOT(),
    TransferTool::POE::Queue::ERROR_MISSING_LOCAL_ROOT(),
    TransferTool::POE::Queue::ERROR_MISSING_INSTANCE(),
    TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION(),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger errors' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'cmdqueue' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'staging' ),
  ],
  $queue->errors(),
  'Check errors.'
);

# -- Verify validate results with errors (added root)
$queue->logger( $arguments->{ logger} );
$queue->root( $arguments->{ root } );
lives_ok { $result = $queue->validate() }
'Attempting to validate TransferTool::POE::Queue (added root)';
is(
  $result,
  TransferTool::POE::Queue::FAILURE(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [ TransferTool::POE::Queue::ERROR_MISSING_LOCAL_ROOT(),
    TransferTool::POE::Queue::ERROR_MISSING_INSTANCE(),
    TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION(),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger errors' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'staging' ),
  ],
  $queue->errors(),
  'Check errors.'
);

# -- Verify validate results with errors (added local_root)
$queue->local_root( $arguments->{ local_root } );
lives_ok { $result = $queue->validate() }
'Attempting to validate generic_trigger (added local root)';
is(
  $result,
  TransferTool::POE::Queue::FAILURE(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [ TransferTool::POE::Queue::ERROR_MISSING_INSTANCE(),
    TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION(),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger errors' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'staging' ),
  ],
  $queue->errors(),
  'Check errors.'
);

# -- Verify validate results with errors (added instance)
$queue->instance(999);
lives_ok { $result = $queue->validate() }
'Attempting to validate generic_trigger (added instance number)';
is(
  $result,
  TransferTool::POE::Queue::FAILURE(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [ TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION(),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger errors' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'staging' ),
  ],
  $queue->errors(),
  'Check errors.'
);

# -- Verify validate results with errors (added instance)
my $interface = TransferTool::Config::Interface->new();
$queue->configuration($interface);
$queue->instance(999);
lives_ok { $result = $queue->validate() }
'Attempting to validate generic_trigger (added blank configuration)';
is(
  $result,
  TransferTool::POE::Queue::FAILURE(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [
    sprintf(
      TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION_OPTION(),
      'interval'
    ),
    sprintf(
      TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION_OPTION(),
      'scan_on_startup'
    ),
    sprintf(
      TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION_OPTION(),
      'clean_up'
    ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'trigger errors' ),
    sprintf( TransferTool::POE::Queue::ERROR_MISSING_DIRECTORY(), 'staging' ),
  ],
  $queue->errors(),
  'Check errors.'
);

# -- Verify validate results with errors (added blank configuration with interface name)
$interface = TransferTool::Config::Interface->new( 'name', 'test' );
$queue->configuration($interface);
lives_ok { $result = $queue->validate() }
'Attempting to validate TransferTool::Config::Interface (added blank configuration with name)';
is(
  $result,
  TransferTool::POE::Queue::FAILURE(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [ sprintf(
      TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION_OPTION(),
      'interval'
    ),
    sprintf(
      TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION_OPTION(),
      'scan_on_startup'
    ),
    sprintf(
      TransferTool::POE::Queue::ERROR_MISSING_CONFIGURATION_OPTION(),
      'clean_up'
    ),
  ],
  $queue->errors(),
  'Check errors.'
);

# -- Verify validate results with errors (added blank configuration)
$queue->configuration($arguments->{ configuration });
lives_ok { $result = $queue->validate() }
'Attempting to validate TransferTool::Config::Interface (valid configuration)';
is(
  $result,
  TransferTool::POE::Queue::SUCCESS(),
  'Verify call to validate results in a FAILURE'
);
is_deeply(
  [ ],
  $queue->errors(),
  'Check errors.'
);

lives_ok { $result = $queue->_create_message_id('EVENT') } 'Calling _create_message_id with EVENT';
lives_ok { $queue->state( TransferTool::SessionInfo::STARTED() ) } 'Setting state';
is( $queue->state(), TransferTool::SessionInfo::STARTED(), 'Checking state was set' );

sub create_delete_test_file {
  my $temp_directory = sprintf('%s\temp', $ENV{SystemDrive});
  unless (-d $directory) {
    $temp_directory = $ENV{TMP};
  }
  
  my $directory = sprintf('%s\%06d_temp', $temp_directory, $$);
  mkdir $directory;
  my $filename = sprintf('%s\deleteme.txt', $directory);
  create_file(  $filename , 7 * TransferTool::POE::Queue::SECONDS_IN_DAY());
  
  return $filename;
  
}

sub count_files {
  my $directory = shift;
  
  # Clean up directory
  my $count = 0;
  opendir( my $dh, $directory )
      || die "can't opendir " . $directory . ": $!";
  while ( defined( my $filename = readdir($dh) ) ) {
    next if $filename =~ /^\.\.?$/;    # Skip . and ..

    my $full_path = sprintf( '%s\%s', $directory, $filename );
    next unless -f $full_path;
    $count++;
  }
  return $count;
  
  
}

sub create_test_arguments {

  # -- Verify pass arguemnts to constructor as hashref
  my %arguments = %{ TEST_ARGUMENTS() };
  lives_ok { $arguments{ db } = IBEX::DB->create() }
  'Creating IBEX::DB object';
  lives_ok {
    $arguments{ logger } =
        TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
  }
  'Creating TransferTool::Logger object';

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
      'options' => {
        'sort'      => 'directory',
        'directory' => {
          'val'   => QUEUE(),
          'type'  => 'path',
          'label' => 'Directory',
          'size'  => '40'
        },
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
          'val' => '60',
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
    my ($filename, $timestamp) = @_;
    
    open( OUT, '>', $filename ) || die "Cannot open file: $filename";
    print OUT "test";
    close(OUT);

    utime $timestamp, $timestamp, $filename;
  
}

sub create_files {
  my ($directory, $extend) = @_;
  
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

sub icacls_path {
    
    my $path = sprintf ('%s\System32\icacls.exe', $ENV{ SystemRoot } );
    if (-e $path) {
        return $path;
    }
    $path = sprintf ('%s\SysWOW64\icacls.exe', $ENV{ SystemRoot } );
    if (-e $path) {
        return $path;
    }
    
    
    return;
}