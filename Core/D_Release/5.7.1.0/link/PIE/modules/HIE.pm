package HIE;

use strict;
use File::Path;
use XML::XPath;
use XML::Simple;
use HIE::Parser;
use MIME::Base64;
use Data::Dumper;
use ATNA::Channel;
use HTTP::Request;
use HIE::WebService;
use HIE::FindDocuments;
use HIE::SubmissionSets;
use HIE::RetrieveDocument;
use HIE::ProvideAndRegister;
use XML::XPath::XMLParser;
use HIE::SubmissionSetAndContents;

use constant {
	'FAIL'          	=> 0,
	'SUCCESS'       	=> 1,
	'CRITICAL'       	=> 1,
	'HTTP_OK'       	=> 200,
	'FD_UUID'               => 'urn:uuid:14d4debf-8f97-4251-9a74-a90016b0af0d',
	'ADHOC_UUID'            => 'urn:uuid:14d4debf-8f97-4251-9a74-a90016b0af0d', 
	'SUBSETCONT_UUID'       => 'urn:uuid:e8e3cb2c-e39c-46b9-99e4-c12f57260b83', 
	'EXTERNALID_SOURCEID'   => 'urn:uuid:554ac39e-e3fe-47fe-b233-965d2a147832',
	'EXTERNALID_DOCUMENTID' => 'urn:uuid:2e82c1f6-a085-4c72-9da3-8640a32e42ab'
};

## Supported Query Types
##
my $supported_query_types = {
	'FD'   => 'FindDocuments',
	'PnRB' => 'ProvideAndRegisterDocumentSet-b',
	'SSAC' => 'SubmissionSets',
	'RDS'  => 'RetrieveDocumentSet',
	'XCA'  => 'CrossGateway'
};

## Supported Soap Action Types
##
my $soap_action_types = {
	'FD'   => 'urn:ihe:iti:2007:RegistryStoredQuery',
	'SS'   => 'urn:ihe:iti:2007:RegistryStoredQuery',
	'PnRB' => 'urn:ihe:iti:2007:ProvideAndRegisterDocumentSet-b',
	'RDS'  => 'urn:ihe:iti:2007:RetrieveDocumentSet',
	'SSAC' => 'urn:ihe:iti:2007:RegistryStoredQuery',
	'XCA_Query'    => 'urn:ihe:iti:2007:RegistryStoredQuery',
	'XCA_Retrieve' => 'urn:ihe:iti:2007:RetrieveDocumentSet'
};

our $AUTOLOAD;

my $error;
my $status = {};

sub new {
	my $class = shift;
	my $args  = shift;

	my $self  = {};
	bless( $self, $class );

	ref $self ? $self->_init($args) : undef;
}

sub _init {
	my ($self, $args) = @_;

	## Interface Options
	##
	my $options = $args->{'options'}; 

	## Is ATNA Enabled if so check here for connection status
	##
	if ( exists $options->{'atnaenabled'} && $options->{'atnaenabled'}->{'val'} =~ /^y/i ) {
		unless ( defined $self->_init_atna($args->{'atna_config'}) ) {
			HIE::_set_error("_init() ATNA Channel object failed");
		}
	}

	$self->{'xmlparser'} = $self->_set_xml_parser();

	unless(defined $self->{'xmlparser'}) {
		return undef;
	}

	## Global HIE::Parser object
	##
	$self->{'hie_parser'} = HIE::Parser->new();

	unless(defined $self->{'hie_parser'}) {
		return undef;
	}

	## Create WebService Object
	##
	$self->{'webservice_object'} = HIE::WebService->new($args);

	unless(defined $self->{'webservice_object'}) {
		return undef;
	}

	## Initialize key/values
	##
	$self->{'request_errors'}        = [];
	$self->{'unique_doc_ids'}        = [];
	$self->{'adhoc_query_errors'}    = [];
	$self->{'atna_retrieve_entries'} = [];

	return $self;
}

