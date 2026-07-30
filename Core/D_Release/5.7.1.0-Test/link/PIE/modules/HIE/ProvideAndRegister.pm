## XDS-B ProvideAndRegister class 
##
## The main objective of this class is to build the meta
## data that will be used to submit a document to a
## XDS repository
##
## Public Methods
##
## new()            - constructor creates SINGLETON object
## init()           - sets configuration and validates arguments required and optional 
## DESTROY          - undefines current SINGLETON and object reference
## get_meta         - returns the xml meta data for query
## get_docid        - returns current document uuid value
## get_subsetid     - returns current submission set uuid value
## get_content_type - returns content header for HTTP request
## 
## Private Methods
##
## _get_value - called by autoloader to retrieve values from $args
## _set_uuid  - creates a 36 character UUID string
## _check_config - checks to see if init() method was called
## _reset_config - clears all key/values from $args after get_meta() call
##
package HIE::ProvideAndRegister;

use strict;
use Data::UUID;
use HIE::Time;
use IBEX::Time;
use HIE::OIDFactory;
use Time::HiRes qw(gettimeofday);

use constant {
	'FAIL'		  => 0,
	'AUTHOR'          => 'urn:uuid:93606bcf-9494-43ec-9b4e-a7748d1a838d',
	'SUCCESS'	  => 1,
	'UNIQUEID'        => 'urn:uuid:2e82c1f6-a085-4c72-9da3-8640a32e42ab',
	'HASMEMBER'       => 'urn:uuid:a54d6aa5-d40d-43f9-88c5-b4633d873bdd',
	'PATIENTID'       => 'urn:uuid:58a6f841-87b3-4a3e-92fd-a8ffeff98427',
	'SOAP_ACTION'     => 'urn:ihe:iti:2007:ProvideAndRegisterDocumentSet-b',
	'SUBSET_UUID'     => 'urn:uuid:f26abbcb-ac74-4422-8a30-edb644bbc1a9', 
	'SUBSETAUTHOR'    => 'urn:uuid:a7058bb9-b4e4-4307-ba5b-e3f0ab85e12d',
	'DOCUMENTENTRY'   => 'urn:uuid:7edca82f-054d-47f2-a032-9b2a5b5186c1',
	'SUBSETUNIQUEID'  => 'urn:uuid:96fdda7c-d067-4183-912e-bf5ee74998a8',
	'SUBSETSOURCEID'  => 'urn:uuid:554ac39e-e3fe-47fe-b233-965d2a147832',
	'SUBSETPATIENTID' => 'urn:uuid:6b5aea1a-874d-4603-a4bc-96a0a7b38446',
};

our $AUTOLOAD;

## Package Globals
##
my  $args = {};
my  $singleton;
my  $oidfactory;
my  $document_unique_id;
my  $provider_content_type;
my  $submission_set_unique_id;

## Constructor - creates object
##
## Parameters 2
## 1. class
## 2. hash ref
##
sub new {
	my $class = shift;
	my $args  = shift;

	unless ( ref $singleton eq 'HIE::ProvideAndRegister' ) {
		$singleton  = {};
		bless( $singleton, $class );
	}

	return $singleton->init($args);
}

