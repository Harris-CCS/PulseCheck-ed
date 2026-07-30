############################################################################
## CLASS ATNA::Constant::CodedValue
############################################################################
package ATNA::Constant::CodedValue;

use strict;
use Exporter qw(import);

##**************************************************************************
## CONSTANTS
##**************************************************************************
use constant {
    
    ## EventID
    EVID_APPLICATION_ACTIVITY => {
        Name => 'EventID',
        Code => '110100',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Application Activity'
    },
    EVID_EXPORT => {
        Name => 'EventID',
        Code => '110106',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Export'
    },
    EVID_IMPORT => {
        Name => 'EventID',
        Code => '110107',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Import'
    },
    EVID_QUERY => {
        Name => 'EventID',
        Code => '110112',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Query'
    },
    EVID_SECURITY_ALERT => {
        Name => 'EventID',
        Code => '110113',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Security Alert'
    },
    
    ## RoleIDCode    
    RIDC_APPLICATION => {
        Name => 'RoleIDCode',       
        Code => '110150',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Application'        
    },
    RIDC_APPLICATION_LAUNCHER => {
        Name => 'RoleIDCode',       
        Code => '110151',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Application Launcher'        
    },
    RIDC_SECURITY_ALERT => {
        Name => 'RoleIDCode',
        Code => '110113',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Security Alert'
    },        
    RIDC_SOURCE => {
        Name => 'RoleIDCode',       
        Code => '110153',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Source'
    },
    RIDC_DESTINATION => {
        Name => 'RoleIDCode',       
        Code => '110152',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Destination'
    },

    ## EventTypeCode
    EVTC_USER_AUTHENTICATED => {
        Name => 'EventTypeCode',       
        Code => '110114',
        CodeSystemName=> 'DCM',
        DisplayName=> 'User Authenticated'
    },
    EVTC_APPLICATION_START => {
        Name => 'EventTypeCode',       
        Code => '110120',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Application Start'
    },
    EVTC_APPLICATION_STOP => {
        Name => 'EventTypeCode',       
        Code => '110121',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Application Stop'
    },
    EVTC_LOGIN => {
        Name => 'EventTypeCode',       
        Code => '110122',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Login'
    },
    EVTC_LOGOUT => {
        Name => 'EventTypeCode',       
        Code => '110123',
        CodeSystemName=> 'DCM',
        DisplayName=> 'Logout'
    },
    EVTC_NODE_AUTHENTICATION_FAILURE => {
        Name => 'EventTypeCode',       
        Code => 'ITI-19',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Node Authentication Failure'
    },
    EVTC_PROVIDE_AND_REGISTER_DOCUMENT_SET => {
        Name => 'EventTypeCode',       
        Code => 'ITI-15',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Provide and Register Document Set'
    },
    EVTC_PROVIDE_AND_REGISTER_DOCUMENT_SET_B => {
        Name => 'EventTypeCode',       
        Code => 'ITI-41',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Provide and Register Document Set-b'
    },
    EVTC_RETRIEVE_DOCUMENT_SET => {
        Name => 'EventTypeCode',       
        Code => 'ITI-43',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Retrieve Document Set'
    },
    EVTC_PIX_QUERY => {
        Name => 'EventTypeCode',       
        Code => 'ITI-9',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'PIX Query'
    },
    EVTC_PDQ_QUERY => {
        Name => 'EventTypeCode',       
        Code => 'ITI-21',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Patient Demographics Query'
    },       
    EVTC_PATIENT_RECORD_EVENT => {
        Name => 'EventTypeCode',       
        Code => 'ITI-10',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Patient Record Event'
    },
    EVTC_REGISTRY_STORED_QUERY => {
        Name => 'EventTypeCode',       
        Code => 'ITI-18',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Registry Stored Query'
    },
    
    ## ParticipantObjectIDTypeCode
    POTC_PATIENT_NUMBER => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => '2',
        CodeSystemName=> 'RFC-3881',
        DisplayName=> 'Patient Number'
    },
    POTC_PIX_QUERY => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => 'ITI-9',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'PIX Query'
    },
    POTC_PDQ_QUERY => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => 'ITI-21',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Patient Demographics Query'
    },
    POTC_REGISTRY_STORED_QUERY => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => 'ITI-18',
        CodeSystemName=> 'IHE Transactions',
        DisplayName=> 'Registry Stored Query'
    },    
    POTC_REPORT_NUMBER => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => '9',
        CodeSystemName=> 'RFC-3881',
        DisplayName=> 'Report Number'
    },    
    POTC_URI => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => '12',
        CodeSystemName=> 'RFC-3881',
        DisplayName=> 'URI'
    },
    POTC_SUBMISSION_SET_CLASSIFICATION_NODE => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => 'urn:uuid:a54d6aa5-d40d-43f9-88c5-b4633d873bdd',
        CodeSystemName=> 'IHE XDS Metadata',
        DisplayName=> 'Submission Set Classification Node'
    },
    POTC_FOLDER_CLASSIFICATION_NODE => {
        Name => 'ParticipantObjectIDTypeCode',       
        Code => 'urn:uuid:d9d542f3-6cc4-48b6-8870-ea235fbc94c2',
        CodeSystemName=> 'IHE XDS Metadata',
        DisplayName=> 'Folder Classification Node'
    },
};