## This module is designed to build queries for the registry and repository
## patid    - the patient identifier
## options  - options values used can be found in n.xml
##
##	async          - unique id for bi-directional or duplex response
##	idtype         - patient person id global identifier
##	urnuuid        - identifes type of adhoc query
## 	protocol       - (TLS or NON so http or https)
##	usexdsuri      - used as failsafe to query document from xds.a
##	regendpoint    - registry endpoint service
##	rependpoint    - repository endpoint service
##	repuniqueid    - identifies repository being queried
## 	interfacetype  - (t|r|u - triage, refresh and update)
##	requesttimeout - time for request to timeout
##	httpreattempts - amount of request attempts to retrieve documents
##
## maprules - mapping rules for information
##	- xpath rules 
##	- schema rules 
##
##	Example:
##	$hieobj->request({
##			patid    => $value,
##			options  => Hash Ref,
##			heap     => Hash Ref,
##			lastreqtime => last request time for patient
##		        });
##
##	Returns ARRAY list of hash refs:
##		Example success:
##		        [0..n]->$HASHREF->{documentTime}->{documentID} = ref to xml results
##
##		Example no documents:
##			undef
##
##
sub request {
	my $self = shift;
	my $args = shift;

	$self->_reset_status();
	$self->_reset_error();

	$self->{'args'}           = $args;
	$self->{'unique_doc_ids'} = [];
	
	my $return_array = [];

	## Check Argument hash
	##
	unless(ref $args eq 'HASH') {
		HIE::_set_error("request() Argument is not a hash ref");
		return undef;
	}

	## Check required field patid
	##
	unless (exists $args->{'patid'} && $args->{'patid'} =~ /\S/) {
		HIE::_set_error("request() patid hash key value setting is incorrect from argument");
		return undef;
	}

	## Check required fields options and maprules
	##
	for my $key (qw(options heap)) {
		unless (exists $args->{$key} && ref $args->{$key} eq 'HASH') {
			HIE::_set_error("request() argument $key setting is incorrect");
			return undef;
		}
	}

	my $heap          = $args->{'heap'};
	my $options       = $args->{'options'};
	my $xcaquery      = ( exists $args->{'xca'} && $args->{'xca'} =~ /\S/ ? '1' : 0 );
	my $lastreqtime   = ( exists $args->{'lastreqtime'} && length($args->{'lastreqtime'}) == 14 ? $args->{'lastreqtime'} : 0 ); 
	my $querytype     = $options->{'xdsquerytype'}->{'val'};
	my $queryname     = $supported_query_types->{$querytype};
	my $soapaction    = $soap_action_types->{$querytype};
	my $soapquerytype = 'RegistryStoredQuery';
	my $atna_config   = $args->{'atna_config'};

	## Get Interface Type
	## hietype  - (t|r|u - triage, refresh and update) - option
	##
	my $type = $options->{'interfacetype'}->{'val'};

	## Override Mode enabled ?
	##
	if ($options->{'usexdsuri'}->{'val'} =~ /^y/i ) {
		$self->{'override'}         = 1;
		$self->{'override_results'} = [];
	}

	## Initialize Tracing
	##
	if (exists $args->{'heap'}->{'msgtrace'}->{'trace_on'} && $args->{'heap'}->{'msgtrace'}->{'trace_on'}) {
		$self->{'trace'}->{'trace_on'} = 1; 
		$self->{'trace'} = $args->{'heap'}->{'msgtrace'};
		$ATNA::Channel::TRACE = 1;
	} else {
		$self->{'trace'}->{'trace_on'} = 0;
		$ATNA::Channel::TRACE = 0;
	}

	## Build Schema NameSpace HASH
	##
	$self->_set_namespace_hash($args->{'heap'});

	## Update Builds MetaData 
	##
	if ($type =~ /^u/i) {
		 return $self->_build_pnr_meta($args);
	} elsif ($type =~ /^(t|r)/i) {
		@{$self->{'unique_doc_ids'}} = ();

		if ($xcaquery) {
			if ( $querytype =~ /^FD|SSAC/i ) {
				$soapaction  = $soap_action_types->{'XCA_Query'};
			}
			$self->{'xca_errors'} = [];
		}

		my $query_object;
		my $person_id    = $self->_set_person_id($args->{'patid'},$options);
		my $reg_endpoint = $self->_set_reg_endpoint($options,$xcaquery);
		my $rep_endpoint = $self->_set_rep_endpoint($options,$xcaquery);
		my $UUID = ( $querytype =~ /^FD/i ? FD_UUID : ADHOC_UUID );

		my $queryclass = 'HIE::'.$queryname;

		eval {
			$query_object = $queryclass->new( {
					'xca'         => $xcaquery,
					'async'       => (exists $args->{'async'} ? $args->{'async'} : 0), 
					'replyTo'     => (exists $args->{'asyncreplyto'} ? $args->{'asyncreplyto'} : 0), 
					'person'      => $person_id, 
					'endpoint'    => $reg_endpoint,
					'soapelens'   => $self->_get_ns('element',$args->{'heap'}), 
					'soapenvns'   => $self->_get_ns('envelope',$args->{'heap'}), 
					'soapaction'  => $soapaction, 
					'lastreqtime' => $lastreqtime
			} );
		};

		if ($@) {
			HIE::_set_error("HIE::$querytype::new() failed -- $@");
			return undef;
		}

		eval {
			$self->_set_query( $query_object->get_meta() );
		};

		if ($@) {
			HIE::_set_error("HIE::$queryname::get_meta() failed -- $@");
			return undef;
		}

		unless($self->_check_xml()) {
			HIE::_set_error("request() XDS registry adhoc xml not formatted correctly $self->{'query'}");
			return undef;
		}

		if ($self->{'trace'}->{'trace_on'}) {
			$self->{'trace'}->{'add'}->("## ADHOC QUERY $queryname ## \n");
			$self->{'trace'}->{'add'}->("$self->{'query'}\n");
			$self->{'trace'}->{'write'}->((caller(0))[1..3]);
		}

		## SubmissionSet Query verified send it
		## This will return the objectrefs for next query getsubmitsetscontent
		##
		my $results = $self->send_request($args->{'patid'},$options,$xcaquery,$soapaction,$UUID);

		if ($self->{'trace'}->{'trace_on'}) {
			$self->{'trace'}->{'add'}->("## ADHOC QUERY RESULTS## \n");
			$self->{'trace'}->{'add'}->("$results\n");
			$self->{'trace'}->{'write'}->((caller(0))[1..3]);
		}

		unless(defined $results) {
			if ($self->{'trace'}->{'trace_on'}) {
				push(@{$self->{'request_errors'}},{'0' => {'doctype' => '','error' => $queryname.' - No Results Returned', 'msgtype' => 'PM_60'}});
			}
			HIE::_set_error("HIE::request() registry RegistryStoredQuery $queryname failed\n\n$self->{'query'}");
			return undef;
		}
		
		if (! $xcaquery) {
			if ( $querytype =~ /^SSAC/i ) {
				## Parse subset results and get object references
				##
				my $objectrefs = $self->_get_objectrefs($results,$args->{'heap'});

				## Add error for no object refs
				##			
				unless(scalar(@{$objectrefs})) {
					if ($self->{'trace'}->{'trace_on'}) {
						push(@{$self->{'request_errors'}},{'0' => {'doctype' => '','error' => 'FindSubmissionSets() No Object References Returned', 'msgtype' => 'PM_60'}});
					}
				}

				my $ssac_object = HIE::SubmissionSetAndContents->new( {
						'async'       => (exists $args->{'async'} ? $args->{'async'} : 0), 
						'replyTo'     => (exists $args->{'asyncreplyto'} ? $args->{'asyncreplyto'} : 0), 
						'endpoint'    => $reg_endpoint,
						'soapelens'   => $self->_get_ns('element',$args->{'heap'}), 
						'soapenvns'   => $self->_get_ns('envelope',$args->{'heap'}), 
						'soapaction'  => $soapaction 
				} );

				## Loop through all object refs and get all docids
				##
				for my $objrefuuid ( @{$objectrefs} ) {
					eval {
						## Set query for submitsetsgetcontent
						##		
						$self->_set_query( $ssac_object->get_meta($objrefuuid) );
					};

					if ($@) {
						HIE::_set_error("HIE::$queryname::get_meta() Object Reference ID failed -- $@");
						next;
					}

					my $results = $self->send_request($args->{'patid'},$options,$xcaquery,$soapaction,SUBSETCONT_UUID);

					if ($self->{'trace'}->{'trace_on'}) {
						$self->{'trace'}->{'add'}->("## ADHOC QUERY ## \n");
						$self->{'trace'}->{'add'}->("$self->{'query'}\n");
						$self->{'trace'}->{'add'}->("## ADHOC QUERY RESULTS## \n");
						$self->{'trace'}->{'add'}->("$results\n");
						$self->{'trace'}->{'write'}->((caller(0))[1..3]);
					}

					## AdHoc Query errors reported from registry
					##
					if ( scalar(@{$self->{'adhoc_query_errors'}}) ) {
						my $error = "ErrorCode: $self->{'adhoc_query_errors'}->[0]->{'errorcode'} - CodeContext: $self->{'adhoc_query_errors'}->[0]->{'codeContext'}";
						if ($self->{'trace'}->{'trace_on'}) {
							push(@{$self->{'request_errors'}},{"$objrefuuid" => {'doctype' => 'ObjectRef','error' => "FindSubmissionSetsAndContent retrieve - $error"}});
						}
						HIE::_set_error("request() registry FindDocumentSetsAndContent failed: $error");
						@{$self->{'adhoc_query_errors'}} = ();
						next;
					}

					unless(defined $results) {
						if ($self->{'trace'}->{'trace_on'}) {
							push(@{$self->{'request_errors'}},{"$objrefuuid" => {'doctype' => 'ObjectRef','error' => 'FindSubmissionSetsAndContents() No Results Returned', 'msgtype' => 'PM_60'}});
						}
						HIE::_set_error("request() registry RegistryStoredQuery failed\n\n$self->{'query'}");
						next;
					}

					## Successful result return now parse it
					## Find all unique ids for repository query
					##
					$self->_parse_unique_doc_ids($results,$options,$args->{'heap'});

					if ($self->{'trace'}->{'trace_on'}) {
						$self->{'trace'}->{'add'}->("$results\n");
						$self->{'trace'}->{'write'}->((caller(0))[1..3]);
					}
				}
			} else {
				$self->_parse_unique_doc_ids($results,$options,$args->{'heap'});
			  }
		} else {
			## XCA Gateway Query
			## need to get docid, homeid and repository id
			##
			$self->_parse_xca_unique_doc_ids($results,$options,$args->{'heap'});
		  }

		## Override Mode enabled use xds.a registry retrieval for documents
		##
		if ($options->{'usexdsuri'}->{'val'} =~ /^y/i && ! $xcaquery) {
			return $self->_query_xdsa($args->{'heap'},$options,$results,$lastreqtime);
		}

		## If there are no DocId's return undef 
		##
		unless(@{$self->{'unique_doc_ids'}} && scalar(@{$self->{'unique_doc_ids'}})) {
			if ($self->{'trace'}->{'trace_on'}) {
				HIE::_set_error("request() Patient ID: $args->{'patid'} RetrieveDocumentSet QUERY - NO DOCUMENTS RETURNED -\n\n");
			}

			return undef;
		}

		my $soapaction  = ( $xcaquery ? $soap_action_types->{'XCA_Retrieve'} : $soap_action_types->{'RDS'} );
 
		my $doc_object = HIE::RetrieveDocument->new( {
				'xca'         => $xcaquery, 
				'async'       => (exists $args->{'async'} ? $args->{'async'} : 0), 
				'replyTo'     => (exists $args->{'asyncreplyto'} ? $args->{'asyncreplyto'} : 0), 
				'endpoint'    => $rep_endpoint,
				'soapelens'   => $self->_get_ns('element',$args->{'heap'}), 
				'soapenvns'   => $self->_get_ns('envelope',$args->{'heap'}),
				'soapaction'  => $soapaction
		} );

		## Doc ID's found get the content
		##
		for my $docid (@{$self->{'unique_doc_ids'}}) {
			my $homeid;
			my $repuuid;

			if ($xcaquery) {
				$homeid  = $self->{'xcavalues'}->{$docid}->{'homeid'};
				$repuuid = $self->{'xcavalues'}->{$docid}->{'xcarepositoryids'};
			} else {
				$repuuid = $options->{'repuniqueid'}->{'val'};
			  }

			eval {
				$self->_set_query( $doc_object->get_meta( {'homeid'=>$homeid, 'docid'=>$docid, 'repuuid'=> $repuuid} ) );
			};

			if ($@) {
				HIE::_set_error("HIE::::get_meta() $queryname Document ID query failed -- $@");
				next;
			}

			$self->_set_retrieve_doc_header($doc_object->get_mime_uuid(),$doc_object->get_content_uuid(),);

			## Needed for ATNA Logging of Retrieve Documents
			##
			$self->{'atna_retrieve_entries'}->[0] = {
							'UniqueID'        => $docid,
							'RepositoryID'    => $repuuid,
							'HomeCommunityID' => $homeid
			};

			my $return = $self->send_request($args->{'patid'},$options,$xcaquery,$soapaction);

			if ($self->{'trace'}->{'trace_on'}) {
				$self->{'trace'}->{'add'}->("DOCUMENT ID: $docid\n");
				$self->{'trace'}->{'add'}->("## DOCUMENT QUERY ##\n");
				$self->{'trace'}->{'add'}->("$self->{'query'}\n");
				$self->{'trace'}->{'add'}->("## DOCUMENT QUERY RESULTS ##\n");
				$self->{'trace'}->{'add'}->(Dumper($return)."\n");
				$self->{'trace'}->{'write'}->((caller(0))[1..3]);
			}

			## Check to see if document has value
			##
			unless(defined $return) {
				if ($self->{'trace'}->{'trace_on'}) {
					push(@{$self->{'request_errors'}},{$docid => {'doctype' => $self->{'hie_parser'}->get_doc_mimetype(),'error' => 'No document contents found', 'msgtype' => 'PM_60'}});
				}
				HIE::_set_error("request() repository RetrieveDocumentSet query failed\n\n$self->{'query'}");
				next;
			}

			## hash for each document retrieved
			##
			## key/values
			##	doctime    - xml document time (XML docs only)
			##	content    - repository filename value
			##	mimetype   - mimeType value 
			##	documentid - repository filename value
			my $tmp = {
				'content'    => $return->{'document'},
				'mimetype'   => $return->{'mimetype'},
				'documentid' => $docid,
				'docstatus'  => SUCCESS
			};

			## Alternate file other than XML type
			##
			unless ( $return->{'mimetype'} =~ /xml/i ) {
				$tmp->{'doctime'} = '';
				push ( @{$return_array},$tmp );
				push(@{$self->{'request_errors'}},{$docid => {'doctype' => $return->{'mimetype'},'error' => 'Alternate document file type', 'msgtype' => 'PM_60'}});
				next;
			}

			## Check XML content make sure it is parsable
			##
			unless ( $self->_check_xml($return->{'document'}) ) {
				$tmp->{'docstatus'} = FAIL;
				push ( @{$return_array},$tmp );
				push(@{$self->{'request_errors'}},{$docid => {'doctype' => $return->{'mimetype'},'error' => 'Failed XML parsing'}});
				HIE::_set_error("request() Document Id: $docid mimeType: $return->{'mimetype'} failed XML parsing\r\n$return->{'document'}");
				next;
			}

			## document creation time
			##
			my $doctime;

			if (! $xcaquery) {
				$doctime = $self->_get_doc_time($args->{'heap'},$return->{'document'});
			} else {	
				$doctime = $self->{'xcavalues'}->{$docid}->{'createtime'};
			  }

			if ($self->{'trace'}->{'trace_on'}) {
				$self->{'trace'}->{'add'}->("DOCUMENT TIME: $doctime\n");
				$self->{'trace'}->{'write'}->((caller(0))[1..3]);
			}

			## Doctime is used in saving the xml contents
			## to a file with doctime as part of the file name
			## if there is no doctime file cannot be saved
			##
			if ( defined $doctime ) {
				$tmp->{'doctime'} = $doctime;
				push(@{$return_array},$tmp);
			} else {
				push(@{$self->{'request_errors'}},{$docid => {'doctype' => $return->{'mimetype'},'error' => 'No document creation time entry found'}});
				HIE::_set_error("request() Could not parse document time from document: $docid\n## DOCUMENT CONTENTS START ##\n$return->{'document'}\n## DOCUMENT CONTENTS END ##\n\n");
			  }
		}

		return (scalar(@{$return_array}) ? $return_array : undef);

	} ## end triage and refresh type
}

