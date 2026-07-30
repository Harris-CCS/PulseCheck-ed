############################################################################
## CLASS ATNA::Channel
##
## The class provides the methods to send messages to ATNA record repository.  
############################################################################
package ATNA::Channel;

use strict;

use Win32;
use IO::Socket qw(inet_ntoa);
use Exporter qw(import);

use ATNA::AuditMessage qw(:constants);
use ATNA::SyslogTransport;
use ATNA::Constant qw(:iti-tf2);
use ATNA::Constant::CodedValue qw(:events);

use HIE::ObservableBuffer;

##**************************************************************************
## CONSTANTS (see RFC3881)
##**************************************************************************
sub OUTCOME_SUCCESS         { 0 }
sub OUTCOME_MINOR_FAILURE   { 4 }
sub OUTCOME_SERIOUS_FAILURE { 8 }
sub OUTCOME_MAJOR_FAILURE   { 12 }

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************
our $TRACE = 0;

our $AUTOLOAD;

our @EXPORT = qw(  
    OUTCOME_SUCCESS
    OUTCOME_MINOR_FAILURE
    OUTCOME_SERIOUS_FAILURE
    OUTCOME_MAJOR_FAILURE
);

##**************************************************************************
## STATIC VARIABLES (ATNA::Channel is singleton)
##**************************************************************************
my $singleton;

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $args) = @_;
	if (! $singleton) {
        eval {
    		$singleton = bless ({}, $class);
            $singleton->init($args);
        };
        if($@) {
            $singleton = undef;
            die $@;
        }
	}
	return $singleton;
}

##**************************************************************************
## DESTRUCTOR
##**************************************************************************
sub DESTROY { 1 }

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD ATNA::Channel->init()
## -------------------------------------------------------------------------
sub init {
    my ($self, $args) = @_;
    
    my $buffer = $args->{'ATNACachePath'};
    if($buffer !~ /^[A-Z\/\\]+/i) {
		## path must start with alphabeta, slash or backslash
        die __PACKAGE__.":: invalid ATNACachePath '$buffer'";
    }
    $self->{'_configuration'} = $args;
    $self->{'_configuration'}->{'HostName'} = Win32::NodeName;
    $self->{'_configuration'}->{'HostAddress'}
        = inet_ntoa(scalar gethostbyname(Win32::NodeName));
    $self->{'_transport'}
        = ATNA::SyslogTransport->new($self->{'_configuration'});
    $self->{'_buffer'} = HIE::ObservableBuffer->new($buffer);
    $self->{'_buffer'}->register_observer($self->{'_transport'});    
}

## -------------------------------------------------------------------------
## AUTOLOAD Methods
## -------------------------------------------------------------------------
sub AUTOLOAD {
    my ($self, $event) = @_;

    my ($action_code, $id, $type_code);
	
	if ($AUTOLOAD eq 'ATNA::Channel::log_provide_and_register_document_set_b') {
	    $action_code = ACTION_EXPORT;
	    $id = EVID_EXPORT;
	    $type_code = EVTC_PROVIDE_AND_REGISTER_DOCUMENT_SET_B;	
	}
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_retrieve_document_set') {
	    $action_code = ACTION_IMPORT;
	    $id = EVID_IMPORT;
	    $type_code = EVTC_RETRIEVE_DOCUMENT_SET;	
	}
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_registry_stored_query') {
	    $action_code = ACTION_QUERY;
	    $id = EVID_QUERY;
	    $type_code = EVTC_REGISTRY_STORED_QUERY;	
	}
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_pix_query') {
	    $action_code = ACTION_QUERY;
	    $id = EVID_QUERY;
	    $type_code = EVTC_PIX_QUERY;	
	}
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_pdq_query') {
	    $action_code = ACTION_QUERY;
	    $id = EVID_QUERY;
	    $type_code = EVTC_PDQ_QUERY;	
	}    
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_application_start') {
	    $action_code = ACTION_APPLICATION_ACTIVITY;
	    $id = EVID_APPLICATION_ACTIVITY;
	    $type_code = EVTC_APPLICATION_START;	
	}
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_application_stop') {
	    $action_code = ACTION_APPLICATION_ACTIVITY;
	    $id = EVID_APPLICATION_ACTIVITY;
	    $type_code = EVTC_APPLICATION_STOP;	
	}
	elsif ($AUTOLOAD eq 'ATNA::Channel::log_authentication_failure') {
	    $action_code = ACTION_SECURITY_ALERT;
	    $id = EVID_SECURITY_ALERT;
	    $type_code = EVTC_NODE_AUTHENTICATION_FAILURE;	
	}
	else {
	    die "$AUTOLOAD is undefined";
	}
    
	my $now = time;
    $event->{'ActionCode'}    = ATNA::Constant->new($action_code);	
    $event->{'EventID'}       = ATNA::Constant::CodedValue->new($id);
    $event->{'EventTypeCode'} = ATNA::Constant::CodedValue->new($type_code);
    $event->{'Time'}          = $now;

	my $configuration = $self->{'_configuration'};	
	foreach my $default ('ApplicationName', 'ComponentName', 'HostAddress',
						 'HostName', 'LocationID', 'SiteID') {
		$event->{$default} ||= $configuration->{$default};
	}

    $self->{'_buffer'}->enqueue(ATNA::AuditMessage->new($event), $now);
}