## init() - sets local $args hash
##
## Parameters 2
## 1. object
## 2. hash ref ( args )
##	 1. endpoint    - web service endpoint - required
##	 2. person      - person id value - required	
##	 3. noderep     - classification mappings and values - required	
##	 4. patinfo     - patient demo graphic information - required	
##	 5. providerid  - source OID submitting document - required	
##	 6. idtype      - assigning authority OID who created person id - required	
##	 7. soapelens   - schema namespace value for soap body - optional
##	 8. soapenvns   - schema namespace value for soap envelope - optional
##	 9. schema      - schema namespace location - Optional 
##	10. namespace   - additional field for person id string - Optional 
##	11. multi_pix   - creates a place holder for meta to use for several submits - Optional 
##	12. author      - institution that created the document value from ORG or defaults to "PulseCheck Hospital" - Optional 
##	13. authorperson - person who created the document default is PulseCheck - Optional 
##	14. language     - language used to encode document - Optional
##	15. includetimezone - including time zone in date time value
##
sub init {
	my $self = shift;

	## args is globally defined
	##
	$args = shift;

	## Required - repository web service endpoint
	##
	if ( exists $args->{'endpoint'} && $args->{'endpoint'} =~ /\S/ ) {
		$args->{'endpoint'} =~ s/^[^a-z]+//i;
		unless ( $args->{'endpoint'} =~ /^(http|https)\:\/\//i  ) {
			die __PACKAGE__."::_init() HIE Repository Endpoint not formatted properly - $args->{'endpoint'}";
		}
	} else {
		die __PACKAGE__."::_init() HIE Repository endpoint missing - required parameter";
	  }

	## Required - Patient Identifier person id 
	##
	unless ( exists $args->{'person'} && $args->{'person'} =~ /\S/ ) {
		die __PACKAGE__."::_init() HIE Repository Person ID missing";
	}

	## Required - Classification codes for node representation entries 
	##
	unless ( exists $args->{'noderep'}        && 
	     ref $args->{'noderep'} eq 'HASH' && 
	     scalar(keys %{$args->{'noderep'}}) ) {
		die __PACKAGE__."::_init() Classification noderep codes are missing";
	}

	## Required - patient information
	##
	unless ( exists $args->{'patinfo'}        &&
	     ref $args->{'patinfo'} eq 'HASH' &&
	     scalar(keys %{$args->{'patinfo'}}) ) {
		die __PACKAGE__."::_init() patient information missing";
	}

	## Required - Source OID or Picis OID 1.3.6.1.4.1.23279
	##
	if ( exists $args->{'providerid'} && $args->{'providerid'} =~ /\S/ ) {
		$args->{'providerid'} =~ s/\.$//;
		$oidfactory = HIE::OIDFactory->new($args->{'providerid'});
	} else {
		die __PACKAGE__."::_init() failed no source provider OID value option name providerid";
	  }

	## assigning authority OID ISO extension usually 
	##
	unless ( exists $args->{'idtype'} && $args->{'idtype'} =~ /\S/ ) {
		die __PACKAGE__."::_init() Assigning authority OID missing";
	}

	## Optional - Source service triage for start and dispo for stop
	##
	$args->{'svcstart'} = ( exists $args->{'patinfo'}->{'ibex'} && $args->{'patinfo'}->{'ibex'} =~ /\S/ 
				    ? $args->{'patinfo'}->{'ibex'}: IBEX::Time::timestamp() );

	## Optional - Source exit date setting
	##
	$args->{'svcstop'} = ( exists $args->{'patinfo'}->{'exitdate'} && $args->{'patinfo'}->{'exitdate'} =~ /\S/ 
				    ? $args->{'patinfo'}->{'exitdate'}: IBEX::Time::timestamp((time() + 1)) );

	## Optional - Soap element name space 
	##
	$args->{'soapelens'} = ( exists $args->{'soapelens'} && $args->{'soapelens'} =~ /\S/ 
				    ? $args->{'soapelens'}: 'wsa' );

	## Optional - Soap envelope name space 
	##
	$args->{'soapenvns'} = ( exists $args->{'soapenvns'} && $args->{'soapenvns'} =~ /\S/ 
				    ? $args->{'soapenvns'}: 'soapenv' );
	## Optional - Soap schema 
	##
	$args->{'schema'} = ( exists $args->{'schema'} && $args->{'schema'} =~ /\S/ 
				    ? $args->{'schema'}
				    : 'xmlns:soapenv="http://www.w3.org/2003/05/soap-envelope"'."\n".
				      'xmlns:wsa="http://www.w3.org/2005/08/addressing"' );

	$args->{'namespace'} = ( exists $args->{'namespace'} && $args->{'namespace'} =~ /\S/ 
				   ? $args->{'namespace'} : '' );

	## Optional - Used for setting a place holder when multiple OID domain 
	##            values are used for a single patient person id
	##
	$args->{'multi_pix'} = ( exists $args->{'multi_pix'} && $args->{'multi_pix'} ? 1 : 0 );

	## Source author institution name
	##
	$args->{'author'} = ( exists $args->{'author'} && $args->{'author'} 
				    ? $args->{'author'} : 'PulseCheck Hospital' );

	## Source author person name
	##
	$args->{'authorperson'} = ( exists $args->{'authorperson'} && $args->{'authorperson'} 
				    ? $args->{'authorperson'} : 'PulseCheck' );

	## Optional - Language encoding for document
	##
	$args->{'language'} = ( exists $args->{'language'} && $args->{'language'} 
				    ? $args->{'language'} : 'en-us' );
	
	return $self;
}