## Args 2
## heap
## xmlfile - reference to xmlfile content
##
## returns effectiveTime value from header of CCD doc
## used as primary key in return hash to caller
## example: hash->[0]->{doctime} = xmlfilecontents
##
sub _get_doc_time {
	my $self      = shift;
	my $heap      = shift;
	my $results   = shift;

	my $parse_obj = $self->_get_xpath_parser($results);

	unless(defined $parse_obj) {
		HIE::_set_error("_get_doc_time() parser object request failed");
		return undef;
	}

	my $doc_xpath = 'ClinicalDocument/effectiveTime/@value';
	my $doctime   = substr( $parse_obj->find($doc_xpath)->string_value,0,14 );

	return ( $doctime =~ /\d{1,14}/ ? $doctime : undef );
}

## Returns a list of object references for
## getsubmitsetsandcontent query
##
sub _get_objectrefs {
	my $self = shift;
	my $xml  = shift;
	my $heap = shift;
	my $parse_obj = $self->_get_xpath_parser($xml);

	unless(defined $parse_obj) {
		HIE::_set_error("_get_objectrefs() xpath object request failed");
		return undef;
	}

	my $objrefpath = $self->_get_xpath_value($heap,'objectrefs');

	unless(defined $objrefpath) {
		HIE::_set_error("_get_objectrefs() failed to get xpath value for objectRefs from xpath rules for $heap->{'path'}");
		return undef;
	}

	## Find the external identifiers but filter out the patid
	## we are after unique ids that identify documents
	##
	my $tmp = [];

	for my $node ($parse_obj->find($objrefpath)->get_nodelist) {
		my $objrefval = $node->string_value;
		push(@{$tmp},$objrefval) if ($objrefval =~ /urn\:uuid/i);
	}

	return $tmp;
}

