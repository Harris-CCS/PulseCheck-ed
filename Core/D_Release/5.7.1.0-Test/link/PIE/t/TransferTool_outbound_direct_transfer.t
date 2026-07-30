#!/usr/bin/perl
use strict;

# Add link\pie\modules and ibex\root\t to program
use lib '..\modules';
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use Test::More tests => 44;
use File::Temp qw/ tempfile tempdir :POSIX/;
use Test::Exception;
use Test::Output;
use TestMethods;
use File::Basename;

use constant { QUEUE => tempdir(), };

use_ok('outbound_direct_transfer');
use_ok('IBEX::DB');
use_ok('IBEX::Patient');
use_ok('TransferTool::Logger');
use_ok('TransferTool::POE::Queue');
use_ok('TransferTool::Config::Interface');

my $site = get_test_site();
my $doctor = get_test_user( $site, 'D' );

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

# Constructor - Arguments hashref
my $outbound_direct_transfer;
lives_ok { $outbound_direct_transfer = outbound_direct_transfer->new() }
'Constructor - No Arguments';
isa_ok( $outbound_direct_transfer, 'outbound_direct_transfer' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
    is( $outbound_direct_transfer->$key(),
        DEFAULT_ARGUMENTS()->{$key},
        "Verifying default '$key' value"
    );
}

# -------------------- validate --------------------
my $result;
lives_ok { $result = $outbound_direct_transfer->validate() }
'Calling validate() without configuration';
is( $result, outbound_direct_transfer::FAILURE(), "Check result" );

# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok {
    $outbound_direct_transfer = outbound_direct_transfer->new($arguments);
}
'Constructor - Arguments hashref';
isa_ok( $outbound_direct_transfer, 'outbound_direct_transfer' );

# -------------------- load_doctor --------------------
lives_ok { $result = $outbound_direct_transfer->load_doctor($doctor) }
'Calling load_doctor with valid drs.num';
is( $result, outbound_direct_transfer::SUCCESS(), "Check result" );
isa_ok( $outbound_direct_transfer->doctor(), 'IBEX::Drs' );
lives_ok { $result = $outbound_direct_transfer->load_doctor(987654321) }
'Calling load_doctor with invalid drs.num';
is( $result, outbound_direct_transfer::FAILURE(), "Check result" );
is( $outbound_direct_transfer->doctor(),
    undef, "Verify doctor is undefined." );

my $trigger = { 'filename' => create_valid_trigger($doctor), };
my $error;
lives_ok { $error = $outbound_direct_transfer->process_trigger( {}, $trigger) }
'Calling process_trigger with valid drs.num';
is( $error, undef, "Check result" );

lives_ok { $error = $outbound_direct_transfer->process_trigger( {}, {} ) }
'Calling load_doctor with no filename';
is( $error,
    sprintf(
        outbound_direct_transfer::ERROR_UNABLE_DETERMINE_DOCTOR(),
        'UNDEFINED'
    ),
    "Check result"
);

lives_ok {
    $error = $outbound_direct_transfer->process_trigger( {},
        { filename => 'X:\invalid\file.txt' } );
}
'Calling load_doctor with invalid file';
is( $error,
    sprintf(
        outbound_direct_transfer::ERROR_UNABLE_DETERMINE_DOCTOR(),
        'file.txt'
    ),
    "Check result"
);

my $filename = create_invalid_trigger_bad_doctor();
lives_ok {
    $error = $outbound_direct_transfer->process_trigger( {},
        { filename => $filename } );
}
'Calling load_doctor with invalid file (bad doctor)';
is( $error,
    sprintf(
        outbound_direct_transfer::ERROR_INVALID_DOCTOR_ID(), 8765309123123
    ),
    "Check result"
);

$filename = create_invalid_trigger_bad_xml();
lives_ok {
    $error = $outbound_direct_transfer->process_trigger( {},
        { filename => $filename } );
}
'Calling load_doctor with invalid file (bad xml)';
is( $error,
    sprintf(
        outbound_direct_transfer::ERROR_UNABLE_DETERMINE_DOCTOR(),
        basename($filename)
    ),
    "Check result"
);

sub create_valid_trigger {
    my $doctor = shift;

    my ( $filehandler, $filename ) = tempfile();

    print $filehandler <<TRIGGER;
    <message>
            <attachments>
                    <externalId>57F44D24-CDB1-4354-AC90-7215453F328F</externalId> 
                    <generate>true</generate> 
                    <id>1</id> 
                    <mimeType>application/ccd+xml</mimeType> 
            </attachments>
            <attachments>
                    <content>hello!</content> 
                    <externalId>5984ACCD-C6B7-42C2-A47E-62D7E5EE2140</externalId> 
                    <generate>false</generate> 
                    <id>2</id> 
                    <mimeType>text/plain</mimeType> 
            </attachments>
            <body>blah blah blah</body>
            <externalId>E6917B32-EACC-46B7-AAD3-9BFC2B27FC63</externalId>
            <folderId>0</folderId>
            <folderName/>
            <id>1</id>
            <messageDateTime>2014-04-17 14:45:20.9049505 -05:00</messageDateTime>
            <patientId>12345678901234</patientId>
            <recipients>
                    <directAddress>seanphelan\@blah.com</directAddress> 
                    <name>Sean Phelan</name> 
                    <userId>0</userId> 
            </recipients>
            <recipients>
                    <directAddress>someguy\@blah.com</directAddress> 
                    <name>Some Guy</name> 
                    <userId>0</userId> 
            </recipients>
            <senderDirectAddress>anthonyrubin\@whatever.com</senderDirectAddress>
            <senderName>Anthony Rubin</senderName>
            <senderUserId>$doctor</senderUserId>
            <status/>
            <subject>Test</subject>
    </message>
TRIGGER
    close($filehandler);

    return $filename;

}

