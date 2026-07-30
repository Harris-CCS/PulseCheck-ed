#!/usr/bin/perl
use strict;

use Test::More tests => 49;
use Test::Output;
use File::Temp qw/ tempdir :POSIX /;
use Test::Exception;
use Fcntl qw(:flock);
use Win32;
use File::Basename;
use File::Path qw(make_path rmtree);
use POE;

# Add link\pie\modules and ibex\root\t to program
use lib '..\modules';
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use_ok('hie_transfer');
use_ok('IBEX::DB');
use_ok('IBEX::Patient');
use_ok('TransferTool::Logger');
use_ok('TransferTool::POE::Queue');
use_ok('TransferTool::Config::Interface');



use TestMethods;

use constant {
  QUEUE        => tempdir(),
  CURRENT_TIME => time,
  TRIGGER_MODULE => 'TransferTool::Trigger::HIEProvideAndRegister',
  TRIGGER_TYPE => 'HIE_PROVIDE_AND_REGISTER',
};

use constant FILES => {
  '00000000000001'   => CURRENT_TIME() - 15,
  '00000000000002'   => CURRENT_TIME() - 10,
  '00000000000003'   => CURRENT_TIME() - 5,
  '000000000000001'   => CURRENT_TIME(),  # Bad IBEX NUMBER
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
my $hie_transfer;
my $arguments = create_test_arguments();
lives_ok { $hie_transfer = hie_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $hie_transfer, 'hie_transfer' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $hie_transfer->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# Check Sites
my $sites;
lives_ok { $sites = $hie_transfer->_get_sites() } 'Calling hie_transfer::_get_sites()';
is_deeply( get_active_sites(), $sites, 'Verifying results of hie_transfer::_get_sites' );

# Check get_files with invalid site directory
my $files;
my $invalid_site_directory = create_invalid_site_directory($sites->[0]);
lives_ok { $files = $hie_transfer->get_files( QUEUE() ) } 'Calling hie_transfer::get_files() with invalid site directory';
is_deeply( [], $files, 'Verifying results of hie_transfer::get_files()' );
dies_ok { $files = $hie_transfer->_get_files( {}, $invalid_site_directory ) } 'Calling hie_transfer::_get_site_files() with invalid site directory';
unlink ($invalid_site_directory) || die "Cannot remove file $invalid_site_directory: $!";

# Check get_files with invalid site directory
my $files;
my $invalid_site_directory = create_invalid_site_directory($sites->[0]);
lives_ok { $files = $hie_transfer->get_files( QUEUE() ) } 'Calling hie_transfer::get_files() with invalid site directory';
is_deeply( [], $files, 'Verifying results of hie_transfer::get_files()' );
unlink ($invalid_site_directory) || die "Cannot remove file $invalid_site_directory: $!";

# Check cleanup_directory
my $cleanup_directory = tempdir();
lives_ok { create_cleanup_files($cleanup_directory, 6 * TransferTool::POE::Queue::SECONDS_IN_DAY() ) } 'Creating test files for cleanup test';
lives_ok { mkdir sprintf('%s\%s', $cleanup_directory, 'temporaray') } 'Creating a temporary directory';
my $site_cleanup_directory = sprintf ('%s\%s', $cleanup_directory, $sites->[0] );
make_path $site_cleanup_directory || die "Unable to create directory: $!";
lives_ok { create_cleanup_files($site_cleanup_directory, 6 * TransferTool::POE::Queue::SECONDS_IN_DAY() ) } 'Creating test files for cleanup test';
lives_ok { mkdir sprintf('%s\%s', $site_cleanup_directory, 'temporaray') } 'Creating a temporary directory';
lives_ok { $hie_transfer->cleanup_directory($cleanup_directory, 7) } 'Calling hie_transfer::cleanup';
is( count_files($cleanup_directory), 1, 'Verify no files were removed (none were expired)' );
is( count_files($site_cleanup_directory), 1, 'Verify no files were removed (none were expired)' );
lives_ok { $hie_transfer->cleanup_directory($cleanup_directory, 6) } 'Calling hie_transfer::cleanup (all files should be removed)';
is( count_files($cleanup_directory), 0, 'Verify all files were removed' );
is( count_files($site_cleanup_directory), 0, 'Verify all files were removed' );

# Check get_files (staging_directory)
my $files;
create_fake_triggers( $arguments->{ 'staging_directory' } );
lives_ok { $files = $hie_transfer->get_files( $arguments->{ 'staging_directory' } ) } 'Calling hie_transfer::get_files() with staging directory';
is_deeply( valid_get_files_staging_results($arguments->{ 'staging_directory' }), $files, 'Verifying results of hie_transfer::get_files()' );

# Check get_files
my $files;
my $order = create_fake_site_triggers( QUEUE(), $sites );
lives_ok { $files = $hie_transfer->get_files( QUEUE() ) } 'Calling hie_transfer::get_files()';
is_deeply( valid_get_files_sites_results ($order), $files, 'Verifying results of hie_transfer::get_files()' );

# Get IBEX Check
is ( $hie_transfer->get_ibex( '00000000000001' ), '00000000000001', 'Calling hie_transfer::get_ibex() with valid IBEX');
is ( $hie_transfer->get_ibex( '000000000000001' ), undef, 'Calling hie_transfer::get_ibex() with invalid IBEX');

lives_ok { $hie_transfer->create_session() } 'Creating POE session';

clear_directory(QUEUE());
clear_directory( $arguments->{ 'staging_directory' } );
POE::Session->create(
  inline_states => {
    _start => \&start_poe_test,
    create_files => \&create_poe_triggers,
    _stop  => \&stop_poe_test,
  }
);

POE::Kernel->run();
exit;

sub clear_directory {
  my $directory = shift;
  
  opendir( my $dh, $directory )
      || die "can't opendir " . $directory . ": $!";
  while ( defined( my $filename = readdir($dh) ) ) {
    next if $filename =~ /^\.\.?$/;    # Skip . and ..
  
    my $full_path = sprintf ('%s\%s', $directory, $filename);
    if (-d $full_path) {
      rmtree $full_path;
    } else {
      unlink $full_path;
    }
  }
  
}
sub start_poe_test {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP ];
  $kernel->delay( create_files => 30 );
  $kernel->delay( _stop => 60 );
}

sub stop_poe_test {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP];

  my $session = $kernel->alias_resolve('test');
  if ( defined $session ) {
    my $result = $kernel->call( $session, 'shutdown' );
  }

}