## This will find the unique ids in the entrinsic object
## sections each section represents a document
##
sub _parse_unique_doc_ids {
	my $self      = shift;
	my $xml       = shift;
	my $options   = shift;
	my $heap      = shift;

	my $parse_obj = $self->_get_xpath_parser($xml);

	unless(defined $parse_obj) {
		HIE::_set_error("_parse_unique_doc_ids() xpath object request failed");
		return undef;
	}

	my ($sourceidpath,$rootnode,$docidpath,$providerid);

	if ( $options->{'xdsquerytype'}->{'val'} =~ /SSAC/i ) {
		$providerid   = $options->{'providerid'}->{'val'};
		$rootnode     = $self->_get_xpath_value($heap,'rootnodeSSAC');
		$docidpath    = $self->_get_xpath_value($heap,'extrinsicobjectSSAC');
		$sourceidpath = $self->_get_xpath_value($heap,'registrypackageSSAC');
		$sourceidpath =~ s/#REGISTRYPACKAGE#/${\EXTERNALID_SOURCEID}/;
	} elsif ( $options->{'xdsquerytype'}->{'val'} =~ /FD/i ) {
		$rootnode  = $self->_get_xpath_value($heap,'rootnodeFD');
		$docidpath = $self->_get_xpath_value($heap,'extrinsicobjectFD');
	} 

	unless( defined $rootnode && defined $docidpath ) {
		HIE::_set_error("HIE::_parse_unique_doc_ids() failed to get 1 or more xpath values check xpath map rules for $heap->{'path'}");
		return undef;
	}

	$docidpath =~ s/#EXTRINSICOBJECT#/${\EXTERNALID_DOCUMENTID}/;

	if ($self->{'trace'}->{'trace_on'}) {
		$self->{'trace'}->{'add'}->("Dcoument ID XPATH: $docidpath\n");
		$self->{'trace'}->{'add'}->("Source ID XPATH: $sourceidpath\n");
		$self->{'trace'}->{'write'}->((caller(0))[1..3]);
	}

	## Find the external identifiers but filter out the patid
	## we are after unique ids that identify documents
	##
	for my $node ( $parse_obj->find($rootnode)->get_nodelist ) {
		## If providerid is defined filter on it otherwise
		## return all docids from query
		##
		if ( $options->{'xdsquerytype'}->{'val'} =~ /SSAC/i && $providerid =~ /\S/) {
			my $sourceid = $node->find($sourceidpath)->string_value;
			next if ($sourceid eq $providerid);
		}

		my $docid = $node->find($docidpath)->string_value;
		push(@{$self->{'unique_doc_ids'}},$docid);
	}

	return;	
}