sub create_invalid_trigger_bad_doctor {

    my ( $filehandler, $filename ) = tempfile();

    print $filehandler <<TRIGGER;
    <message>
            <attachments>
                    <externalId>57F44D24-CDB1-4354-AC90-7215453F328F</externalId> 
                    <generate>true</generate> 
                    <id>1</id> 
                    <mimeType>application/ccd+xml</mimeType> 
            </attachments>
            <attachments>
                    <content>hello!</content> 
                    <externalId>5984ACCD-C6B7-42C2-A47E-62D7E5EE2140</externalId> 
                    <generate>false</generate> 
                    <id>2</id> 
                    <mimeType>text/plain</mimeType> 
            </attachments>
            <body>blah blah blah</body>
            <externalId>E6917B32-EACC-46B7-AAD3-9BFC2B27FC63</externalId>
            <folderId>0</folderId>
            <folderName/>
            <id>1</id>
            <messageDateTime>2014-04-17 14:45:20.9049505 -05:00</messageDateTime>
            <patientId>12345678901234</patientId>
            <recipients>
                    <directAddress>seanphelan\@blah.com</directAddress> 
                    <name>Sean Phelan</name> 
                    <userId>0</userId> 
            </recipients>
            <recipients>
                    <directAddress>someguy\@blah.com</directAddress> 
                    <name>Some Guy</name> 
                    <userId>0</userId> 
            </recipients>
            <senderDirectAddress>anthonyrubin\@whatever.com</senderDirectAddress>
            <senderName>Anthony Rubin</senderName>
            <senderUserId>8765309123123</senderUserId>
            <status/>
            <subject>Test</subject>
    </message>
TRIGGER
    close($filehandler);

    return $filename;

}

sub create_invalid_trigger_bad_xml {

    my ( $filehandler, $filename ) = tempfile();

    print $filehandler <<TRIGGER;
<DirectOutgoingMessage ID="83f66400-5780-11e3-949a-0800200c9a66" Timestamp="2013-05-03T11:28:42-05:00">
	<From ID="9876556789">sean_phelan\@picis.com</From>
	<To>
		<Address>Brad_Harum\@picis.com</Address>
		<Address>Deborah_Vose\@picis.com</Address>
	</To>
TRIGGER
    close($filehandler);

    return $filename;

}

sub create_test_arguments {

    # -- Verify pass arguemnts to constructor as hashref
    my %arguments = %{ TEST_ARGUMENTS() };
    lives_ok { $arguments{db} = IBEX::DB->create() }
    'Creating IBEX::DB object';
    lives_ok {
        $arguments{logger} = TransferTool::Logger->new( 'db',
            IBEX::DB->create('touchpoint') );
    }
    'Creating TransferTool::Logger object';
    lives_ok { $arguments{logger}->redirect_output( tmpnam() ) }
    'Redirecting STDOUT to logfile';
    lives_ok {
        $arguments{configuration}
            = TransferTool::Config::Interface->new( 'name', 'test' );
    }
    'Creating TransferTool::Config::Interface object';
    my $result;
    lives_ok {
        $result = $arguments{configuration}->parse( valid_interface() );
    }
    'Calling TransferTool::Config::Interface::parse with valid configuration';
    is( $result,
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
                    'priority' => 2,
                    'label'    => 'Remove From ER Trigger Type - 38_R_{IBEX}',
                    'val'      => 'REMOVE_FROM_ER',
                    'type'     => 'trigger',
                    'file_regex' => '38_R_\\d{14}',
                    'module'     => 'TransferTool::Trigger::Generic'
                },
                'update_staff_information' => {
                    'label' =>
                        'Update Staff Information Trigger Type - 65_{IBEX}',
                    'val'        => 'UPDATE_STAFF_INFORMATION',
                    'type'       => 'trigger',
                    'file_regex' => '65_\\d{14}',
                    'module'     => 'TransferTool::Trigger::Generic'
                },
                'cancel_discharge' => {
                    'label' => 'Cancel Discharge Trigger Type - 2a_{IBEX}',
                    'val'   => 'CANCEL_DISCHARGE',
                    'type'  => 'trigger',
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