sub get_active_sites {
  
  my $db = IBEX::DB->create();
  
  my $sites = [];
  my $query = "SELECT site FROM org WHERE status = 'A'";
  while ( defined( my $row = $db->select_rows( $query ) ) ) {
    push @{ $sites }, $row->{ site };
  }
  
  return $sites;
}

sub valid_get_files_sites_results {
  my $order = shift;
  
  my $results = [];
  foreach my $key (sort {$a <=> $b} keys %{ $order } ) {
    next if $order->{ $key } =~ /000000000000001$/;
      push @{ $results }, {
         'filename' => $order->{ $key },
          'type' => TRIGGER_TYPE(),
          'module' => TRIGGER_MODULE(),
          'regex' => qr/^\d{14}$/,
      };
    }
  
  return $results;
}

sub valid_get_files_staging_results {
  my $directory= shift;
  
  my $results = [];
  foreach my $file (sort keys %{ FILES() } ) {
    next if $file eq '000000000000001';
    
    push @{ $results }, {
      'filename' => sprintf ('%s\%s', $directory, $file),
      'type' => TRIGGER_TYPE(),
      'module' => TRIGGER_MODULE(),
      'regex' => qr/^\d{14}$/,
      
    };
    
  }
  
  return $results;
}

sub create_invalid_site_directory {
  my $site = shift;
  
  my $invalid_site_directory = sprintf( '%s\%s', QUEUE(), $site);
  open (OUT, ">", $invalid_site_directory) || die "Cannot create file $invalid_site_directory: $!";
  print OUT "test";
  close(OUT);
  
  return $invalid_site_directory;
  
}
  

sub valid_interface {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound HIE - Provide and Register',
    'module'      => {
      'queue'   => { 'directory' => QUEUE() },
      'options' => {
        'sort'      => 'directory',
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
        'document_type' => {
          'val' => 'CCD',
          'label' =>
              'Document to send',
          'select' => 'CCD|CCDA',
        },
        'hie_pnr' => {
          'priority'   => 1,
          'label'      => 'Provide and Register - {SITE}\{IBEX} ',
          'val'        => 'HIE_PROVIDE_AND_REGISTER',
          'type'       => 'trigger',
          'file_regex' => '^\\d{14}$',
          'module'     => 'TransferTool::Trigger::HIEProvideAndRegister'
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
  lives_ok { $arguments{ patient } = IBEX::Patient->new( db => $arguments{ db } ) }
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

sub create_cleanup_files {
  my ($directory, $extend) = @_;
  
  my $fh;
  my $filename = sprintf ('%s\deleteme.txt', $directory);
  open ($fh, '>', $filename) || die "Cannot open file $filename: $!";
  print $fh "deleteme";
  close($fh);
  
  my $time = CURRENT_TIME() - ( 60 * 10 ) - $extend;
  utime $time, $time, $filename;
}

sub create_fake_site_triggers {
  my ($directory, $sites ) = @_;
  
  my $order = {};
  foreach my $site ( sort {$a <=> $b} @{ $sites }) {
    my $site_directory = sprintf( '%s\%s', QUEUE(), $site);
    make_path $site_directory || die "Unable to create directory $site_directory: $!";
    create_fake_triggers($site_directory, $site, $order);
    
  }
  
  return $order;
}

sub create_poe_triggers {
  my ($directory ) = @_;
  
  my $test_patient = get_test_patient();
  my $site_directory = sprintf( '%s\%s', QUEUE(), $test_patient->get_field('site'));
  my $trigger_file = sprintf('%s\%s', $site_directory, $test_patient->ibex());
  my $fh;
  make_path $site_directory || die "Unable to create directory $site_directory: $!";
  open ($fh, '>', $trigger_file) || die "Cannot open file $trigger_file: $!";
  print $fh "38|D|3217\n";
  close($fh);
  
}


sub create_fake_triggers {
  my ($directory, $offset, $order) = @_;
  
  $offset = 0 unless defined $offset;
  $order = {} unless defined $order;
  
  foreach my $file (keys %{ FILES() }) {
    my $trigger_file = sprintf( '%s\%s', $directory, $file);
    my $fh;
    open ($fh, '>', $trigger_file) || die "Cannot open file $trigger_file: $!";
    print $fh "38|D|3217\n";
    close($fh);
    
    my $time = FILES()->{ $file } - (($offset * 60) - ($file * 1));
    $order->{ $time } = $trigger_file;
    utime $time, $time, $trigger_file;
  }
  make_path sprintf( '%s\19980303142000', $directory) || die "Cannot create directory: $!";
  
  return $order;
  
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