## This will find the unique ids in the entrinsic object
## sections each section represents a document
##
sub _parse_xca_unique_doc_ids {
	my $self      = shift;
	my $xml       = shift;
	my $options   = shift;
	my $heap      = shift;

	my $parse_obj = $self->_get_xpath_parser($xml);

	unless(defined $parse_obj) {
		HIE::_set_error("_parse_xca_unique_doc_ids() xpath object request failed");
		return undef;
	}

	my $homeid       = $self->_get_xpath_value($heap,'xcahomeid');
	my $rootnode     = $self->_get_xpath_value($heap,'xcarootnode');
	my $docidpath    = $self->_get_xpath_value($heap,'xcaextrinsicobject');
	my $createtime   = $self->_get_xpath_value($heap,'xcacreationtime');
	my $sourceidpath = $self->_get_xpath_value($heap,'registrypackage');
	my $repositoryid = $self->_get_xpath_value($heap,'xcarepositoryid');

	$docidpath       =~ s/#EXTRINSICOBJECT#/${\EXTERNALID_DOCUMENTID}/;

	unless(defined $rootnode && defined $docidpath) {
		HIE::_set_error("_parse_xca_unique_doc_ids() failed to get 1 or more xpath values check xpath map rules for $heap->{'path'}");
		return undef;
	}

	## Find the external identifiers but filter out the patid
	## we are after unique ids that identify documents
	##
	for my $node ( $parse_obj->find($rootnode)->get_nodelist ) {
		my $docid = $node->find($docidpath)->string_value;
		$self->{'xcavalues'}->{$docid}->{'homeid'}           = $node->find($homeid)->string_value;
		$self->{'xcavalues'}->{$docid}->{'createtime'}       = $node->find($createtime)->string_value;
		$self->{'xcavalues'}->{$docid}->{'xcarepositoryids'} = $node->find($repositoryid)->string_value;
		push(@{$self->{'unique_doc_ids'}},$docid);

	}

	return;	
}

## send_request() - creates parameter arguments and sends XDS request
##
## parameters 8
##	1. object
##	2. patients ID
##	3. xml config options hash ref
##	4. xcaquery  - boolean
##	5. querytype - soap transaction type 
##	6. transaction_uuid - UUID 
##	7. pnr_idtype - PnR affinity domain id
##	8. pnr_uniqueid - PnR submission set unique ID
##
## returns
##	success - xml content or hash ref
##	failure - undef
##
sub send_request {
	my ( $self, $patientid, $options, $xcaquery, $querytype, $transaction_uuid, $pnr_idtype, $pnr_uniqueid ) = @_;

	my $soapaction  = $querytype;
	my $epkey       = ($soapaction =~ /query/i ? 'regendpoint' : 'rependpoint');
	my $endpoint    = ($xcaquery ? $options->{'xca'.$epkey}->{'val'} : $options->{$epkey}->{'val'});
	my $protocol    = $options->{'protocol'}->{'val'};
	my $req_timeout = $options->{'requesttimeout'}->{'val'};

	$endpoint =~ s/^(http.*:\/+)//;

	## Add Hoc queries use the registry for a endpoint
	##
	my $regendpoint = $protocol.'://'.$endpoint;

	## set TLS correct certificate path
	##
	if ($protocol =~ /https/i ) {
		## Use Global Certificate settings or 
		## Individual settings for TLS connections
		##
		my $endpoint = ($options->{'certificateusage'}->{'val'} =~ /g/i ? 'global' : '');

		unless( $endpoint  =~ /global/i) {
			$endpoint  = ($xcaquery ? 'xca' : 'xds');
			$endpoint .= ($epkey =~ /^reg/ ? 'reg' : 'rep');
		}
	}

	## Two different query types used
	##
	my $content_type;

	if ($soapaction =~ /RegistryStoredQuery/i) {
		$content_type = "application/soap+xml; charset=utf-8;";
	} elsif ($soapaction =~ /RetrieveDocumentSet/i) {
		$content_type = $self->{'rds_conttype'};
	} else {
		$content_type = $self->{'pnr_content_type'};
	  }

	my $args = {
		'timeout'          => $req_timeout,
		'protocol'         => $protocol,
		'endpoint'         => $regendpoint,
		'xdsquery'         => $self->_get_query(),
		'xcaquery'         => $xcaquery,
		'soapaction'       => $soapaction,
		'atnaenabled'      => $options->{'atnaenabled'}->{'val'},
		'content_type'     => $content_type,
		'request_attempts' => $options->{'httpreattempts'}->{'val'},
	};

	## All ATNA parameters
	##
	if ($options->{'atnaenabled'}->{'val'} =~ /^y/i ) {
		## ATNA args used by both types of transaction
		##
		$args->{'patid'}     = $patientid;
		$args->{'replyto'}   = $options->{'atnareplyto'}->{'val'};
		$args->{'namespace'} = $options->{'namespace'}->{'val'};

		if ($soapaction =~ /RegistryStoredQuery|RetrieveDocumentSet/i ) {
			## AdHoc Query ATNA - params
			##
			$args->{'idtype'}    = $options->{'idtype'}->{'val'};
			$args->{'queryuuid'} = $transaction_uuid;
			$args->{'documents'} = $self->{'atna_retrieve_entries'};
		} else {
			## PnR ATNA - params
			##
			$args->{'idtype'}   = $pnr_idtype;
			$args->{'uniqueid'} = $pnr_uniqueid;
		}

		$args->{'idtype'} =~ s/&amp;//g;
	}

	my $error_flag = 0;

	eval {
		$self->{'webservice_object'}->request($args);
	};

	## ATNA enabled log entry after every request
	##	
	if ($options->{'atnaenabled'}->{'val'} =~ /^y/i ) {
		$self->_log_atna_entry($args);
	}

	if ( $@ ) {
		HIE::_set_error("::send() Error $@");
		return undef;
	}

	my $results = $self->response_content();

	if ( $self->response_code() == HTTP_OK ) {
		if ($soapaction =~ /RetrieveDocumentSet/i) {
			## Get Document Content
			##
			eval { $results = $self->{'hie_parser'}->parse_document($results); };

			if ( ! defined $results || $@ ) {
				$error_flag = 1;
				$results = $self->{'hie_parser'}->get_metadata();
				if (defined $self->{'hie_parser'}->error() ) {
					push(@{$self->{'request_errors'}},$self->{'hie_parser'}->error());
				}
			}
		} else {
			unless ($self->response_envelope_status()) {
				$error_flag = 1;
			}
		  }
	} else {
		$error_flag = 1;
	  }

	if ($error_flag) {
		if ( $xcaquery ) {
			for my $xca_error ( split/\:\:/,$self->get_xca_errors() ) {
				push(@{$self->{'xca_errors'}},$xca_error);
				if ($self->{'trace'}->{'trace_on'}) {
					$self->{'trace'}->{'add'}->("XCA Error: $xca_error");
				}
			}
		} else {
			for my $query_error ( split/\n/,$self->get_query_errors() ) {
				my ($code, $error) = split/\:\:/,$query_error;
				push(@{$self->{'adhoc_query_errors'}},{'errorcode' => $code, 'codeContext' => $error});
		  	}

			for my $response_error ( split/\n/,$self->response_errors() ) {
				my ($code, $error) = split/\:\:/,$response_error;
				push(@{$self->{'request_errors'}},{'0' => {'doctype' => '','error' => $error }});
			}
		  }

		if ( $self->tls_error ) {
			push(@{$self->{'request_errors'}},{'0' => {'doctype' => '','error' => $self->tls_error }});
		}

		if ($self->{'trace'}->{'trace_on'}) {
			$self->{'trace'}->{'add'}->("TLS Error: ".$self->tls_error() );
		}

		return undef;
	}

	return $results;
}

