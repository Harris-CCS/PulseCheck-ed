use strict;

## Package: IBEX::WS::ERx
##
## Purpose: Create and send commands for e-prescribing
##
## Methods: new
##          data
##          dataset
##          log_error
##          send_command
##          _get_xml_data
##          _init
##          _make_message_xml
##          _make_multiple_tags
##          _make_tag
##          _transform_tag
##
## Tests:
package IBEX::WS::ERx;

use IBEX::AUTH;
use IBEX::DB;
use IBEX::Utils;
use LWP::UserAgent;
use XML::Simple;
use JSON;

use IBEX::Settings::Site;
use Data::Dumper;

use constant {
  ## DrFirst uses y/n for Yes/No
  YES => 'y',
  NO  => 'n',

  DR_FIRST_DATETIME_FORMAT => '%m/%d/%Y %H:%M:%S %Z',
};

use constant {
  MAIN_TAG => 'RCExtRequest',

  DATA_MAPPING => {
    'RcopiaPracticeUsername' => {'map' => {'org' => 'erx_practiceusername'}},
  },

  ## mapping for tags that are for specific commands
  COMMAND_MAPPING => {
    'send_patient' => {
      'Synchronous' => {'field' => 'sync', 'default' => YES},
      'CheckEligibility' => {'field' => '', 'default' => YES},
    },
    'check_drug_formulary' => {
      'Alternatives' => {'field' => 'alt', 'default' => NO},
      'AltFormulary' => {'field' => 'alt_form', 'default' => NO},
    },
    'update_drug_history' => {
      'PatientConsent' => {'field' => 'erx_med_hst_consent', 'default' => YES},
    },
  },

  ## Arrays of different tags needed for commands
  COMMAND_COMMON_TAGS => {
    'check_drug_formulary'              => ['index_drugs', 'formularies'],
    'search_drug'                       => ['search_drug'],
    'search_pharmacy'                   => ['search_pharmacy'],
    'send_patient'                      => ['patients'],
    'update_drug_history'               => ['patient'],
    'update_eligibility'                => ['patient'],

    'update_prescription_events'        => ['last_update_date'],
    'update_rxchange'                   => ['last_update_date'],
    'update_rxfill'                     => ['last_update_date'],
	'update_notification'               => ['last_update_date'],

    # EPCS commands
    'epcs_get_prescriber_status'        => ['provider_list'],
  },

  COMMAND_URL => {
    'check_drug_formulary'              => 'erx_url',
    'prescribe'                         => '',     # Java implementation
    'search_drug'                       => 'erx_url',
    'search_pharmacy'                   => 'erx_url',
    'send_patient'                      => 'erx_url2',
    'update_drug_history'               => 'erx_url2',
    'update_eligibility'                => 'erx_url2',
    'update_prescription_status'        => 'erx_url2',
    'update_prescription_events'        => 'erx_url2',
    'update_rxchange'                   => 'erx_url2',
    'update_rxfill'                     => 'erx_url2',
	'update_notification'               => 'erx_url2',
    'send_patient'                      => 'erx_url3',
    'epcs_get_prescriber_status'        => 'erx_url3',
  },

  TAG_CLASSES => {
    'caller'          => 'IBEX::WS::ERx::Caller',
    'drug_list'       => 'IBEX::WS::ERx::DrugList',
    'drug'            => 'IBEX::WS::ERx::Drug',
    'formularies'     => 'IBEX::WS::ERx::FormularyList',
    'formulary'       => 'IBEX::WS::ERx::Formulary',
    'index_drug'      => 'IBEX::WS::ERx::IndexDrug',
    'index_drugs'     => 'IBEX::WS::ERx::IndexDrugList',
    'patients'        => 'IBEX::WS::ERx::PatientList',
    'patient'         => 'IBEX::WS::ERx::Patient',
    'last_update_date'      => 'IBEX::WS::ERx::LastUpdateDate',
    'pharmacy'        => 'IBEX::WS::ERx::Pharmacy',
    'search_drug'     => 'IBEX::WS::ERx::SearchDrug',
    'search_pharmacy' => 'IBEX::WS::ERx::SearchPharmacy',
    'provider_list'   => 'IBEX::WS::ERx::ProviderList',
    'provider'        => 'IBEX::WS::ERx::Provider',
    'provider_state'  => 'IBEX::WS::ERx::ProviderState',
    'prescription'    => 'IBEX::WS::ERx::Prescription',
    'prescriptions'   => 'IBEX::WS::ERx::PrescriptionList',
    'prescription_status' => 'IBEX::WS::ERx::PrescriptionStatus',
    'sig'             => 'IBEX::WS::ERx::Sig',
  },

  NEED_ARRAY => {
    'check_drug_formulary'          => ['Reaction', 'Warning', 'Alternative', 'CoPay'],
    'search_pharmacy'               => ['Pharmacy'],
    'update_drug_history'           => ['Diagnosis'],
    'update_eligibility'            => ['Insurance', 'Formulary', 'CoPay'],

    'update_prescription_events'    => ['Prescription','TransmissionEvent','CancelResponseReason'],
    'update_rxchange'               => ['RxChange','MedicationRequested','Communication'],
    'update_rxfill'                 => ['PharmacyFillEvent'],
	'update_notification'           => ['Notification'],

    'check_epcs_state_drug_permissions' => ['StateEpcsDrugPermission'],
    'epcs_get_prescriber_status' => ['EPCSPrescriberStatus','EPCSGrant'],
  },

  PARAMS => [
    {'org' => 'IBEX::Org'}, ## a hash reference of org data or an IBEX::Org object 'erx_url' and 'erx_practicename' should be set
  ],
};