##**************************************************************************
## GLOBAL VARIABLES;
##**************************************************************************
our @CODED_EVENTS = (
    'EVID_APPLICATION_ACTIVITY', 'EVID_EXPORT', 'EVID_IMPORT', 'EVID_QUERY',
    'EVID_SECURITY_ALERT',
    'EVTC_USER_AUTHENTICATED', 'EVTC_APPLICATION_START', 'EVTC_APPLICATION_STOP', 
    'EVTC_LOGIN', 'EVTC_LOGOUT', 'EVTC_NODE_AUTHENTICATION_FAILURE',
    'EVTC_PROVIDE_AND_REGISTER_DOCUMENT_SET_B', 'EVTC_RETRIEVE_DOCUMENT_SET',
    'EVTC_PIX_QUERY', 'EVTC_PDQ_QUERY', 'EVTC_REGISTRY_STORED_QUERY',
);
our @CODED_ROLEIDS = ( 'RIDC_APPLICATION', 'RIDC_SOURCE', 'RIDC_DESTINATION',
                       'RIDC_SECURITY_ALERT' );
our @CODED_POTYPES = (
    'POTC_PATIENT_NUMBER', 'POTC_REPORT_NUMBER', 'POTC_PIX_QUERY',
    'POTC_PDQ_QUERY', 'POTC_SUBMISSION_SET_CLASSIFICATION_NODE',
    'POTC_REGISTRY_STORED_QUERY',
);
our @EXPORT_OK = ( @CODED_EVENTS, @CODED_ROLEIDS, @CODED_POTYPES );

our %EXPORT_TAGS = (
    'codes'     => [ @CODED_EVENTS, @CODED_ROLEIDS, @CODED_POTYPES ],
    'events'    => [ @CODED_EVENTS ],
);

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $constant) = @_;
    my $export = undef;
    foreach my $symbol (@EXPORT_OK) {
        if (__PACKAGE__->$symbol eq $constant) {
            $export++;
            last;
        }
    }
    $export || die __PACKAGE__.":: not an instance of ".__PACKAGE__;
    return bless($constant => $class);
}

##**************************************************************************
## OPERATORS
##**************************************************************************
use overload q("") => 'stringify';
use overload q(eq) => 'equals';

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD ATNA::Constant::CodedValue->stringify()
## -------------------------------------------------------------------------
sub stringify {
    my ($self) = @_;
    return sprintf '<%s code="%s" codeSystemName="%s" displayName="%s"/>',
        $self->{'Name'},
        $self->{'Code'},
        $self->{'CodeSystemName'},
        $self->{'DisplayName'};
}

## -------------------------------------------------------------------------
## METHOD ATNA::Constant::CodedValue->equals(ATNA::Constant::<constant>)
## -------------------------------------------------------------------------
sub equals {
    my ($self, $constant) = @_;
    return ($self->{'Code'} eq $constant->{'Code'}) &&
           ($self->{'CodeSystemName'} eq $constant->{'CodeSystemName'});
}


1;

__END__

=pod

=head1 NAME

=back

ATNA::Constant::CodedValue represents a coded value.

=head1 REFERENCE

=item 1. IHE ITI TF-2

=item 2. DICOM SUP95

=over

=head1 SYNOPSIS

=back

use ATNA::Constant::CodedValue qw(:codes);

my $id = ATNA::Constant::CodedValue->new(EVID_EXPORT);

The constructor will validate the value, and throw an exception in case the
value is not defined and exported from this class.

=over

=head1 DESCRIPTION

=back

ATNA::Constant::CodedValue contains IHE ITI TF-2 and DICOM SUP95 predefined
coded value types, and provides the facility for user defined types. The entry
refers to a hash table with the definitions of the corresponding Code,
CodeSystemName and DisplayName.

=over

=head1 METHODS

=back

=item ATNA::Constant::CodedValue->stringy

The method returns the coded value as an XML element, e.g. calling $id->stringy()
from the last example will return string:

<EventID Code="110106" CodeSystemName="DCM" DisplayName="Export"/>

The class overloaded the string operator "", therefore usually this method does
not need to be called explicitly.

=over

=cut