## No arguments
## creates the code ref for XML::Simple
## along with the forcearray xml tags
## and then assigns it to the constructor
##
sub _set_xml_parser {
	my $self = shift;

	my $parser;

	eval{
		$parser  = new XML::Simple(
			'KeyAttr'	=> '',
			'KeepRoot'      => 1,
			'ForceArray'    => 1,
			'SuppressEmpty' => 1

		) || undef;
	};

	if ($@) {
		HIE::_set_error("_set_xml_parser() failed to set xml parse object $@");
		return undef;
	}

	return $parser;
}

## one argument
##
## xml content from query
##
sub _get_xpath_parser {
	my $self = shift;
	my $xml  = shift;

	my $parser;

	eval{
		$parser = XML::XPath->new(xml => $xml);
	};

	if ($@) {
		HIE::_set_error("_get_xpath_parser() failed to create xpath object $@");
		return undef;	
	}

	return $parser;
}

## This will return the xpath value for a interface
## and action type
##
## Arguments two
## path - interface path i.e. ccd
## action - type of request action i.e. AdHocQuery
## xpath rules - hash ref to all xpath defined rules for that interface
##
## returns xpath value defined in rules
##
sub _get_xpath_value {
	my $self   = shift;
	my $heap   = shift;
	my $xptype = shift;
	my $path   = $heap->{'path'};

	for my $rule (@{$heap->{'xpath rules'}->{$path}->{'xpath'}}) {
		if (lc($rule->{'action'}) eq lc($xptype)) {
			$rule->{'xpath'} =~ s/\w+://g;
			return $rule->{'xpath'};
			last;
		}
	}

	return undef;
}

## This will return the xpath value for a interface
## and action type
##
## Arguments two
## path - interface path i.e. ccd
## action - type of request action i.e. AdHocQuery
## xpath rules - hash ref to all xpath defined rules for that interface
##
## returns xpath value defined in rules
##
sub _get_schema_list {
	my $self     = shift;
	my $action   = shift;

	my $tmp = '';
	for my $ns (keys %{$self->{'schema_namespaces'}->{$action}}) {
		## $ns - soapenv OR wsa
		##
		$tmp .= 'xmlns:'.$ns.'="'.$self->{'schema_namespaces'}->{$action}->{$ns}.'"'."\n";
	}

	chomp($tmp);

	return $tmp;
}

## This will return the xpath tage value schema namespace
##
## Arguments two
## type - envelope tag or nested element
## heap - type of request action i.e. AdHocQuery
##
## returns tag name node value defined in schema rules
##
sub _get_ns {
	my $self = shift;
	my $type = shift;
	my $heap = shift;

	my $val;
	for my $rule (@{$heap->{'schema rules'}->{$heap->{'path'}}->{'schema'}}) {
		if ($rule->{'node'} =~ /$type/) {
			$val = $rule->{'soapheaderns'};
			last;
		}
	}

	return $val;

} 

## Creates HASH of namespace values
##
sub _set_namespace_hash {
	my $self = shift;
	my $heap = shift;
	my $path = $heap->{'path'};

	my $tmp = {};
	for my $rule (@{$heap->{'schema rules'}->{$path}->{'schema'}}) {
		$tmp->{$rule->{'action'}}->{$rule->{'soapheaderns'}} = $rule->{'include'}->{'value'};
	}

	$self->{'schema_namespaces'} = $tmp;
	return;
}

## Validate xml metatdata prior to sending
##
sub _check_xml {
	my $self = shift;
	my $xml  = shift || $self->{'query'};

	eval{
		my $obj = $self->{'xmlparser'}->XMLin($xml);
	};

	if ($@) {
		HIE::_set_error("_check_xml() xml failed check $@");
		return FAIL;	
	}

	return SUCCESS;	
}

## parameters 3
## 	1. object
## 	2. mime uuid
## 	3. content uuid
##
## returns RetrieveDocumentSet content multipart header
##
sub _set_retrieve_doc_header {
	my ( $self, $mimeid, $contid ) = @_;

	$self->{'rds_conttype'}  = "multipart/related; boundary=MIMEBoundaryurn_uuid_$mimeid; type=\"application/xop+xml\"; ";
	$self->{'rds_conttype'} .= "start=\"<0.urn:uuid:$contid>\"; start-info=\"application/soap+xml\"; ";
	$self->{'rds_conttype'} .= "action=\"urn:ihe:iti:2007:RetrieveDocumentSet\"; ";
}

## Used by override function xds.a
## Arguments 1 
## URL
##
## Returns content for success
## Returns undef for failure
##
sub _http_request {
	my $self     = shift;
	my $url      = shift;
	my $options  = shift;

	my $req_timeout = $options->{'request_timeout'}->{'val'};

	my $useragent = LWP::UserAgent->new();
	$useragent->timeout( $req_timeout );

	my $results;
	for ( 0 .. $options->{'httpreattempts'}->{'val'} ) {
		my $response = $useragent->get($url);
		if ( $response->code == HTTP_OK ) {
			$results = $response->content;
			last;
		} else {
			$results = undef;
		  }
	}

	return $results;
}