## Method: new
##
## Purpose: Create a new IBEX::WS::ERx object
##
## Parameters: 0 - an IBEX::DB object
##             1 - a hash ref of parameters for the object, see the PARAMS constant for details
##
## Returns: A new IBEX::WS::ERx object
##
## Note: This class is a base class, so changes should not break child classes
sub new {
  my $class = shift;
  my $db = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  my $self = bless {'db' => $db, 'params' => $params}, $class;

  $self->_init($params);

  return $self;
}

## Method: data
##
## Purpose: Getter/setter for the object's data
##
## Parameters: 0 - the field getting set
##             1 (optional) - the new value for the field
##
## Returns: the field's value
sub data {
  my $self = shift;
  my $field = shift;
  my $value = shift;

  if (defined $value) {
    $self->{'data'}->{$field} = $value;
  }

  return $self->{'data'}->{$field};
}

## Method: dataset
##
## Purpose: Set an entire hash of data
##
## Parameters: 0 - a hash reference that will be sent to data()
##
## Returns: None
sub dataset {
  my $self = shift;
  my $data_set = shift;

  foreach my $key (keys %{$data_set}) {
    $self->data($key, $data_set->{$key});
  }
  return;
}

## Method: save
##
## Purpose: Save data returned from the call
##
## Parameters: 0 - the returned data
##
## Returns: A boolean indicating whether or not something was saved
##
## Note: Each child class should have their own version if they need to save
sub save {
  return;
}

## Method: log_transaction
##
## Purpose
##
## Returns:
sub log_transaction {
  my ( $self, $ibex, $rcopia, $command, $status, $xml_sent, $data_received ) = @_;

  my $sql = 'INSERT INTO ibex..rcopia_erx_log (timestamp, ibex, rcopia, command, status, xml_sent, xml_received) VALUES (GetDate(),?,?,?,?,?,?)';
  $self->{'db'}->execute( $sql, $ibex || '', $rcopia, $command, $status, $xml_sent, $data_received  );
}

