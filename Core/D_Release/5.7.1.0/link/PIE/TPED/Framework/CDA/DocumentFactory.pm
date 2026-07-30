package CDA::DocumentFactory;

use strict;

use CDA::Template;
use CDA::PartFactory;

my $instance;

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD get_instance
##--------------------------------------------------------------------------
sub get_instance {
    my ($class) = @_;
    
    if (not defined($instance)) {
        $instance = bless ({} => $class);
        $instance->init();
    }    
    return $instance;
}

##--------------------------------------------------------------------------
## METHOD create
##--------------------------------------------------------------------------
sub create {
    my ($self, %args) = @_;
    
    my $data = $args{'data'};    
    if (not (defined($data) &&
             UNIVERSAL::isa($data, 'DataModel::ClinicalDocument'))) {
        die "data shall be a DataModel::ClinicalDocument instance";
    }
    my $type = $args{'type'};
    if (not defined($type)) {
        die "document type shall be specified";
    }
    my $templates = CDA::Template->get_instance($type);
    if (not defined($templates)) {
        die "not defined document type '$type'";
    }
    
    my $binding = $self->_bind_clinical_document($templates, $data);
    my $pf = CDA::PartFactory->get_instance();
    return $pf->create(
            'CDA::DataType::ClinicalDocument',
            'ClinicalDocument',
            $binding);
}

##--------------------------------------------------------------------------
## METHOD init
##--------------------------------------------------------------------------
sub init() {
    my ($self) = @_;
    
    $self->init_code_system_map();
}

##--------------------------------------------------------------------------
## METHOD init_code_system_map
##--------------------------------------------------------------------------
sub init_code_system_map() {
    my ($self) = @_;
    
    $self->{'_code_system_map'} = {};
    if (defined ($self->{'_terminology_service'})) {
        my $maps = $self->{'_terminology_service'}->get_supported_maps();
        foreach my $map (@$maps) {
            my $source_map = $map->{'source_code_system'}; 
            my $target_map = $map->{'target_code_system'}; 
            $self->{'_code_system_map'}->{$source_map}->{$target_map}
                = $map->{'name'};
        }
    }
}

##**************************************************************************
## PRIVATE METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD _bind_address
##--------------------------------------------------------------------------
sub _bind_address {
    my ($self, $address) = @_;
    
    my $bound_address = {};
    if($address->not_null()) {
        my @street_address;
        foreach my $street (@{$address->get('street_address')}) {
            push @street_address, { 'TXT' => $street } if ($street);    
        }
        $bound_address->{'streetAddressLine'} = \@street_address
            if (@street_address);
        $bound_address->{'city'} = {'TXT' => $address->get('city')}
            if ($address->get('city'));
        $bound_address->{'state'} = {'TXT' => $address->get('state')}
            if ($address->get('state'));
        $bound_address->{'postalCode'} = {'TXT' => $address->get('zip')}
            if ($address->get('zip'));
        $bound_address->{'country'} = {'TXT' => $address->get('country')}
            if ($address->get('country'));
    }
    else {
        return _null_flavor();
    }
    return $bound_address;
}

##--------------------------------------------------------------------------
## METHOD _bind_clinical_document
##--------------------------------------------------------------------------
sub _bind_clinical_document {
    my ($self, $templates, $data) = @_;

    my $header = $data->get("header");
    my $author = { 'time' => $header->{'time'},
                   'assignedAuthor' => {}};
    my $visit = $data->get('visit');
    
    my $entity = $header->{'author'};
    if ($entity) {
        $author->{'assignedAuthor'}->{'id'} = $self->_bind_coded_id($entity->get('id'));
        if($entity->isa('Entity::Device')) {
            $author->{'assignedAuthor'}->{'assignedAuthoringDevice'} = {
                'code' => $self->_bind_coded_id($entity->get('id')),
                'manufacturerModelName' => { 'TXT' => $entity->get('product')},
                'softwareName' => { 'TXT' => $entity->get('software')}
            };
        }
        else {
            $author->{'assignedAuthor'}->{'assignedPerson'} = {
                'name'  => $self->_bind_person_name($entity->get('name'))
            }
        }
    }
    
    my $doc_id = $self->_bind_coded_id($header->{'id'});
    my $doc_code = $self->_bind_coded_value($header->{'code'});
    my $doc_time = $self->_bind_time_value($header->{'time'});
    my $confidentiality = $self->_bind_coded_value($header->{'confidentiality'});
    my $organization = $self->_bind_organization($visit->get('organization'));
    my $patient_role = {'patientRole' => $self->_bind_person_entity('patient', $visit->get('patient'))};
    
    # my $sections = $self->_bind_sections($data);
    my $doc_data = {
        'xmlns'         => 'urn:hl7-org:v3',
        'xmlns:sdtc'    => 'urn:hl7-org:sdtc'
    };
    $doc_data->{'realmCode'}     = { 'code' => undef };
    $doc_data->{'id'}            = $doc_id;
    $doc_data->{'code'}          = $doc_code;
    $doc_data->{'title'}         = {'TXT' => ($header->{'title'} || $templates->get_type())};
    $doc_data->{'effectiveTime'} = $doc_time;
    $doc_data->{'confidentialityCode'} = $confidentiality;
    $doc_data->{'recordTarget'}  = $patient_role;
    $doc_data->{'author'}        = $author;
    $doc_data->{'informant'}     = undef;
    $doc_data->{'representedOrganization'} = $organization;
    $doc_data->{'custodian'}     = {
            'assignedCustodian' => {
                'representedCustodianOrganization' => $organization,
            }
        };
    $doc_data->{'documentationOf'} = {
        'typeCode' => 'DOC',
        'serviceEvent' => $self->_bind_service_event($visit)
    };
    ## $doc_data->{'component'} = { 'structuredBody' => { 'component' => $sections } };
    $doc_data->{'component'} = { 'structuredBody' => { 'component' => {
            'section' => { 'text' => { 'TXT' => 'dummy' }}
        } } };
    return new HL7::DataBinding($doc_data);
}