## Key components for metadata
## Classification id's
## Affinity domain information
##
## The soap request comes from the router_core level
## all that happens here is the building of the metadata
## 
sub _build_pnr_meta {
	my $self = shift;
	my $args = shift;

	my $params = {
		'idtype'     => $args->{'options'}->{'idtype'}->{'val'},
		'author'     => $args->{'heap'}->{'siteconfall'}->{$args->{'heap'}->{'msh_site'}}->{'name'},
		'person'     => $args->{'patinfo'}->{'person'},
		'schema'     => $self->_get_schema_list('ProvideAndRegisterDocumentSet-b'),
		'patinfo'    => $args->{'patinfo'},
		'noderep'    => $args->{'heap'}->{'noderepmap'},
		'endpoint'   => $args->{'options'}->{'protocol'}->{'val'}.'://'.$args->{'options'}->{'rependpoint'}->{'val'},
		'language'   => $args->{'options'}->{'language'}->{'val'},
		'namespace'  => $args->{'options'}->{'namespace'}->{'val'},
		'multi_pix'  => $args->{'multi_pix'},
		'soapelens'  => $self->_get_ns('element',$args->{'heap'}), 
		'soapenvns'  => $self->_get_ns('envelope',$args->{'heap'}), 
		'providerid' => $args->{'options'}->{'providerid'}->{'val'},
		'includetimezone' => $args->{'options'}->{'includetimezone'}->{'val'},
	};

	my $pnr_object;

	eval {
		$pnr_object = HIE::ProvideAndRegister->new($params);
	};

	if ($@) {
		HIE::_set_error("_build_pnr_meta() Failed $@");
		return '';
	}

	my $meta = $pnr_object->get_meta();

	## These 3 values are retrieved for processing at the router core and printformat layer
	##
	$self->{'provider_content_type'} 	      = $pnr_object->get_content_type();
	$args->{'heap'}->{'document_unique_id'}       = $pnr_object->get_docid();
	$args->{'heap'}->{'submission_set_unique_id'} = $pnr_object->get_subsetid();
	
	return $meta;
}

sub _query_xdsa {
	my $self    = shift;
	my $heap    = shift;
	my $options = shift;
	my $results = shift;
	my $lastreqtime  = shift;
	my $return_array = [];

	my $ctr  = 0;
	for my $ref (@{$self->{'override_results'}}) {
		for my $docid (keys %{$ref}) {
			for my $url (keys %{$ref->{$docid}}) {
				my $return = $self->_http_request($url,$options);
				unless(defined $results) {
					HIE::_set_error("_http_request() failed for:$url");
					push(@{$return_array},undef);
					next;
				}
				my $tmp = {};
				my $doctime = $self->_get_doc_time($heap,$return);
				unless($doctime) {
					push(@{$return_array},undef);
					next;
				}
				$tmp->{$doctime}->{$docid} = '';
				if ($lastreqtime) {
					## Check document for time filter
					##
					if ($doctime > $lastreqtime) {
						$tmp->{$doctime}->{$docid} = $return;
						push(@{$return_array},$tmp);
					} else {
						push(@{$return_array},undef);
					  }
				} else {
					## Get all documents
					##
					$tmp->{$doctime}->{$docid} = $return;
					push(@{$return_array},$tmp);
				  }
			}

			return $return_array;
		}
	}
}

## Parameters 1
## 	1. error message
##
## concatenates error message onto global $error package variable
##
##
sub _set_error {
	my $now = localtime(); 
	print STDERR "[$now] ".__PACKAGE__."::".$_[0],"\r\n";
	$error .= shift(@_).(exists $ENV{'REQUEST_METHOD'} ? '<br>' : "\r\n");
}

## No parameters
##
## Resets global $error variable 
##
sub _reset_error {
	$error = '';
}

## Parameters 3
## 	1. object
## 	2. options
## 	3. boolean ( used for xca query check )
##
## returns
##	repository URL endpoint 
##
sub _set_rep_endpoint {
	my $self     = shift;
	my $options  = shift;
	my $xcaquery = shift;

	my $endpoint = $options->{'rependpoint'}->{'val'};
	my $protocol = $options->{'protocol'}->{'val'};

	if ($xcaquery) {
		$endpoint  = $options->{'xcarependpoint'}->{'val'};
	}

	$endpoint =~ s/^http.*:\/\///i;

	## Add Hoc queries use the registry for a endpoint
	##
	return $protocol.'://'.$endpoint;
}

## Parameters 3
## 	1. object
## 	2. options
## 	3. boolean ( used for xca query check )
##
## returns
##	registry URL endpoint 
##
sub _set_reg_endpoint {
	my $self     = shift;
	my $options  = shift;
	my $xcaquery = shift;

	my $endpoint = $options->{'regendpoint'}->{'val'};
	my $protocol = $options->{'protocol'}->{'val'};

	if ($xcaquery) {
		$endpoint  = $options->{'xcaregendpoint'}->{'val'};
	}

	$endpoint =~ s/^http.*:\/\///i;

	## Add Hoc queries use the registry for a endpoint
	##
	return $protocol.'://'.$endpoint;
}

## Builds person ID string with OID domain value
##
## Parameters
##	1. object
##	2. person ID w/o OID
## 	3. Hash ref (options)
##
sub _set_person_id {
	my $self      = shift;
	my $person    = shift;
	my $options   = shift;

	my $id_type   = $options->{'idtype'}->{'val'};

	my $namespace = ( exists $options->{'pixnamespaceid'}           && 
                          $options->{'pixnamespaceid'}->{'val'} =~ /y/i &&
                          $options->{'namespace'}->{'val'} =~ /\S/i  ? $options->{'namespace'}->{'val'} : '');

	return $person.'^^^'.$namespace.'&amp;'.$id_type.'&amp;ISO';
}

## Sets the meta data query attribute
##
## Parameters
##	1. object
## 	2. meta data query
##
sub _set_query {
	my $self = shift;
	$self->{'query'} = shift;
}

## Returns the query attribute
##
## Parameters
##	1. object
##
sub _get_query {
	my $self = shift;
	return $self->{'query'};
}