## Method: send_command
##
## Purpose: Send a specific command to DrFirst
##
## Parameters: 0 - the command to send
##
## Returns: The XML of the <Response> tag from the request
sub send_command {
  my $self = shift;
  my $command = shift;
  my $ibex = shift;

  my $xml = $self->_make_message_xml($command);
  ## DrFirst gets confused with escaped quotes, so we'll unescape them here
  $xml =~ s/&quot;/\"/g;
  $xml =~ s/&apos;/\'/g;

  my $ua = LWP::UserAgent->new();
  my $response = $ua->post($self->data('org')->get_field(COMMAND_URL()->{$command}), {'xml' => $xml});

  unless ($response->is_success) {
		$self->log_transaction ( $ibex, '', $command, 'F', $xml, $response->status_line );
    return {};
  }
  ## for some reason, the returns can either be "xml=<xml string>" or "<xml string>"
  my $response_string = $response->content;
  my $response_xml_part = (split /xml=/, $response_string, 2)[1] || $response_string;
  my $response_xml = eval {XMLin($response_xml_part, 'suppressempty' => '', 'ForceArray' => NEED_ARRAY()->{$command})};


	if ( lc $response_xml->{'Response'}->{'Status'} ne 'ok' ) {
		$self->log_transaction ( $ibex, '', $command, 'E', $xml, $response_string );
	}
  elsif ( $command eq 'update_prescription_events' ) {
    if ( $response_xml->{'Response'}->{'PrescriptionList'} ) {
      $self->log_transaction ( $ibex, '', $command, 'C', $xml, $response_string );
    }
  }
  elsif ( $command eq 'update_rxchange' ) {
    if ( $response_xml->{'Response'}->{'RxChangeList'}->{'Number'} gt '0' ) {
      $self->log_transaction ( $ibex, '', $command, 'C', $xml, $response_string );
    }
  }
  elsif ( $command eq 'update_rxfill' ) {
    if ( $response_xml->{'Response'}->{'PharmacyFillEventList'}->{'Number'} gt '0' ) {
      $self->log_transaction ( $ibex, '', $command, 'C', $xml, $response_string );
    }
  }
  elsif ( $command eq 'update_notification' ) {
    if ( $response_xml->{'Response'}->{'NotificationList'}->{'Number'} gt '0' ) {
      $self->log_transaction ( $ibex, '', $command, 'C', $xml, $response_string );
    }
  }
  else {

    # Find the rcopia sent in the XML
    my $rcopia = '';
    if    ($command eq 'check_drug_formulary') {
      $rcopia = $response_xml->{'Request'}->{'Search'}->{'RcopiaID'};
    }
    elsif ($command eq 'search_pharmacy') {
      $rcopia = $response_xml->{'Request'}->{'Search'}->{'RcopiaID'};
    }
    elsif ($command eq 'update_drug_history' || $command eq 'update_eligibility') {
      $rcopia = $response_xml->{'Request'}->{'Request'}->{'Patient'}->{'RcopiaID'};
    }
    elsif ($command eq 'update_prescription_events') {
      $response_xml->{'Response'}->{'ibex'} = $ibex;
    }

   	$self->log_transaction ( $ibex || '', $rcopia || '', $command, 'C', $xml, $response_xml_part );
  }

  return $@ ? {} : $response_xml->{'Response'};
}

## Method: _get_xml_data
##
## Purpose: Get the XML for a specific piece of data,
##          using the DATA_MAPPING constant
##
## Parameters: None
##
## Returns: A hash used for XML
sub _get_xml_data {
  my $self = shift;

  ## Get the info to map hash entries to xml tags.
  my %xml_entry;
  foreach my $xml_tag (keys %{$self->DATA_MAPPING()}) {
    my $tag = $self->_transform_tag($self->DATA_MAPPING()->{$xml_tag});
    $xml_entry{$xml_tag} = [$tag] if $tag =~ /\S/;
  }

  return \%xml_entry;
}

## Method: _init
##
## Purpose: initialize the object's data
##
## Parameters: 0 - a hash ref with the object's PARAMS as keys
##
## Returns: None
sub _init {
  my $self = shift;
  my $params = shift;

  my $site_settings = IBEX::Settings::Site->new({
  	'site' => $params->{'org'}->{'site'},
  	'db'   => $self->{'db'},
  });
  $self->{'engine_version'} = $site_settings->get('erx_engine');

  ## Loop thru the parameters, setting them to the appropriate type, if necessary
  foreach my $param (@{$self->PARAMS()}) {
    my ($param_name, $param_type);

    if (ref $param eq ref {}) {
      ($param_name, $param_type) = %{$param};
    }
    elsif (!ref $param) {
      $param_name = $param;
    }

    my $value = IBEX::Utils::copy_struct($params->{$param_name});

    if (!ref $param_type) {
      if ($param_type =~ /^IBEX::/ && !UNIVERSAL::isa($value, $param_type) && IBEX::Utils::use_package($param_type)) {
        $value = $param_type->new($value);
      }
    }
    elsif (ref $param_type eq ref []) {
      my @values = @{$value};
      if (my $class = $param_type->[0]) {
        foreach (@values) {
          if (!UNIVERSAL::isa($_, $class) && IBEX::Utils::use_package($class)) {
            $_ = $class->new($_);
          }
        }
      }
    }
    $self->data($param_name, $value);
  }

  return;
}