##--------------------------------------------------------------------------
## METHOD _bind_sections
##--------------------------------------------------------------------------
sub _bind_sections {
    my ($self, $template, $data) = @_;
    
    my (@sections, $section);
    # $section = $self->_bind_allergies_section($data->get('allergies'));
    push @sections, $section if ($section);
    
    return \@sections;
}

##--------------------------------------------------------------------------
## METHOD _bind_allergies_section
##--------------------------------------------------------------------------
sub _bind_allergies_section {
    my ($self, $allergies) = @_;
    
    foreach my $allergy (@$allergies) {
        
    }
}

##--------------------------------------------------------------------------
## METHOD _bind_coded_value
##--------------------------------------------------------------------------
sub _bind_coded_value {
    my ($self, $coded, $target, $translation) = @_;

    if (defined($coded) && $coded->not_null()) {
        my $code_system  = $coded->get('code_system');
        my $code    = $coded->get('code');
        my $map = $self->_get_code_system_map($code_system, $target);
        my ($mapped_code, $bound_code);
        if(defined($map)) {
            eval {
                $mapped_code
                    = $self->{'_terminology'}->map_concept_code($code_system, $code);
                $bound_code = { 'codeSystem' => $mapped_code->get('code_system'),
                         'code' => $mapped_code->get('code'),
                         'displayName' => $mapped_code->get('display_name'),
                         'assigningAuthorityName' => $mapped_code->get('authority')
                        };
                if(defined($translation)) {
                    my $translated_code = $self->_bind_coded_value($coded, $translation);
                    if(defined($translated_code)) {
                        $bound_code->{'translation'} = $translated_code;
                    }
                }
                return $bound_code;
            };    
            if ($@) {
                $self->_log(__PACKAGE__."::_bind_coded_value($code_system, $code) ".$@);
            }
        }
        my $bound;
        eval {
            $bound = {
                'code' => $coded->get('code'),
                'codeSystem' => $coded->get('code_system'),
                'displayName' => $coded->get('display_name'),
            };
        };
        if ($@) {
            printf "died when %s(%s)\n", $coded->get('code'), $coded->get('code_system');
        }
        return $bound;
    }
}

##--------------------------------------------------------------------------
## METHOD _bind_organization
##--------------------------------------------------------------------------
sub _bind_organization {
    my ($self, $organization) = @_;
    
    if (defined($organization) && $organization->not_null()) {
        my @telecom;
        if ($organization->get('phone')) {
            push @telecom, { 'value' => "tel:".$organization->get('phone')};
        }
        if ($organization->get('fax')) {
            push @telecom, { 'value' => "fax:".$organization->get('fax')};
        }
        return {
            'id'    => $self->_bind_coded_id($organization->get('id')),
            'name'  => $organization->get('name'),
            'addr'  => $self->_bind_address($organization->get('address')),
            'telecom'   => \@telecom
        };
    }
    return _null_flavor();
}

##--------------------------------------------------------------------------
## METHOD _bind_person_name
##--------------------------------------------------------------------------
sub _bind_person_name {
    my ($self, $person) = @_;

    if(not defined($person->first_name() || $person->middle_name() || $person->last_name())) {
        return _null_flavor();
    }
    my @given;
    push @given, {'TXT' => $person->first_name()}
        if length($person->first_name());        
    push @given, {'TXT' => $person->middle_name()}
        if length($person->middle_name());
    
    my $name_data = {};
    $name_data->{'given'} = \@given if (@given);    
    $name_data->{'family'} = {'TXT' => $person->last_name()}
        if length($person->last_name());
        
    return $name_data;
}