## Public methods 
################# 

## get_docid()
##
## parameters - 0
## 
## returns current document id value
## 
sub get_docid {
	return $document_unique_id;
}

## get_subsetid()
##
## parameters - 0
## 
## returns current submission set id value
## 
sub get_subsetid {
	return $submission_set_unique_id;
}

## parameters - 0
## 
## returns content header needed for http request
## 
sub get_content_type {
	return $provider_content_type;
}

## Autoload function returns configuration values
##
## parameters - 2
## 	1. object
##	2. key for $args 
##
## returns $args->{$key}
##
sub _get_value {
	my ($self, $value) = @_;

	if ( $value eq 'personid' ) {
		unless ( $args->{'multi_pix'} ) {
			return $args->{'person'}.'^^^'.$args->{'namespace'}.'&amp;'.$args->{'idtype'}.'&amp;ISO';
		}
		return '###MULTIPLE_OID_HOLDER###';
	}

	return $args->{$value};
}

## Builds meta data for PnR
##
## parameters - 1
##	1. object
## 
## returns XML formatted soap envelope and meta data
## 
sub get_meta {
	my $self = shift;

	unless ( $self->_check_config() ) {
		die __PACKAGE__."Failed to call init() method";
	}

	my $wsa          = $self->_get_soapelens(); 
	my $schemas      = $self->_get_schema();
	my $svcstop      = $self->_get_svcstop();
	my $soapenv      = $self->_get_soapenvns();
	my $patinfo      = $self->_get_patinfo();
	my $addrinfo     = $patinfo->{'addressinfo'};
	my $language     = $self->_get_language();
	my $sourceid     = $self->_get_providerid();
	my $mimeuuid     = $self->_set_uuid();
	my $contuuid     = $self->_set_uuid();
	my $endpoint     = $self->_get_endpoint();
	my $svcstart     = $self->_get_svcstart();
	my $nodereps     = $self->_get_noderep();
	my $authorhosp   = $self->_get_author();
	my $authorperson = $self->_get_authorperson();

	my $curr_time    = $args->{'includetimezone'} ?
			   HIE::Time::local_hl7_v3()  : 
			   IBEX::Time::timestamp();

	my $source_patid = $self->_get_personid();
	
	## Unique OID values
	##
	my $document_id           = $oidfactory->create();
	my $subsetid_value        = $oidfactory->create();
	my $uniqueid_value1       = $oidfactory->create();
	my $uniqueid_value2       = $oidfactory->create();
	my $submissionset01_id    = $oidfactory->create();
	my $association_id_value  = $oidfactory->create();

	## Assign documentID, submissionSetID and content type to global variables for public access 
	##
	$document_unique_id       = $document_id;
	$submission_set_unique_id = $uniqueid_value2;
	$provider_content_type    = $self->_set_provider_content_type($mimeuuid,$contuuid);

	my $pnr_content_header    = "--MIMEBoundaryurn_uuid_$mimeuuid\r\nContent-Type: application/xop+xml; charset=UTF-8; type=\"application/soap+xml\"\r\nContent-Transfer-Encoding: binary\r\nContent-ID: <0.urn:uuid:$contuuid>\r\n\r\n";

my $meta_body =<<"EOH";
<?xml version='1.0' encoding='UTF-8'?>
<$soapenv:Envelope
$schemas>
    <$soapenv:Header>
        <$wsa:To>$endpoint</$wsa:To>
        <$wsa:MessageID>urn:uuid:</$wsa:MessageID>
        <$wsa:Action>${\SOAP_ACTION}</$wsa:Action>
    </$soapenv:Header>
    <$soapenv:Body>
        <xdsb:ProvideAndRegisterDocumentSetRequest xmlns:xdsb="urn:ihe:iti:xds-b:2007">
        <lcm:SubmitObjectsRequest xmlns:lcm="urn:oasis:names:tc:ebxml-regrep:xsd:lcm:3.0">
        <rim:RegistryObjectList xmlns:rim="urn:oasis:names:tc:ebxml-regrep:xsd:rim:3.0">
          <rim:ExtrinsicObject id="$document_id" mimeType="text/xml"
           objectType="${\DOCUMENTENTRY}">
                 <rim:Slot name="creationTime">
                     <rim:ValueList>
                         <rim:Value>$curr_time</rim:Value>
                     </rim:ValueList>
                 </rim:Slot>
                 <rim:Slot name="languageCode">
                     <rim:ValueList>
                         <rim:Value>$language</rim:Value>
                     </rim:ValueList>
                 </rim:Slot>
                 <rim:Slot name="serviceStartTime">
                     <rim:ValueList>
                         <rim:Value>$svcstart</rim:Value>
                     </rim:ValueList>
                 </rim:Slot>
                 <rim:Slot name="serviceStopTime">
                     <rim:ValueList>
                         <rim:Value>$svcstop</rim:Value>
                     </rim:ValueList>
                 </rim:Slot>
                 <rim:Slot name="sourcePatientId">
                     <rim:ValueList>
                         <rim:Value>$source_patid</rim:Value>
                     </rim:ValueList>
                 </rim:Slot>
                 <rim:Slot name="sourcePatientInfo">
                     <rim:ValueList>
                         <rim:Value>PID-3|$source_patid</rim:Value>
                         <rim:Value>PID-5|$patinfo->{'lname'}^$patinfo->{'fname'}^^^</rim:Value>
                         <rim:Value>PID-7|$patinfo->{'dob'}</rim:Value>
                         <rim:Value>PID-8|$patinfo->{'gender'}</rim:Value>
                         <rim:Value>PID-11|$addrinfo->{'addr1'}^^$addrinfo->{'city'}^$addrinfo->{'state'}^$addrinfo->{'zip'}^</rim:Value>
                     </rim:ValueList>
                 </rim:Slot>
                 <rim:Classification
                      classificationScheme="${\AUTHOR}"
                      classifiedObject="$document_id" nodeRepresentation=""
                      objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:Classification"
                      id="author01">
                      <rim:Slot name="authorPerson">
                                <rim:ValueList>
                                    <rim:Value>$authorperson</rim:Value>
                                </rim:ValueList>
                      </rim:Slot>
                      <rim:Slot name="authorInstitution">
                          <rim:ValueList>
                              <rim:Value>$authorhosp</rim:Value>
                          </rim:ValueList>
                      </rim:Slot>
                 </rim:Classification>
EOH

	## Build all classification schemes dynamically here.  All entries
	## are defined in the Update.xml configuration
	##
	my $ctr = 0;
	for my $entry ( keys %{$nodereps} ) {
		next unless $entry =~ /^urn/i;
		my $id = 'id_'.$ctr;
		my $classobjid = ( $nodereps->{$entry}->{'idtype'} eq 'docid' ? $document_id : $submissionset01_id );
		if ( exists $nodereps->{$entry}->{'section'} && $nodereps->{$entry}->{'section'} =~ /extrinsic/i ) {
			$ctr++;
			$meta_body .=<<"			EOH";
                        <rim:Classification
                              classificationScheme="$entry"
                              classifiedObject="$classobjid" nodeRepresentation="$nodereps->{$entry}->{'noderepcode'}"
                              objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:Classification"
                              id="$id">
                              <rim:Slot name="codingScheme">
                                <rim:ValueList>
                                    <rim:Value>$nodereps->{$entry}->{'codingscheme'}->{'val'}</rim:Value>
                                </rim:ValueList>
                              </rim:Slot>
                              <rim:Name>
                                <rim:LocalizedString value="$nodereps->{$entry}->{'display'}->{'val'}"/>
                              </rim:Name>
                        </rim:Classification>
			EOH
		}
	}

		## extra unique id's needed
		## 
		my ($id1, $id2, $id3) = ('id_'.$ctr++, 'id_'.$ctr++, 'id_'.$ctr++);
	$meta_body .= <<"	EOH";
              <rim:ExternalIdentifier
                            identificationScheme="${\PATIENTID}"
                            value='$source_patid'
                            objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:ExternalIdentifier"
                            id="$id1" registryObject="$document_id">
                            <rim:Name>
                                <rim:LocalizedString value="XDSDocumentEntry.patientId"/>
                            </rim:Name>
              </rim:ExternalIdentifier>
              <rim:ExternalIdentifier
                            identificationScheme="${\UNIQUEID}"
                            value="$uniqueid_value1"
                            objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:ExternalIdentifier"
                            id="$id2" registryObject="$document_id">
                            <rim:Name>
                                <rim:LocalizedString value="XDSDocumentEntry.uniqueId"/>
                            </rim:Name>
           </rim:ExternalIdentifier>
          </rim:ExtrinsicObject>
         <rim:RegistryPackage id="$submissionset01_id"
             objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:RegistryPackage">
                        <rim:Slot name="submissionTime">
                            <rim:ValueList>
                                <rim:Value>$curr_time</rim:Value>
                            </rim:ValueList>
                        </rim:Slot>
                        <rim:Classification
                            classificationScheme="${\SUBSETAUTHOR}"
                            classifiedObject="$submissionset01_id" nodeRepresentation=""
                            objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:Classification"
                            id="$id3">
                            <rim:Slot name="authorPerson">
                                <rim:ValueList>
                                    <rim:Value>$authorperson</rim:Value>
                                </rim:ValueList>
                            </rim:Slot>
                            <rim:Slot name="authorInstitution">
                                <rim:ValueList>
                                    <rim:Value>$authorhosp</rim:Value>
                                </rim:ValueList>
                            </rim:Slot>
                        </rim:Classification>
	EOH

	## Build all classification schemes dynamically here for registry entries.  All entries
	## are defined in the Update.xml configuration
	##
	for my $entry (keys %{$nodereps}) {
		next unless $entry =~ /^urn/i;
		my $id = 'id_'.$ctr;
		my $classobjid = ( $nodereps->{$entry}->{'idtype'} eq 'docid' ? $document_id : $submissionset01_id );
		if ( exists $nodereps->{$entry}->{'section'} && $nodereps->{$entry}->{'section'} =~ /registry/i ) {
			$ctr++;
			$meta_body .= <<"			EOH";
                        <rim:Classification
                            classificationScheme="$entry"
                            classifiedObject="$classobjid"
                            nodeRepresentation="$nodereps->{$entry}->{'noderepcode'}"
                            objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:Classification"
                            id="$id">
                            <rim:Slot name="codingScheme">
                                <rim:ValueList>
                                    <rim:Value>$nodereps->{$entry}->{'codingscheme'}->{'val'}</rim:Value>
                                </rim:ValueList>
                            </rim:Slot>
                            <rim:Name>
                                <rim:LocalizedString value="$nodereps->{$entry}->{'display'}->{'val'}"/>
                            </rim:Name>
                        </rim:Classification>
			EOH
		}
	}

		## extra unique id's needed
		## 
		($id1, $id2, $id3) = ('id_'.$ctr++, 'id_'.$ctr++, 'id_'.$ctr++);
		my $doc_cid = '1.urn:uuid:'.$self->_set_uuid();

	$meta_body .= <<"	EOH";
                                <rim:ExternalIdentifier
                                    identificationScheme="${\SUBSETUNIQUEID}"
                                    value="$uniqueid_value2"
                                    objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:ExternalIdentifier"
                                    id="$id1" registryObject="$submissionset01_id">
                                    <rim:Name>
                                        <rim:LocalizedString value="XDSSubmissionSet.uniqueId"/>
                                    </rim:Name>
                                </rim:ExternalIdentifier>
                                <rim:ExternalIdentifier
                                    identificationScheme="${\SUBSETSOURCEID}"
                                    value="$sourceid"
                                    objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:ExternalIdentifier"
                                    id="$id2" registryObject="$submissionset01_id">
                                    <rim:Name>
                                        <rim:LocalizedString value="XDSSubmissionSet.sourceId"/>
                                    </rim:Name>
                                </rim:ExternalIdentifier>
                                <rim:ExternalIdentifier
                                    identificationScheme="${\SUBSETPATIENTID}"
                                    value='$source_patid'
                                    objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:ExternalIdentifier"
                                    id="$id3" registryObject="$submissionset01_id">
                                    <rim:Name>
                                        <rim:LocalizedString value="XDSSubmissionSet.patientId"/>
                                    </rim:Name>
                                </rim:ExternalIdentifier>
                            </rim:RegistryPackage>
                            <rim:Classification classifiedObject="$submissionset01_id"
                                classificationNode="${\HASMEMBER}"
                                id="$subsetid_value"
                                objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:Classification"/>
                            <rim:Association
                                associationType="urn:oasis:names:tc:ebxml-regrep:AssociationType:HasMember"
                                sourceObject="$submissionset01_id" targetObject="$document_id" id="$association_id_value"
                                objectType="urn:oasis:names:tc:ebxml-regrep:ObjectType:RegistryObject:Association">
                                <rim:Slot name="SubmissionSetStatus">
                                    <rim:ValueList>
                                        <rim:Value>Original</rim:Value>
                                    </rim:ValueList>
                                </rim:Slot>
                            </rim:Association>
                       </rim:RegistryObjectList>
                     </lcm:SubmitObjectsRequest>
                   <xdsb:Document id="$document_id">
			<xop:Include href="cid:$doc_cid" xmlns:xop="http://www.w3.org/2004/08/xop/include" />
		   </xdsb:Document>
                </xdsb:ProvideAndRegisterDocumentSetRequest>
            </$soapenv:Body>
        </$soapenv:Envelope>
	EOH

	my $attachment_content_header = "\r\n\r\n--MIMEBoundaryurn_uuid_$mimeuuid\r\nContent-Type: text/xml\r\nContent-Transfer-Encoding: binary\r\nContent-ID: <$doc_cid>\r\n\r\n##DOCUMENT_CONTENT##\r\n\r\n--MIMEBoundaryurn_uuid_$mimeuuid--\r\n";

	$self->_reset_config();

	return $pnr_content_header.$self->_strip_xml_chars($meta_body).$attachment_content_header;
}