## Method: _make_message_xml
##
## Purpose: Create the XML for a message to DrFirst
##
## Parameters: 0 - the command being sent
##
## Returns: an XML string that can be sent to DrFirst
sub _make_message_xml {
  my $self = shift;
  my $command = shift;

  my %xml_data = (
    'version' => $self->{'engine_version'},
    %{$self->_get_xml_data()},
    $self->_make_tag('caller')
  );

  my @request_data = ('Command' => [$command]);
  if (
    (
      $command eq 'update_prescription_events' ||
      $command eq 'update_rxchange' ||
      $command eq 'update_rxfill' ||
	  $command eq 'update_notification'
    ) &&
      $self->{'params'}->{'last_update_date'}
  ) {
    push @request_data, ('LastUpdateDate' => [$self->{'params'}->{'last_update_date'}]);
  }
  else {
    ## make an array to easily push onto it
    foreach my $needed_tag (@{COMMAND_COMMON_TAGS()->{$command}}) {
      push @request_data, $self->_make_tag($needed_tag);
    }
    foreach my $unique_tag (keys %{COMMAND_MAPPING()->{$command}}) {
      my $tag_key = COMMAND_MAPPING()->{$command}->{$unique_tag};
      my $field = $tag_key->{'field'};
      $self->data($field, $self->{'params'}->{$field});
      my $tag = $self->_transform_tag($tag_key);
      push @request_data, $unique_tag => [$tag] if $tag =~ /\S/;
    }
  }

  $xml_data{'Request'} = {@request_data};
  return XMLout(\%xml_data, 'RootName' => MAIN_TAG());
}

## Method: _make_multiple_tags
##
## Purpose: Make multiple tags of the same kind (e.g. multiple <Patient> tags for a <PatientList>)
##
## Parameters: 0: the id for the tag
##             1: array ref of data for the tags
##
## Returns: a hash ref of the tag name to an array of hash refs, suitable for XML::Simple
sub _make_multiple_tags {
  my $self = shift;
  my $tag_id = shift;
  my $tag_data_list = shift;

  my ($tag_name, @tag_data);
  foreach my $single_tag_data (@{$tag_data_list}) {
    ## We get a hash back, so the first value is the key (needed for the tag name)
    ## and the second is the value.  Because we have to make multiple tags (getting the name from the hash),
    ## we want to make it like 'Patient' => [ \%patient_values_1, \%patient_values_2 ]
    ## This is because XML::Simple is a bit wacky, in my opinion.
    my @tag_info = $self->_make_tag($tag_id, $single_tag_data);
    $tag_name = $tag_info[0];
    push @tag_data, @{$tag_info[1]};
  }

  return {$tag_name => \@tag_data};
}

## Method: _make_tag
##
## Purpose: Create a tag for the XML
##
## Parameters: 0: the tag that is needed
##             1: unique data to use (instead of the parameters for the object)
##
## Returns: a hash for the tag that's needed, suitable for XML::Simple
sub _make_tag {
  my $self = shift;
  my $needed_tag = shift;
  my $extra_data = shift;

  my $tag_class = TAG_CLASSES()->{$needed_tag};
  my $path = $tag_class . '.pm';
  $path =~ s/::/\//g;
  require $path;

  my %tag_params;
  foreach my $param (@{$tag_class->PARAMS()}) {
    my $tag_param_name = ref $param eq ref {} ? each %{$param} : $param;##get the key for the parameter hash
    $tag_params{$tag_param_name} = exists $extra_data->{$tag_param_name} ? $extra_data->{$tag_param_name} : $self->{'params'}->{$tag_param_name};
  }

  my $tag_object = $tag_class->new($self->{'db'}, \%tag_params);
  $tag_object->{'params'} = $self->{'params'};
  return $tag_object->MAIN_TAG() => [$tag_object->_get_xml_data()];
}

## Method: _transform_tag
##
## Purpose: do a transformation of data to a value for a needed tag
##
## Parameters: a hash of how data gets mapped for a tag
##
## Returns: the value needed for the tag
sub _transform_tag {
  my $self = shift;
  my $tag_transform = shift;

  my $tag_value;
  ## we need to build a value based on a known object.
  if (my $tag_set = $tag_transform->{'tag_set'}) {
    $tag_value = ($self->_make_tag($tag_set, $self->{'params'}->{$tag_set}))->[0];
  }
  ## we need to use a function to transform our data
  elsif (my $func = $tag_transform->{'function'}) {
    $tag_value = $self->$func();
  }
  ## we need to get a field from a certain parameter
  elsif (my $map = $tag_transform->{'map'}) {
    my ($map_key, $map_value) = %{$map};
    if ($self->data($map_key)->can('get_field')) {
      $tag_value = $self->data($map_key)->get_field($map_value);
    }
    else {
      $tag_value = $self->data($map_key)->{$map_value};
    }
  }
  ## no transformation, just use the value we have
  else {
    $tag_value = $self->data($tag_transform->{'field'});
  }

  if ($tag_value !~ /\S/ && $tag_transform->{'default'}) {
    $tag_value = $tag_transform->{'default'};
  }

  return $tag_value;
}

1;
