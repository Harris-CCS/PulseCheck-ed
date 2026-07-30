#!/usr/bin/perl
use strict;

use lib '..\..\..\root';

use Test::More tests => 14;
use Test::Output;
use File::Temp qw/ tempdir :POSIX /;
use Test::Exception;
use Fcntl qw(:flock);
use Win32;
use File::Basename;
use File::Path qw(make_path);
use Cwd 'abs_path';
use File::Spec;

use POE;

use File::Temp qw/ tempfile /;

use_ok('IBEX::Utils');
use_ok('TransferTool::POE::Component');

# Default arguments
use constant TEST_ARGUMENTS => {
  'cmdqueue'          => tempdir(),
  'db'                => undef,
  'instance'          => 255,
  'local_root'        => undef,
  'logger'            => undef,
  'root'              => tempdir(),
  'trigger_directory' => tempdir(),
};

# Constructor - No Arguments
my $arguments = create_test_arguments();

my $component;
lives_ok { $component = TransferTool::POE::Component->new( $arguments ) }
'Constructor - No Arguments';
isa_ok( $component, 'TransferTool::POE::Component' );

foreach my $key ( keys %{ $arguments } ) {
  is(
    $component->$key(),
    $arguments->{ $key },
    "Verifying default '$key' value"
  );
}

POE::Session->create(
  inline_states => {
    _start => \&start_poe_test,
    _stop  => \&stop_poe_test,
    update_file => \&update_file,
  }
);

POE::Kernel->run();
exit;

sub update_file {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP ];
  
  configuration_file_valid_inactive( $arguments->{ configuration_file } );
  
}
sub start_poe_test {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP ];
  $kernel->delay( update_file => 30 );
  $kernel->delay( _stop => 80 );
}

sub stop_poe_test {
  my ( $kernel, $heap ) = @_[ KERNEL, HEAP];

  my $session = $kernel->alias_resolve( $component->alias() );
  if ( defined $session ) {
    my $result = $kernel->call( $session, 'shutdown' );
  }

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
  
  $arguments { local_root } = File::Spec->canonpath( IBEX::Utils::get_root() );
  $arguments{ configuration_file } = configuration_file_valid();

  return \%arguments;
}

sub configuration_file_valid {
  my ( $filehandler, $valid_xml ) = tempfile();
  
  
  my $directory = tempdir();
  print $filehandler <<XML;
  <instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<adt_triggers code="bil" description="Process ADT Triggers" product="PulseCheck">
				<module name="generic_transfer">
					<active>
						<label>Process ADT Triggers</label>
						<select>YES|NO</select>
						<val>YES</val>
					</active>
					<options sort="clean_up,interval, scan_on_startup,cancel_discharge,disposition_entered,remove_from_er,triage,update_patient_information,update_staff_info">
						<directory>
							<label>Queue directory</label>
							<size>40</size>
							<val>$directory</val>
						</directory>
						<clean_up>
							<label>Remove any file whose modified date is older than</label>
							<select>1:1 day|2:2 days|3:3 days|4:4 days|5:5 days|6:6 days|7:7 days</select>
							<val>7</val>
						</clean_up>
						<interval>
							<label>Number of seconds to scan folder</label>
							<size>5</size>
							<val>60</val>
						</interval>
						<scan_on_startup>
							<label>Scan directory on startup.  If set to false, it will scan directory after first interval has completed.</label>
							<select>YES|NO</select>
							<val>YES</val>
						</scan_on_startup>
						<disposition_entered>
							<file_regex>38_D_\\d{14}</file_regex>
							<label>Disposition Entered Trigger Type - 38_D_{IBEX}</label>
							<module>TransferTool::Trigger::Generic</module>
							<priority>1</priority>
							<type>trigger</type>
							<val>DISPOSITION_ENTERED</val>
							<size>75</size>
						</disposition_entered>
						<triage>
							<file_regex>36_\\d{14}</file_regex>
							<label>Triage Trigger Type - 36_{IBEX}</label>
							<module>TransferTool::Trigger::Generic</module>
							<type>trigger</type>
							<val>TRIAGE</val>
							<size>75</size>
						</triage>
					</options>
				</module>
			</adt_triggers>
		</paths>
	</outbound>
</instance>
XML
  close($filehandler);
  
  return $valid_xml;

}

sub configuration_file_valid_inactive {
  my $filename = shift;

  open(OUT, '>', $filename) || die "Cannot open file ($filename): $!";
  
  my $directory = tempdir();
  print OUT <<XML;
  <instance description="Transfers PulseCheck trigger files to ensemble for processing" title="Transfer Tool">
	<outbound description="Outbound Message">
		<paths>
			<adt_triggers code="bil" description="Process ADT Triggers" product="PulseCheck">
				<module name="generic_transfer">
					<active>
						<label>Process ADT Triggers</label>
						<select>YES|NO</select>
						<val>NO</val>
					</active>
					<options sort="clean_up,interval, scan_on_startup,cancel_discharge,disposition_entered,remove_from_er,triage,update_patient_information,update_staff_info">
						<directory>
							<label>Queue directory</label>
							<size>40</size>
							<val>$directory</val>
						</directory>
						<clean_up>
							<label>Remove any file whose modified date is older than</label>
							<select>1:1 day|2:2 days|3:3 days|4:4 days|5:5 days|6:6 days|7:7 days</select>
							<val>7</val>
						</clean_up>
						<interval>
							<label>Number of seconds to scan folder</label>
							<size>5</size>
							<val>60</val>
						</interval>
						<scan_on_startup>
							<label>Scan directory on startup.  If set to false, it will scan directory after first interval has completed.</label>
							<select>YES|NO</select>
							<val>YES</val>
						</scan_on_startup>
						<disposition_entered>
							<file_regex>38_D_\\d{14}</file_regex>
							<label>Disposition Entered Trigger Type - 38_D_{IBEX}</label>
							<module>TransferTool::Trigger::Generic</module>
							<priority>1</priority>
							<type>trigger</type>
							<val>DISPOSITION_ENTERED</val>
							<size>75</size>
						</disposition_entered>
						<triage>
							<file_regex>36_\\d{14}</file_regex>
							<label>Triage Trigger Type - 36_{IBEX}</label>
							<module>TransferTool::Trigger::Generic</module>
							<type>trigger</type>
							<val>TRIAGE</val>
							<size>75</size>
						</triage>
					</options>
				</module>
			</adt_triggers>
		</paths>
	</outbound>
</instance>
XML
 close(OUT);
 
}