## parameters 2
##	1. object
##	2. $args hash ref (ATNA::Channel parameter values)
##
## return
##	success - ATNA::Channel object stored in $self
##	failure - undef
##
sub _init_atna {
	my ( $self, $args ) = @_;

	my $config = {
		'SiteID'                 => $args->{'siteid'},
		'LocationID'             => $args->{'locationid'},
		'ApplicationName'        => 'TouchPoint',
		'ATNARepository'         => $args->{'atnarepository'},
		'ATNACachePath'          => $args->{'atnacachepath'},
		'ATNARepositoryPort'     => $args->{'atnaport'},
		'ATNARepositoryProtocol' => $args->{'atnaprotocol'},
		'ATNAUseTLS'             => $args->{'atnatlsusecertfiles'},
		'ATNATLSVersion'         => $args->{'atnatlsversion'}
	};

	if ( $args->{'atnatlsusecertfiles'} ) {
		## Check for certificate file
		##
		my $atna_error;
		for my $ssl_file (qw(atnatlscertfile atnatlskeyfile atnatlscafile)) {
			unless ( -f "$args->{$ssl_file}" ) {
				$atna_error = 1;
				$self->_set_atna_error_code(CRITICAL);
				$self->_set_atna_error("Error - missing or invalid certificate file for option $ssl_file<BR>");
				HIE::_set_error("_init_atna() -- Error: missing certificate file for option $ssl_file");
			}
		}

		unless ( exists $args->{'atnaprotocol'} && $args->{'atnaprotocol'} =~ /tcp/i ) {
			$atna_error = 1;
			$self->_set_atna_error_code(CRITICAL);
			$self->_set_atna_error("Error - ATNA option atnaprotocol must be TCP for TLS<BR>");
			HIE::_set_error("_init_atna() -- ATNA option atnaprotocol must be TCP for TLS");
		}

		return undef if $atna_error;

		$config->{'ATNATLSCiphers'}    = $args->{'atnatlscipher'};
		$config->{'ATNATLSCertFile'}   = $args->{'atnatlscertfile'};
		$config->{'ATNATLSKeyFile'}    = $args->{'atnatlskeyfile'};
		$config->{'ATNATLSCACertFile'} = $args->{'atnatlscafile'};
		$config->{'ATNATLSPassPhrase'} = $args->{'password'};
	};

	eval {
		$self->{'atna_channel_object'} = new ATNA::Channel($config);
	};

	if ($@) {
		$self->_set_atna_error_code(CRITICAL);
		$self->_set_atna_error(__PACKAGE__.'::_init_atna() -- Error ATNA::Channel() '.$@.'<BR>');
		HIE::_set_error("_init_atna() -- Error ATNA::Channel() $@");
		return undef;
	}
		
	return $self->{'atna_channel_object'};
}

## parameters 2
##	1. object
##	2. hash ref ( all atna option vals )
##
## no return
##
sub _log_atna_entry {
	my ( $self, $args ) = @_;

	## All ATNA Functions 
	##
	my $replyto = ( exists $args->{'atnareplyto'}  &&
			$args->{'atnareplyto'} =~ /\S/ ? 
		  	$args->{'atnareplyto'} : 'http://'
	);

	my $transaction_type;

	## Same for all 3 transaction types
	##
	my $atna_args = {
			'Outcome'         => ( $self->response_code() ? ${\OUTCOME_SUCCESS} : ${\OUTCOME_MINOR_FAILURE}),
			'PatientID'       => $args->{'patid'}.'^^^'.$args->{'namespace'}.'&'.$args->{'idtype'}.'&ISO',
			'ServiceEndPoint' => $args->{'endpoint'},
			'ReplyTo'	  => $replyto
	};

	if ( $args->{'soapaction'} =~ /query/i ) {
		$atna_args->{'Query'}   = $args->{'xdsquery'};
		$atna_args->{'QueryID'} = $args->{'queryid'};
		$transaction_type = 'log_registry_stored_query';

		eval {
			$self->{'atna_channel_object'}->log_registry_stored_query($atna_args);
		};
	} elsif ( $args->{'soapaction'} =~ /retrieve/i ) {
		$atna_args->{'Documents'} = $args->{'documents'};
		$transaction_type = 'log_retrieve_document_set';

		eval {
			$self->{'atna_channel_object'}->log_retrieve_document_set($atna_args);
		};
	} elsif ( $args->{'soapaction'} =~ /provide/i ) {
		$atna_args->{'UniqueID'} = $args->{'uniqueid'};
		$transaction_type = 'log_provide_and_register_document_set_b';

		eval {
			$self->{'atna_channel_object'}->log_provide_and_register_document_set_b($atna_args);
		};
	}

	if ($@) {
		HIE::_set_error("_log_atna_entry() -- ATNA FAILURE failed $transaction_type() $@");
		$self->_set_atna_error("ATNA FAILURE failed $transaction_type()");
	}
}

## Parameter
## 	$AUTOLOAD - global
##
sub AUTOLOAD {
	my ( $self, $value ) = @_;
	
	if ( $AUTOLOAD =~ /HIE\:+atna_(.*)/i ) {
		return $status->{'atna_'.$1};
	} elsif ( $AUTOLOAD =~ /HIE\:+response_(.*)/i ) {
		return $self->{'webservice_object'}->response($1);
	} elsif ( $AUTOLOAD =~ /HIE\:+_set_atna_(.*)/i ) {
		$status->{'atna_'.$1} .= $value;
	} elsif ( $AUTOLOAD eq 'HIE::set_pnr_content_type' ) {
		$self->{'pnr_content_type'} = $value;
	} elsif ( $AUTOLOAD eq 'HIE::set_xds_query' ) {
		$self->{'query'} = $value;
	} elsif ( $AUTOLOAD eq 'HIE::get_query_errors' ) {
		return $self->{'webservice_object'}->query_errors();
	} elsif ( $AUTOLOAD eq 'HIE::_reset_status' ) {
		map{ $status->{$_} = ''; } keys %{$status};
	} elsif ( $AUTOLOAD eq 'HIE::tls_error' ) {
		$self->{'webservice_object'}->get_tls_error();
	} elsif ( $AUTOLOAD eq 'HIE::get_xca_errors' ) {
		return $self->{'webservice_object'}->get_xca_errors();
	} else {
		 die "$AUTOLOAD is undefined";
	  }
}

1;
