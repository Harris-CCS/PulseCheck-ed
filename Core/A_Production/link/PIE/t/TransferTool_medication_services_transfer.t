#!/usr/bin/perl
use strict;

use Test::More tests => 67;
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

use_ok('medication_services_transfer');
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
  '201302272124491248798_20130314091806' => CURRENT_TIME() - ( 60 * 9 ),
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
my $medication_services_transfer;
lives_ok { $medication_services_transfer = medication_services_transfer->new() }
'Constructor - No Arguments';
isa_ok( $medication_services_transfer, 'medication_services_transfer' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
  is(
    $medication_services_transfer->$key(),
    DEFAULT_ARGUMENTS()->{ $key },
    "Verifying default '$key' value"
  );
}

# Verify setter check
my $result;
lives_ok { $result = $medication_services_transfer->validate() }
'Verify validate() fails without configuration';

# Verify setter check
dies_ok { $medication_services_transfer->patient($medication_services_transfer) }
'Verify patient() only accepts IBEX::Patient';

# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok { $medication_services_transfer = medication_services_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $medication_services_transfer, 'medication_services_transfer' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $medication_services_transfer->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# Constructor - Arguments hashref
my $arguments_no_patient = create_test_arguments();
delete $arguments_no_patient->{ patient };
lives_ok { $medication_services_transfer = medication_services_transfer->new($arguments_no_patient) }
'Constructor - Arguments hashref (no patient)';
isa_ok( $medication_services_transfer, 'medication_services_transfer' );
lives_ok { $result = $medication_services_transfer->validate() }
'Verify validate() success';
is( $result, medication_services_transfer::SUCCESS(), "Verify validate as a success" );

# get_files() and sort_files;
my $files;
dies_ok { $files = $medication_services_transfer > get_files('bad directory') }
'Verify get_files dies when directory is invalid';

my $directory = tempdir();
lives_ok { create_files($directory) } 'Creating test files for sort test';
lives_ok { mkdir sprintf( '%s\%s', $directory, 'temporaray' ) }
'Creating a temporary directory';
lives_ok { $files = $medication_services_transfer->get_files($directory) }
'Call get_files()';
is_deeply( trigger_files($directory),
  $files, 'Checking results from get_files()' );

# -- Verify validate results with errors (added blank configuration)
lives_ok { $medication_services_transfer = medication_services_transfer->new($arguments) }
'Constructor - Arguments hashref';
lives_ok { $result = $medication_services_transfer->validate() }
'Attempting to validate medication_services_transfer (valid configuration)';
is(
  $result,
  medication_services_transfer::SUCCESS(),
  'Verify call to validate results in a SUCCESS'
);
is_deeply( [], $medication_services_transfer->errors(), 'Check errors.' );
lives_ok { $medication_services_transfer->create_session() } 'Creating POE session';

# -- get_ibex test
my $match;
lives_ok{ $match = $medication_services_transfer->get_ibex("201302272124491248798_20130314091806",qr/(\d{14})\d{1,}_\d{14}/) } 'Calling medication_services_transfer::get_ibex() with valid legacy filename';
is($match, "20130227212449", 'Verifying results');

# -- process_trigger tests
my $error;
my $test_patient = get_test_patient({ site => get_test_site() },1);

my $trigger = {
  filename => 'c:\temp\\' . $test_patient->ibex() . '.xml',
  regex => '',
};

lives_ok{ $error = $medication_services_transfer->process_trigger( {}, $trigger) } 'Calling process_trigger with no matching ibex';
ok($error, 'Verifying error');

$trigger->{regex} = '^(\d{14})\.xml';
inactive_patient($test_patient);
lives_ok{ $error = $medication_services_transfer->process_trigger( {}, $trigger) } 'Calling process_trigger with inactive patient';

ok($error, 'Verifying error');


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
    'description' => 'Medication Services',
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
        'medication_services' => {
          'label'      => 'Medication Services Trigger Type',
          'val'        => 'MEDICATION_SERVICES',
          'type'       => 'trigger',
          'file_regex' => '(\d{14})\d{1,}_\d{14}',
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
        'label'  => 'Medication Services',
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
lives_ok { $arguments{ logger }->redirect_output( $logfile ) } 'Redirecting STDOUT to logfile - ' . $logfile;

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
  push @files, '201302272124491248798_20130314091806';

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
    { 'filename' => sprintf( '%s\%s', $directory, '201302272124491248798_20130314091806' ),
      'type'     => 'MEDICATION_SERVICES',
      'module' => 'TransferTool::Trigger::Generic',
      'regex' => qr/(\d{14})\d{1,}_\d{14}/,
    },
  ];

}

sub inactive_patient {
  my $patient = shift;
  
  my $dbh = DBI->connect('dbi:ODBC:IBEX')
      || die "Unable to connect to IBEX database: $DBI::errstr";
      
  $dbh->do('UPDATE hst set site = ? where ibex = ?', {}, "-".$patient->get_field('site'), $patient->ibex())
    || die "cannot execute query: " . $dbh->errstr;
}