## _reset_config()
##	- this will delete all keys from current $args hash.
##	  The calling process will have to execute the init() function
##	  prior to the next call to get_meta()
## parameters - 0 
## 
## no return
##
sub _reset_config {
	map{delete $args->{$_};} keys %{$args};
}

## _check_config() - checks to see if $args has been set
##
## parameters - 0
##
## returns
##	1 "SUCCESS" - success
##	0 "FAIL"    - failed
##
sub _check_config {
	return ( scalar( keys %{$args} ) ? SUCCESS : FAIL );
}

## This is used for making the content-header request to the
## endpoint web service.  There is a public mehtod
## to retrieve this content header.  This is like this
## because the router_core.pm module makes the request
## not the HIE.pm
##
sub _set_provider_content_type {
	my ($self, $mimeuuid, $contuuid) = @_;

	my $content_header = "multipart/related; boundary=MIMEBoundaryurn_uuid_$mimeuuid; ";
	$content_header   .= "type=\"application/xop+xml\"; start=\"<0.urn:uuid:$contuuid>\"; ";
	$content_header   .= "start-info=\"application/soap+xml\"; action=\"${\SOAP_ACTION}\"";

	return $content_header;
}

## Parameter
## $AUTOLOAD - global
##
## all $args keys are in called subroutine name
## key is split off and then passed to _get_value() method
##
sub AUTOLOAD {
	my ( $self, $xml ) = @_;

	if ( $AUTOLOAD =~ /HIE\:+ProvideAndRegister\:+_get_(.*)/i ) {
		## reset results hash and status hash 
		##
		return $singleton->_get_value($1);
	} elsif ( $AUTOLOAD =~ /HIE\:+ProvideAndRegister\:+_strip_xml_chars/i ) {
		## removes all carriage return x0D, line feed x0A and multiple spaces from xml content
		##
		$xml =~ s/\x0D|\x0A/ /g;
		$xml =~ s/>\s+</></g;
		$xml =~ s/\s+/ /g;
		return $xml;
	} elsif ( $AUTOLOAD =~ /HIE\:+ProvideAndRegister\:+_set_uuid/ ) {
		## Generate UUID for message
		## returns 36 alpha numeric character string
		##
		my $ug = Data::UUID->new();
		my $string36byte = $ug->create_str();
		$string36byte =~ tr/\-//d;
		return uc($string36byte);
	} else {
		die "\$AUTOLOAD undefined";
	  }
}

## Destroys SINGLETON "object" and resets $args
##
sub DESTROY {
	my $self   = shift;
	$self      = undef;
	$singleton = undef;
};

1;