1;

__END__

=head1 NAME

ATNA::Channel - The channel to send messages to ATNA repository, this is a
singleton class.

=head1 REFERENCE

=item 1. IHE ITI TF-2

=item 2. DICOM SUP95

=item 3. RFC 3881 Security Audit and Access Accountability Message XML

=item 4. RFC 3164 The BSD syslog Protocol

=item 5. RFC 5424 The Syslog Protocol

=item 6. RFC 3195 Reliable Delivery for syslog

=item 7. RFC 1305 Network Time Protocol (NTP) version 3

=head1 SYNOPSIS

use ATNA::Channel;

## to turn on the trace (to STDERR) set $ATNA::Channel::TRACE to non-zero value.
$ATNA::Channel::TRACE = 1;

my ($channel, %config, %args);

%config = (

    ## Required:
    'SiteID'                	=> 'ABC Hospital',
    'LocationID'            	=> 'XYZ Department',
    'ApplicationName'       	=> 'TouchPoint',

    'ATNARepository'        	=> '127.0.0.1',
    'ATNACachePath'         	=> '.\ATNACache',
    'ATNARepositoryPort'     	=> 4003,
    'ATNARepositoryProtocol'	=> 'TCP',       # TCP/UDP
    'ATNAUseTLS'            	=> 1,           # True/False
	
    ## Optional (required when ATNAUseTLS is set):
    'ATNATLSCiphers'        	=> 'AES128-SHA;NULL-SHA',
    'ATNATLSCertFile'       	=> 'PEM\ABC.Cert.pem',
    'ATNATLSKeyFile'        	=> 'PEM\ABC.Key.pem',
    'ATNATLSCACertFile'     	=> 'PEM\CACert.pem',

    ## Optional:
    'ATNATLSPassPhrase'     	=> undef,	
    'ATNATLSCACertPath'     	=> 'PEM',
);

