############################################################################
## CLASS ATNA::AuditMessage
############################################################################
package ATNA::AuditMessage;

use strict;

use MIME::Base64 qw(encode_base64);
use HIE::Time;
use ATNA::Constant qw(:rfc-3881);
use ATNA::Constant::CodedValue qw(:codes);

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $event) = @_;
    
    my $xml = _init($event);
    return bless (\$xml => $class);
}

##**************************************************************************
## OPERATORS
##**************************************************************************
use overload q("") => 'stringify';

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## METHOD ATNA::AuditMessage->stringify
## -------------------------------------------------------------------------
sub stringify {
    my ($self) = @_;
    
    return $$self;
}

##**************************************************************************
## PRIVATE METHODS/SUBROUTINES
##**************************************************************************
## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_init
## -------------------------------------------------------------------------
sub _init {
    my ($event) = @_;
    
    my $host = $event->{'HostAddress'} || $event->{'HostName'};
    my $msg = '<?xml version="1.0" encoding="utf-8"?><AuditMessage>';

    $msg .= _create_event_xml($event);
         
    ## Generate message specified for Document Consumer/Source roles   
    if ($event->{EventID} eq EVID_APPLICATION_ACTIVITY) {
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ApplicationName'}.'@'.$host,
                'AlternativeUserID'     => $event->{'ComponentName'},
                'UserIsRequestor'       => 'false',
                'NetworkAccessPointID'  => $host,
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_APPLICATION));
        $msg .= _create_audit_source_xml($event);        
    }
    elsif ($event->{EventID} eq EVID_SECURITY_ALERT) {
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ApplicationName'}.'@'.$host,
                'AlternativeUserID'     => $event->{'ComponentName'},
                'UserIsRequestor'       => 'false',
                'NetworkAccessPointID'  => $host,
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_SECURITY_ALERT));
        $msg .= _create_audit_source_xml($event);        
    }
    elsif ($event->{EventID} eq EVID_EXPORT) {  
        ## ITI TF-2b 3.41.7.1.1 ITI-41 (provide and register document set-b)          
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ReplyTo'} || 'http://',
                'AlternativeUserID'     => $event->{'ApplicationName'}.'@'.$host,
                'UserIsRequestor'       => 'true',
                'NetworkAccessPointID'  => $host,
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_SOURCE));
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ServiceEndPoint'},
                'UserIsRequestor'       => 'false',
                'NetworkAccessPointID'  => _hostname($event->{'ServiceEndPoint'}),
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_DESTINATION));
        $msg .= _create_audit_source_xml($event);        
        $msg .= _create_patient_object_xml($event);
        $msg .= _create_submissionset_object_xml($event);    
    }
    elsif ($event->{EventID} eq EVID_IMPORT) {
        ## ITI TF-2b 3.43.6.1.1 ITI-43 (retrieve document set)   
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ServiceEndPoint'},
                'UserIsRequestor'       => 'false',                                                  
                'NetworkAccessPointID'  => $host,       
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_SOURCE));
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ReplyTo'} || 'http://',
                'AlternativeUserID'     => $event->{'ApplicationName'}.'@'.$host,  
                'UserIsRequestor'       => 'true',
                'NetworkAccessPointID'  => _hostname($event->{'ServiceEndPoint'}),
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_DESTINATION));
        $msg .= _create_audit_source_xml($event);        
        $msg .= _create_patient_object_xml($event);
        $msg .= _create_document_object_xml($event); 
    }
    elsif ($event->{EventID} eq EVID_QUERY) {
        ## ITI TF-2a ITI-9  3.9.5.1.1  (PIX query)
        ## ITI TF-2a ITI-18 3.18.5.1.1 (XDS stored query)
        ## ITI TF-2a ITI-21 3.21.5.1.1  (PIX query)
        my $user_id = ($event->{'EventTypeCode'} eq EVTC_PIX_QUERY ||
                       $event->{'EventTypeCode'} eq EVTC_PDQ_QUERY)?
            $event->{'HostName'}.'|'.$event->{'ApplicationName'} :
            $event->{'ReplyTo'} || 'http://';
        $msg .= _create_active_participant_xml(
                'UserID'                => $user_id,
                'AlternativeUserID'     => $event->{'ApplicationName'}, ## M for PIX, U for XDS
                'UserIsRequestor'       => 'true',
                'NetworkAccessPointID'  => $host,
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_SOURCE));
        $msg .= _create_active_participant_xml(
                'UserID'                => $event->{'ServiceEndPoint'},
                'UserIsRequestor'       => 'false',
                'NetworkAccessPointID'  => _hostname($event->{'ServiceEndPoint'}),
                'RoleIDCode'            => ATNA::Constant::CodedValue->new(RIDC_DESTINATION));
        $msg .= _create_audit_source_xml($event);        
        $msg .= _create_patient_object_xml($event);
        $msg .= _create_query_object_xml($event);    
    }
    $msg .= '</AuditMessage>';
    return $msg;
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_active_participant_xml
## -------------------------------------------------------------------------
sub _create_active_participant_xml {
    my %object = @_;
    return sprintf ('<ActiveParticipant UserIsRequestor="%s" '.
                    'UserID="%s" %s'.
                    'NetworkAccessPointTypeCode="%s" NetworkAccessPointID="%s">%s'.
                    '</ActiveParticipant>',
        $object{'UserIsRequestor'},
        _escape_xml($object{'UserID'}),
        $object{'AlternativeUserID'}? 'AlternativeUserID=" '.
            _escape_xml($object{'AlternativeUserID'}).'" ' : '',
        _network_point_id_type($object{'NetworkAccessPointID'}),
        $object{'NetworkAccessPointID'},
        $object{'RoleIDCode'}); 
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_audit_source_xml
## -------------------------------------------------------------------------
sub _create_audit_source_xml {
    my ($event) = @_;
    return sprintf ('<AuditSourceIdentification AuditEnterpriseSiteID="%s" AuditSourceID="%s">'.
                        '<AuditSourceTypeCode code="4"/></AuditSourceIdentification>',
                    _escape_xml($event->{'SiteID'}),
                    _escape_xml($event->{'LocationID'}));
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_document_object_xml
## -------------------------------------------------------------------------
sub _create_document_object_xml {
    my ($event) = @_;
    my $docs;
    foreach my $doc (@{$event->{'Documents'}}) {
        $docs .= sprintf ('<ParticipantObjectIdentification ParticipantObjectID="%s" '.
                    'ParticipantObjectTypeCode="%s" '.
                    'ParticipantObjectTypeCodeRole="%s">%s'.
                        '<ParticipantObjectName>%s</ParticipantObjectName>'.
                        '<ParticipantObjectDetail type="Repository Unique Id" value="%s"/>'.
                    '</ParticipantObjectIdentification>',
             $doc->{'UniqueID'},
             ATNA::Constant->new(OBJECT_SYSTEM),
             ATNA::Constant->new(ROLE_REPORT),
             ATNA::Constant::CodedValue->new(POTC_REPORT_NUMBER),
             $doc->{'HomeCommunityId'},
             encode_base64($doc->{'RepositoryId'}));
    }
    return $docs;
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_event_xml
## -------------------------------------------------------------------------
sub _create_event_xml {
    my ($event) = @_;
    return sprintf ('<EventIdentification EventDateTime="%s" EventOutcomeIndicator="%s" '.
                    'EventActionCode="%s">%s%s</EventIdentification>',
             HIE::Time::utc($event->{'Time'}),
             $event->{'Outcome'},
             $event->{'ActionCode'},
             $event->{'EventID'},
             $event->{'EventTypeCode'});
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_patient_object_xml
## -------------------------------------------------------------------------
sub _create_patient_object_xml {
    ## IHE CP: Due to privacy constraints, the audit message should not contain
    ## human-readable patient data. Patient names should be avoided
    my ($event) = @_;
    return $event->{'PatientName'}?
        sprintf ('<ParticipantObjectIdentification ParticipantObjectID="%s" '.
                    'ParticipantObjectTypeCode="%s" '.
                    'ParticipantObjectTypeCodeRole="%s">%s'.
                        '<ParticipantObjectName>%s</ParticipantObjectName>'.
                    '</ParticipantObjectIdentification>',
                _escape_xml($event->{'PatientID'}),
                ATNA::Constant->new(OBJECT_PERSON),
                ATNA::Constant->new(ROLE_PATIENT),
                ATNA::Constant::CodedValue->new(POTC_PATIENT_NUMBER),
                _escape_xml($event->{'PatientName'})):
        sprintf ('<ParticipantObjectIdentification ParticipantObjectID="%s" '.
                    'ParticipantObjectTypeCode="%s" '.
                    'ParticipantObjectTypeCodeRole="%s">%s'.
                    '</ParticipantObjectIdentification>',
                _escape_xml($event->{'PatientID'}),
                ATNA::Constant->new(OBJECT_PERSON),
                ATNA::Constant->new(ROLE_PATIENT),
                ATNA::Constant::CodedValue->new(POTC_PATIENT_NUMBER));
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_query_object_xml
## -------------------------------------------------------------------------
sub _create_query_object_xml {
    my ($event) = @_;
    if ($event->{'EventTypeCode'} eq EVTC_PIX_QUERY ||
        $event->{'EventTypeCode'} eq EVTC_PDQ_QUERY ) {
        return sprintf ('<ParticipantObjectIdentification ParticipantObjectID="%s" '.
                        'ParticipantObjectTypeCode="%s" '.
                        'ParticipantObjectTypeCodeRole="%s">%s'.
                            '<ParticipantObjectQuery>%s</ParticipantObjectQuery>'.
                            '<ParticipantObjectDetail type="MSH-10" value="%s"/>'.
                        '</ParticipantObjectIdentification>',
                    $event->{'ID'}, ## U for PIX
                    ATNA::Constant->new(OBJECT_SYSTEM),
                    ATNA::Constant->new(ROLE_QUERY),
                    ATNA::Constant::CodedValue->new(
                        $event->{'EventTypeCode'} eq EVTC_PIX_QUERY?
                            POTC_PIX_QUERY : POTC_PDQ_QUERY),
                    encode_base64($event->{'QPD'}),
                    encode_base64($event->{'MSH-10'}));
    }
    elsif ($event->{'EventTypeCode'} eq EVTC_REGISTRY_STORED_QUERY) {        
        return sprintf ('<ParticipantObjectIdentification ParticipantObjectID="%s" '.
                        'ParticipantObjectTypeCode="%s" '.
                        'ParticipantObjectTypeCodeRole="%s">%s'.
                            '<ParticipantObjectQuery>%s</ParticipantObjectQuery>'.
                        '</ParticipantObjectIdentification>',
                    $event->{'QueryID'},
                    ATNA::Constant->new(OBJECT_SYSTEM),
                    ATNA::Constant->new(ROLE_QUERY),
                    ATNA::Constant::CodedValue->new(POTC_REGISTRY_STORED_QUERY),
                    encode_base64($event->{'Query'}));
    }
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_create_submissionset_object_xml
## -------------------------------------------------------------------------
sub _create_submissionset_object_xml {
    my ($event) = @_;
    return sprintf ('<ParticipantObjectIdentification ParticipantObjectID="%s" '.
                    'ParticipantObjectTypeCode="%s" '.
                    'ParticipantObjectTypeCodeRole="%s">%s'.
                    '</ParticipantObjectIdentification>',
                _escape_xml($event->{'UniqueID'}),
                ATNA::Constant->new(OBJECT_SYSTEM),
                ATNA::Constant->new(ROLE_JOB),
                ATNA::Constant::CodedValue->new(POTC_SUBMISSION_SET_CLASSIFICATION_NODE));
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_escape_xml
## -------------------------------------------------------------------------
sub _escape_xml {
    my ($text) = @_;
    
    $text =~ s/&/&amp;/go;
    $text =~ s/</&lt;/go;
    $text =~ s/>/&gt;/go;
    $text =~ s/'/&apos;/go;
    $text =~ s/"/&quot;/go;
    return $text;
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_hostname
## -------------------------------------------------------------------------
sub _hostname {
    my ($endpoint) = @_;
    if ($endpoint =~ /^(https?:\/\/)*(.+?)[:\/]/) {
        return $2;
    }
    return $endpoint;
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::AuditMessage::_network_point_id_type
## -------------------------------------------------------------------------
sub _network_point_id_type {
    my ($id) = @_;
    if ($id =~ /\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}/) {
        return ATNA::Constant->new(TYPE_IP_ADDRESS);
    }
    elsif ($id =~ /^[A-Z0-9\.\:\\_-]+$/i) {
        return ATNA::Constant->new(TYPE_MACHINE_NAME);
    }
    return 0;
}

1;

__END__

=pod

PHI-export:
    Element             Attribute               Value           Comments 
    EventIdentification EventActionCode         R               DICOM Supplement 95, A.1.3.4  
                        EventDateTime           date/time  
                        EventOutcomeIndicator   0               RFC 3881 5.1.4  
    EventID             code                    110106          DICOM Supplement 95, A.1.3.4  
                        codeSystemName          DCM             DICOM Supplement 95, A.1.3.4  
                        displayName             Export          DICOM Supplement 95, A.1.3.4  

PHI-import:
    Element             Attribute               Value           Comments 
    EventIdentification EventActionCode         C               DICOM Supplement 95, A.1.3.5  
                        EventDateTime           date/time  
                        EventOutcomeIndicator   0               RFC 3881 5.1.4  
    EventID             code                    110107          DICOM Supplement 95, A.1.3.5  
                        codeSystemName          DCM             DICOM Supplement 95, A.1.3.5  
                        displayName             Import          DICOM Supplement 95, A.1.3.5  

3.16.4.1.5 PHI-query:
    Element             Attribute               Value           Comments 
    EventIdentification EventActionCode         E               DICOM Supplement 95, A.1.3.13  
                        EventDateTime           date/time  
                        EventOutcomeIndicator   0               RFC 3881 5.1.4  
    EventID             code                    110102          DICOM Supplement 95, A.1.3.13  
                        codeSystemName          DCM             DICOM Supplement 95, A.1.3.13  
                        displayName             Query           DICOM Supplement 95, A.1.3.13  

3.9.5.1.1 PIX Consumer Audit Message
    ParticipantObjectQuery the QPD segment of the query (base64 encoded)
    ParticipantObjectDetail type=MSH-10 (the literal string), value=the value of MSH-10 (base64 encoded)
    
    MSH|^~\&|Pulsecheck|site_one|ED|site_one|20091207063324||QBP^Q23^QBP_Q21|20091207|D|2.5|||||
    QPD|IHE PIX Query^Query for Corresponding Identifiers^IHEDEMO||123456789^^^HIMSS2005&1.3.6.1.4.1.21367.2005.1.1&ISO^PI||
    RCP|I||
=cut