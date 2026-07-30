#!/usr/bin/perl
use strict;

use Test::More tests => 36;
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

use TestMethods;

use_ok('triggerxml_transfer');
use_ok('IBEX::DB');
use_ok('TransferTool::Logger');
use_ok('TransferTool::POE::Queue');
use_ok('TransferTool::Config::Interface');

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
  'root'              => undef,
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
  'trigger_directory' => tempdir(),
};

# Constructor - Arguments hashref
my $triggerxml_transfer;
lives_ok { $triggerxml_transfer = triggerxml_transfer->new() }
'Constructor - No Arguments';
isa_ok( $triggerxml_transfer, 'triggerxml_transfer' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
  is(
    $triggerxml_transfer->$key(),
    DEFAULT_ARGUMENTS()->{ $key },
    "Verifying default '$key' value"
  );
}

# Verify setter check
my $result;
lives_ok { $result = $triggerxml_transfer->validate() }
  'Verify validate() fails without configuration';
  
# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok { $triggerxml_transfer = triggerxml_transfer->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $triggerxml_transfer, 'triggerxml_transfer' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $triggerxml_transfer->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

lives_ok { $result = $triggerxml_transfer->validate() }
'Attempting to validate triggerxml_transfer (valid configuration)';
is(
  $result,
  triggerxml_transfer::SUCCESS(),
  'Verify call to validate results in a SUCCESS'
);
is_deeply(
  [ ],
  $triggerxml_transfer->errors(),
  'Check errors.'
);

create_files();

lives_ok { $triggerxml_transfer->create_session() } 'Creating POE session';

POE::Session->create(
  inline_states => {
    _start => \&start_poe_test,
    create_files => \&create_files,
    _stop  => \&stop_poe_test,
  }
);

POE::Kernel->run();
exit;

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

sub valid_interface {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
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
        'ensemble_url' => {
          'val'    => 'http://ROSS-INTDEV:9980/trigger',
          'label'  => 'Ensemble URL',
          'size' => '50'
        },
        'ssl_client_key' => {
          'val'    => 'client.key',
          'label'  => 'SSL client private key',
          'size' => '50'
        },
        'ssl_client_certificate' => {
          'val'    => 'client.crt',
          'label'  => 'SSL client certificate',
          'size' => '50'
        },
        'ssl_version' => {
          'label'  => 'SSL Version',
          'select' => 'SSLv3',
          'val'    => 'SSLv3',
        },
        'use_ssl' => {
          'label'  => 'SSL Version',
          'select' => 'YES|NO',  
          'val'    => 'NO',
        },
        'http_timeout' => {
          'val' => '60',
          'label' => 'HTTP Timeout',
          'size' => '5'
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

sub create_files {
  my $directory = TEST_ARGUMENTS()->{ trigger_directory };

  my @files;
  push @files, 'NOTVALID.xml';
  push @files, '00000123.xml';
  
  foreach my $file ( @files ) {

    my $filename = sprintf( '%s\%s', $directory, $file );
    open( OUT, '>', $filename ) || die "Cannot open file: $filename";
    print OUT valid_trigger_xml();
    close(OUT);

  }

}

sub valid_trigger_xml {
  return <<TRIGGERXML;
  <Trigger ID="12344321" Site="1" Type="TRIAGE" Timestamp="2002-05-30T09:30:10-06:00">
  <Patient>
    <AccountNumber>123456789</AccountNumber>
    <IBEX>20120712100657</IBEX>
    <EMPI>EMPI123456789</EMPI>
    <MedicalRecordNumber>MRN123456789</MedicalRecordNumber>
  </Patient>
  <Data>
    <UserID>1234</UserID>
  </Data>
</Trigger>
TRIGGERXML

}