##--------------------------------------------------------------------------
## METHOD _bind_person_telecom
##--------------------------------------------------------------------------
sub _bind_person_telecom {
    my ($self, $person) = @_;
    
    my @telecom;
    push @telecom,  { 'value' => 'tel:'.$person->get('home_phone'), 'use' => 'HP' }
        if length($person->get('home_phone'));
    push @telecom,  { 'value' => 'tel:'.$person->get('work_phone'), 'use' => 'WP' }
        if length($person->get('work_phone'));
    push @telecom,  { 'value' => 'fax:'.$person->get('fax') }
        if length($person->get('fax'));
    push @telecom,  { 'value' => 'mail://'.$person->get('email') }
        if length($person->get('email'));
    return @telecom? \@telecom : _null_flavor();
}

##--------------------------------------------------------------------------
## METHOD _bind_person_entity
##--------------------------------------------------------------------------
sub _bind_person_entity {
    my ($self, $entity, $person) = @_;
    if ($person->not_null()) {
        my $data = {};
        $data->{'id'} = $self->_bind_coded_id($person->get('id')),
        $data->{'addr'} = $self->_bind_address($person->get('address')),
        $data->{'telecom'} = $self->_bind_person_telecom($person);
        $data->{$entity} = {};
        $data->{$entity}->{'name'} = $self->_bind_person_name($person);
        if ($person->isa('Entity::Person::Patient')) {
            $data->{$entity}->{'administrativeGenderCode'}
                = $self->_bind_coded_value($person->get('gender'));
            $data->{$entity}->{'birthTime'}
                = $self->_bind_time_value($person->get('date_of_birth'));
            $data->{$entity}->{'raceCode'}
                = $self->_bind_coded_value($person->get('race'));
            $data->{$entity}->{'ethnicGroupCode'}
                = $self->_bind_coded_value($person->get('ethnicity'));
        }        
        return $data;
    }
    return _null_flavor();
}

##--------------------------------------------------------------------------
## METHOD _bind_service_event
##--------------------------------------------------------------------------
sub _bind_service_event  {
    my ($self, $visit) = @_;
    
    my @performers;    
    my $doctor = $visit->get('attending_doctor');
    if ($doctor->not_null()) {
        push @performers, {
            'typeCode' => 'PRF',
            'functionCode' => $self->_bind_coded_value($doctor->get('role')),
            'assignedEntity' => $self->_bind_person_entity('assignedPerson', $doctor)
        };
    }
    $doctor = $visit->get('resident_doctor');
    if ($doctor->not_null()) {
        push @performers, {
            'typeCode' => 'PRF',
            'functionCode' => $self->_bind_coded_value($doctor->get('role')),
            'assignedEntity' => $self->_bind_person_entity('assignedPerson', $doctor)
        };
    }
    
    $doctor = $visit->get('extender_doctor');
    if ($doctor->not_null()) {
        push @performers, {
            'typeCode' => 'PRF',
            'functionCode' => $self->_bind_coded_value($doctor->get('role')),
            'assignedEntity' => $self->_bind_person_entity('assignedPerson', $doctor)
        };
    }    
}

##--------------------------------------------------------------------------
## METHOD _bind_coded_id
##--------------------------------------------------------------------------
sub _bind_coded_id {
    my ($self, $id) = @_;

    if (defined($id) && $id->not_null()) {
        return { 'extension' => $id->get('code'), 'root' => $id->get('code_system') };        
    }
}

##--------------------------------------------------------------------------
## METHOD _null_flavor
##--------------------------------------------------------------------------
sub _null_flavor {
    my ($flavor) = @_;
    
    return { 'nullFlavor' => $flavor || 'NI' };
}

##--------------------------------------------------------------------------
## METHOD _bind_time_value
##--------------------------------------------------------------------------
sub _bind_time_value {
    my ($self, $time) = @_;
    
    return $time =~ /^\d+/? { 'value' => $time } : _null_flavor();
}
##--------------------------------------------------------------------------
## METHOD _log
##--------------------------------------------------------------------------
sub _get_code_system_map {
    my ($self, $from, $to) = @_;
    
    if (not defined($self->{'_code_system_map'})) {
        $self->init_code_system_map();
    }
    if (exists $self->{'_code_system_map'}->{$from}->{$to}) {
        return $self->{'_code_system_map'}->{$from}->{$to};
    }
    return undef;
}


##--------------------------------------------------------------------------
## METHOD _log
##--------------------------------------------------------------------------
sub _log {
    my ($self, $error) = @_;
    
}

1;