eval {

    $channel = new ATNA::Channel(\%config);
    
    ## PHI-Export
    %args = (
        ## Requred:
        'Outcome'         => OUTCOME_SUCCESS,
        'PatientID'       => 'b1eb37af3c^^^&1.3.6.1.4.1.21367.2005.3.7&ISO',
        'ServiceEndPoint' => 'http://xdsregistry/service_endpoint',
		'UniqueID'        => 'urn:uuid:bc50913f-3c04-4fe5-9640-80d0606d6b63'
		
        ## Optional (to override the global settings):
		'SiteID'          => 'ABC Hospital 123 Branch',
        'LocationID'      => 'XYZ Department',
		'PatientName'	  => 'John Doe',
		'ReplyTo'		  => 'http://myhost/asynccallback'
    );
	
    $channel->log_provide_and_register_document_set(\%args);
    
    ## PHI-Query
    %args = (
        ## Requred:
        'Outcome'         => OUTCOME_MINOR_FAILURE,
        'PatientID'       => 'b1eb37af3c^^^&1.3.6.1.4.1.21367.2005.3.7&ISO',
        'ServiceEndPoint' => 'http://xdsregistry/service_endpoint',
        'Query'           => "<?xml version='1.0' encoding='utf-8'?>".
                             "<soapenv:Envelope>".
                             "</soapenv:Envelope>",
							 
        ## Optional (to override the global settings):
		'SiteID'          => 'ABC Hospital 123 Branch',
        'LocationID'      => 'XYZ Department',
		'PatientName'	  => 'John Doe',
		'QueryID'		  => 'urn:uuid:f26abbcb-ac74-4422-8a30-edb644bbc1a9';
							 ## QueryID is mandatory for XDS stored queries
		'ReplyTo'		  => 'http://myhost/asynccallback'
    );
	
    $channel->log_registry_stored_query(\%args);
    
    ## PHI-Import
    %args = (
        ## Requred:
        'Outcome'         => OUTCOME_SUCCESS,
        'PatientID'       => 'b1eb37af3c^^^&1.3.6.1.4.1.21367.2005.3.7&ISO',
        'ServiceEndPoint' => 'http://xdsrepositoryb/service_endpoint',
		'ReplyTo'		  => 'http://',
		'Documents'		  => [
			{
				'UniqueID'	=> '2009.11.12.20091112090340', 
				'RepositoryId'	  => '1.3.6.1.4.1.21367.688900',
				'HomeCommunityId' => '1.3.6.1.4.1.21367.457890' },
			{
				'UniqueID'	=> '2009.11.12.20091112090345', 
				'RepositoryId'	  => '1.3.6.1.4.1.21367.688900',
				'HomeCommunityId' => '1.3.6.1.4.1.21367.457890' },
		],
        ## Optional (to override the global settings):
		'SiteID'          => 'ABC Hospital 123 Branch',
        'LocationID'      => 'XYZ Department',
		'PatientName'	  => 'John Doe',
    );
	
    $channel->log_retrieve_document_set(\%args);
	
    ## PIX-Query
    %args = (
        ## Requred:
        'Outcome'         => OUTCOME_SUCCESS,
        'PatientID'       => 'b1eb37af3c^^^&1.3.6.1.4.1.21367.2005.3.7&ISO',
        'ServiceEndPoint' => 'pix service endpoint',
        'QPD'             => 'QPD|IHE PIX Query^Query for Corresponding Identifiers^IHEDEMO||123456789^^^HIMSS2005&1.3.6.1.4.1.21367.2005.1.1&ISO^PI||',
        'MSH-10'          => 'MSH|^~\&|Pulsecheck|site_one|ED|site_one|20091207063324||QBP^Q23^QBP_Q21|20091207|D|2.5|||||',
		
        ## Optional (to override the global settings):
		'SiteID'          => 'ABC Hospital 123 Branch',
        'LocationID'      => 'XYZ Department',
		'PatientName'	  => 'John Doe',
    );
	
    $channel->log_pix_query(\%args);	
};
if (! $@) {
    print STDERR $@;
}

=head1 DESCRIPTION

ATNA::Channel is a facet layer of ATNA repository endpoint for XDS/XDS.b
Document Source and Consumer, PIX Consumer and Security Administrators.

=over

=head1 CONSTANTS

=item OUTCOME_SUCCESS

=item OUTCOME_MINOR_FAILURE

=item OUTCOME_SERIOUS_FAILURE

=item OUTCOME_MAJOR_FAILURE

=back

=head1 METHODS

=item ATNA::Channel->new

The ATNA::Channel constructor, see SYNOPSIS.

=item ATNA::Channel->log_registry_stored_query

=item ATNA::Channel->log_provide_and_register_document_set_b

=item ATNA::Channel->log_retrieve_document_set

=item ATNA::Channel->log_pix_query

=item ATNA::Channel->log_pdq_query

=item ATNA::Channel->log_application_start

=item ATNA::Channel->log_application_stop

=item ATNA::Channel->log_authentication_failure

=back

=head1 TODO

To validate the input parameters of AUTOLOAD for everyone's good. 

=cut

