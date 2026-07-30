use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::XML::ADT
##
## Purpose: Parses XML request for ADT message types 
##
## Methods: 
##          parse
##          _reset
##
package IBEX::WS::RESTAPI::Interfaces::XML::ADT;

use base 'IBEX::WS::RESTAPI::Interfaces::XML';
use IBEX::WS::RESTAPI::Constants qw(:all);

use XML::Simple;
use MIME::Base64;
use DateTime;
use IBEX::Time;

use constant {
    ERROR_INVALID_XML => 'Incoming XML is not valid: %s',
    ERROR_MISSING_XML => 'Incoming XML is blank or not defined.',
    ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse incoming XML. Missing required field: %s.',
    ERROR_NO_PATIENT_ELEMENTS =>
      'Unable to parse incoming XML.  No <Patient> elements defined.',
    ERROR_NO_MEDICATION_ELEMENTS =>
      'Unable to parse incoming XML.  No <Medication> elements defined.',
};

# These properties will be reset before every call to parse
use constant RESET_PROPERTIES => [ 'action', 'timestamp', 'allergies', 'chart_entries',
                                   'customcodes', 'directives', 'guarantor',
                                   'identification', 'chart_entries', 'insurance', 'medications',
                                   'merge', 'message', 'nextofkin', 'past_history', 'problems', 'races',
                                   'rawmessage', 'visit', 'vitalsigns', 'raw', 'escaped_xml' ];

## Method:  parse
## Purpose: Parses XML sets object properties from HSF PatientHL7XML schema 
##
## Params:  0: XML string
## Returns: boolean
##
sub parse {
  my ( $self, $string ) = @_;

  # Reset
  $self->_reset();
  
  # Verify $string is populated
  if ($self->is_blank($string)) {
    $self->_add_error( ERROR_MISSING_XML() );
    return FAILURE();  
  }
  
  # Create parser
  my $parser = new XML::Simple(
    'KeyAttr'       => '',
    'KeepRoot'      => TRUE(),
    'ForceArray'    => ['Allergy','Medication','Guaranteer','Insurer','Relative','Problem','Episode','History','Race','VitalSign','Attribute','ChartEntry'],
    'SuppressEmpty' => TRUE()
  );

  # Parse XML and return hashref
  my $raw;
  eval { $raw = $parser->XMLin($string); };
  if ($@) {
    $self->_add_error( sprintf( ERROR_INVALID_XML(), $@ ) );
    return FAILURE();
  }

  ## get all sections from XML <Patient/> object
  ## populate all properties via getter/setter 
  my $request = $raw->{ 'Request' };

  ## set attribute properties
  $self->action( $request->{ 'Action' } );
  $self->timestamp( $request->{ 'Timestamp' } );
  $self->source_name_space( $request->{ 'SourceNameSpace' } );
  $self->source_host( $request->{ 'SourceHost' } );
  $self->source_port( $request->{ 'SourcePort' } );
  $self->source_protocol( $request->{ 'SourceProtocol' } );
  $self->hsf_session_id( $request->{ 'HSFSessionId' } );
  $self->sending_user( $request->{ 'SendingUser' } );


  ## set allergies property, this is an array of allergy entries
  $self->allergies( $request->{ 'Allergies' }->{ 'Allergy' } );

  ## set customcodes property, this is a hash of entries
  $self->customcodes( $request->{ 'CustomCodes' } );

  ## set directives property, this is a hash of entries
  $self->directives( $request->{ 'Directives' } );

  ## set guarantor property, this is an array of entries
  $self->guarantor( $request->{ 'Guarantor' }->{ 'Guaranteer' } );

  ## set indentification property, this is a hash of entries
  $self->identification( $request->{ 'Identification' } );

  ## set chart_entries property, this is a hash of entries
  $self->chart_entries( $request->{ 'ChartEntries' } );

  ## set insurance property, this is an array of insurer entries
  $self->insurance( $request->{ 'Insurance' }->{ 'Insurer' } );

  ## set medications property, this is an array of medication entries
  $self->medications( $request->{ 'Medications' }->{ 'Medication' } );

  ## set merge property, this is a hash of merge entries
  $self->merge( $request->{ 'Merge' } );

  ## set message property, this is a hash of message entries
  $self->message( $request->{ 'Message' } );

  ## set relative property, this is an array of relative entries
  $self->nextofkin( $request->{ 'NextOfKin' }->{ 'Relative' } );

  ## set past_history property, this is a hash of entries
  $self->past_history( $request->{ 'CustomCodes' }->{ 'PastHistory' }->{ 'History' } );

  ## set problems property, this is an array of hash ref problem entries
  ## within each hash ref is a "episodes" key which is also an array of hash refs 
  $self->problems( $request->{ 'Problems' } );

  ## set races property
  $self->races( $request->{ 'Identification' }->{ 'Races' } );

  ## set RawMessage property, this is a hash ref RawMessage entries
  $self->rawmessage( $request->{ 'RawMessage' } );

  ## set visit property, this is a hash ref visit entries
  $self->visit( $request->{ 'Visit' } );

  ## set vitalsigns property, this is a hash ref vitalsigns entries
  $self->vitalsigns( $request->{ 'VitalSigns' }->{ 'VitalSign' } );

  # Save raw hash results and xml reqest escaped
  $self->{ 'raw' } = $raw;
  $self->{ 'escaped_xml' } = $parser->escape_value($string);

  return SUCCESS();
}

# Method: allergies
# Purpose: Getter/Setter that sets property allergies
#
# Params: none or property value
# Returns: array ref
#
sub allergies {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'allergies' } = $value;
  } else {
      return $self->{ 'allergies' };
  }
}

# Method: customcodes
# Purpose: Getter/Setter that sets property customcodes
#
# Params: none or property value
# Returns: hash ref 
#
sub customcodes {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'customcodes' } = $value;
  } else {
      return $self->{ 'customcodes' };
  }
}

# Method: past_history 
# Purpose: Getter/Setter that sets property past_history
#
# Params: none or property value
# Returns: hash ref 
#
sub past_history {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'past_history' } = $value;
  }

  return ( ref $self->{ 'past_history' } eq 'ARRAY' ? $self->{ 'past_history' } : [] );
}

# Method: directives
# Purpose: Getter/Setter that sets property directives
#
# Params: none or property value
# Returns: hash ref 
#
sub directives {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'directives' } = $value;
  } else {
      return $self->{ 'directives' };
  }
}

# Method: directive
# Purpose: Getter for a Directives element/option
#
# Params: none or property value
# Returns: hash ref 
#
sub directive {
  my ( $self, $value ) = @_;

  if ( exists $self->directives()->{ $value }  ) {
    return $self->directives()->{ $value };
  } else {
      return undef;
  }
}

# Method: guarantor 
# Purpose: Getter/Setter that sets property guarantor
#
# Params: none or property value
# Returns: array ref 
#
sub guarantor {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'guarantor' } = $value;
  } else {
      return $self->{ 'guarantor' };
  }
}

# Method: identification 
# Purpose: Getter/Setter that sets property identification
#
# Params: none or property value
# Returns: array ref
#
sub identification {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'identification' } = $value;
  } else {
      return $self->{ 'identification' };
  }
}

# Method: chart_entries 
# Purpose: Getter/Setter that sets property chart_entries
#
# Params: none or property value
# Returns: array ref
#
sub chart_entries {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'chart_entries' } = $value;
  } else {
      return $self->{ 'chart_entries' };
  }
}

# Method: first_name 
# Purpose: Getter only retrieves identification xml section FirstName
#
# Params: none 
# Returns: string or undef 
#
sub first_name {
  my $self = shift;

  if ( exists $self->{ 'identification' }->{ 'FirstName' } && $self->{ 'identification' }->{ 'FirstName' } =~ /\S/ ) {
    return $self->{ 'identification' }->{ 'FirstName' };
  } else {
      return undef;
  }
}

# Method: last_name 
# Purpose: Getter only retrieves identification xml section LastName
#
# Params: none 
# Returns: string or undef 
#
sub last_name {
  my $self = shift;

  if ( exists $self->{ 'identification' }->{ 'LastName' } && $self->{ 'identification' }->{ 'LastName' } =~ /\S/ ) {
    return $self->{ 'identification' }->{ 'LastName' };
  } else {
      return undef;
  }
}

# Method: date_of_birth 
# Purpose: Getter only retrieves identification xml section DateOfBirth 
#
# Params: none 
# Returns: string or undef 
#
sub date_of_birth {
  my $self = shift;

  if ( exists $self->{ 'identification' }->{ 'DateOfBirth' } && $self->{ 'identification' }->{ 'DateOfBirth' } =~ /\S/ ) {
    return $self->{ 'identification' }->{ 'DateOfBirth' };
  } else {
      return undef;
  }
}


# Method: date_of_birth_time
# Purpose: Getter only retrieves identification xml section DateOfBirth with 000000 appended
#
# Params: none 
# Returns: string or undef 
#
sub date_of_birth_time {
  my $self = shift;

  if ( exists $self->{ 'identification' }->{ 'DateOfBirth' } && defined $self->{ 'identification' }->{ 'DateOfBirth' } ) {

    my $year = $self->dob_year();
    my $month = $self->dob_month();
    my $day = $self->dob_day();
    my $formatted_dob;

    if ( defined $year && defined $month  && defined $day ){
      $formatted_dob = $year . $month . $day . '000000';
    }

    return $formatted_dob;

  } else {
      return undef;
  }
}

# Method: dob_month 
# Purpose: Getter only retrieves identification xml section dob_month
#
# Params: none 
# Returns: integer or undef 
#
sub dob_month {
  my $self = shift;

  if ( exists $self->identification()->{ 'DateOfBirth' }->{ 'Month' } && $self->identification()->{ 'DateOfBirth' }->{ 'Month' } =~ /\S/ ) {
    return $self->identification()->{ 'DateOfBirth' }->{ 'Month' };
  } else {
      return undef;
  }
}

# Method: dob_year 
# Purpose: Getter only retrieves identification xml section dob_year
#
# Params: none 
# Returns: integer or undef 
#
sub dob_year {
  my $self = shift;

  if ( exists $self->identification()->{ 'DateOfBirth' }->{ 'Year' } && $self->identification()->{ 'DateOfBirth' }->{ 'Year' } =~ /\S/ ) {
    return $self->identification()->{ 'DateOfBirth' }->{ 'Year' };
  } else {
      return undef;
  }
}

# Method: dob_day 
# Purpose: Getter only retrieves identification xml section dob_day
#
# Params: none 
# Returns: integer or undef 
#
sub dob_day {
  my $self = shift;

  if ( exists $self->identification()->{ 'DateOfBirth' }->{ 'Day' } && $self->identification()->{ 'DateOfBirth' }->{ 'Day' } =~ /\S/ ) {
    return $self->identification()->{ 'DateOfBirth' }->{ 'Day' };
  } else {
      return undef;
  }
}

# Method: site 
# Purpose: Getter only retrieves identification xml section site
#
# Params: none 
# Returns: integer or undef 
#
sub site {
  my $self = shift;

  if ( exists $self->identification()->{ 'Site' }->{ 'ID' } && $self->identification()->{ 'Site' }->{ 'ID' } =~ /\S/ ) {
    return $self->identification()->{ 'Site' }->{ 'ID' };
  } else {
      return undef;
  }
}

# Method: registration_time 
# Purpose: Getter only retrieves identification xml section RegistrationTime
#
# Params: none 
# Returns: string or undef 
#
sub registration_time {
  my $self = shift;

  if ( exists $self->visit()->{ 'RegistrationTime' } && $self->visit()->{ 'RegistrationTime' } =~ /\S/ ) {
    return $self->visit()->{ 'RegistrationTime' };
  } else {
      return undef;
  }
}

# Method: greet_time_ectas
# Purpose: Getter only retrieves RegistrationTime and substrings to 12 chars
#
# Params: none 
# Returns: string or undef 
#
sub greet_time_epoch {
  my $self = shift;

  if ( exists $self->visit()->{ 'RegistrationTime' } && $self->visit()->{ 'RegistrationTime' } =~ /\S/ ) {

    my $time = $self->visit()->{ 'RegistrationTime' };

    my ( $year, $month, $day, $hour, $min, $sec );

    if ( $time =~ /^\d{14}$/ ) {
      ( $year, $month, $day, $hour, $min, $sec ) = unpack( 'A4A2A2A2A2A2', $time );
    }
    else{
       return undef;
    }

    my $timezone = DateTime::TimeZone->new( name => 'local' )->name();
    my $date_obj = DateTime->new('year'=>$year,'month'=>$month,'day'=>$day,'hour'=>$hour,'minute'=>$min,'second'=>$sec,'time_zone'=>$timezone);

    my $epoch_time = $date_obj->epoch();

    return $epoch_time;

  } else {
      return undef;
  }

}

# Method: greet_time 
# Purpose: Getter only retrieves RegistrationTime => greet time returned in epoch time
#
# Params: none 
# Returns: string or undef 
#
sub greet_time {
  my $self = shift;

  if ( exists $self->visit()->{ 'RegistrationTime' } && $self->visit()->{ 'RegistrationTime' } =~ /\S/ ) {
    return substr( $self->visit()->{ 'RegistrationTime' }, 0 ,12 );
  } else {
      return undef;
  }

}

# Method: greet_time_display 
# Purpose: Getter only retrieves greet time
#
# Params: none 
# Returns: string or undef 
#
sub greet_time_display {
  my $self = shift;

  if ( exists $self->visit()->{ 'RegistrationTime' } && $self->visit()->{ 'RegistrationTime' } =~ /\S/ ) {

    my $formatted_time = IBEX::Time::date2str( $self->visit()->{ 'RegistrationTime' } ); 

    return $formatted_time;

  } else {
      return undef;
  }
}

# Method: account_number 
# Purpose: Getter only retrieves identification xml section AccountNumber 
#
# Params: none 
# Returns: string or undef 
#
sub account_number {
  my $self = shift;

  if ( exists $self->identification()->{ 'AccountNumber' } && $self->identification()->{ 'AccountNumber' } =~ /\S/ ) {
    return $self->identification()->{ 'AccountNumber' };
  } else {
      return undef;
  }
}

# Method: alt_visit_number 
# Purpose: Getter only retrieves visit xml section AltVisitNumber 
#
# Params: none 
# Returns: string or undef 
#
sub alt_visit_number {
  my $self = shift;

  if ( exists $self->visit()->{ 'AltVisitNumber' } && $self->visit()->{ 'AltVisitNumber' } =~ /\S/ ) {
    return $self->visit()->{ 'AltVisitNumber' };
  } else {
      return undef;
  }
}

# Method: religion 
# Purpose: Getter only retrieves identification xml section Religion 
#
# Params: none 
# Returns: string or undef 
#
sub religion {
  my $self = shift;

  if ( exists $self->identification()->{ 'Religion' } && $self->identification()->{ 'Religion' } =~ /\S/ ) {
    return $self->identification()->{ 'Religion' };
  } else {
      return undef;
  }
}

# Method: ssn 
# Purpose: Getter only retrieves identification xml section SocialSecurityNumber 
#
# Params: none 
# Returns: string or undef 
#
sub ssn {
  my $self = shift;

  if ( exists $self->identification()->{ 'SocialSecurityNumber' } && $self->identification()->{ 'SocialSecurityNumber' } =~ /\S/ ) {
    return $self->identification()->{ 'SocialSecurityNumber' };
  } else {
      return undef;
  }
}

# Method: medical_record_number 
# Purpose: Getter only retrieves identification xml section MedicalRecordNumber 
#
# Params: none 
# Returns: string or undef 
#
sub medical_record_number {
  my $self = shift;

  if ( exists $self->identification()->{ 'MedicalRecordNumber' } && $self->identification()->{ 'MedicalRecordNumber' } =~ /\S/ ) {
    return $self->identification()->{ 'MedicalRecordNumber' };
  } else {
      return undef;
  }
}


# Method: custom_insurance_id 
# Purpose: Getter only retrieves identification xml section CustomInsuranceId 
#
# Params: none 
# Returns: string or undef 
#
sub custom_insurance_id {
  my $self = shift;

  if ( exists $self->identification()->{ 'CustomInsuranceId' } && $self->identification()->{ 'CustomInsuranceId' } =~ /\S/ ) {
    return $self->identification()->{ 'CustomInsuranceId' };
  } else {
      return undef;
  }
}

# Method: gender 
# Purpose: Getter only retrieves identification xml section Gender 
#
# Params: none 
# Returns: string or undef 
#
sub gender {
  my $self = shift;

  if ( exists $self->identification()->{ 'Gender' } && $self->identification()->{ 'Gender' } =~ /\S/ ) {
    return $self->identification()->{ 'Gender' };
  } else {
      return undef;
  }
}

# Method: middle_name 
# Purpose: Getter only retrieves MiddleName from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub middle_name {
  my $self = shift;

  if ( exists $self->identification()->{ 'MiddleName' } && $self->identification()->{ 'MiddleName' } =~ /\S/ ) {
    return $self->identification()->{ 'MiddleName' };
  } else {
      return undef;
  }
}

# Method: age 
# Purpose: Getter only retrieves Age Value from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub age {
  my $self = shift;

  if ( exists $self->identification()->{ 'Age' }->{ 'Value' } && $self->identification()->{ 'Age' }->{ 'Value' } =~ /\S/ ) {
    return $self->identification()->{ 'Age' }->{ 'Value' };
  } else {
      return undef;
  }
}

# Method: age_units 
# Purpose: Getter only retrieves Age Units from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub age_units {
  my $self = shift;

  if ( exists $self->identification()->{ 'Age' }->{ 'Units' } && $self->identification()->{ 'Age' }->{ 'Units' } =~ /\S/ ) {
    return $self->identification()->{ 'Age' }->{ 'Units' };
  } else {
      return undef;
  }
}

# Method: races 
# Purpose: get or set race code data
#
# Params: hash of arrays of race(s)  
# Returns: hash ref
#
sub races {
  my ( $self, $races ) = @_;

  # get 'races'
  if( exists $self->{ 'races' } ){
   return  $self->{ 'races' };
  }

  my @codes;

  foreach my $race ( @{ $races->{ 'Race' } } ){

    if ( exists $race->{ 'Code' } && $race->{ 'Code' } =~ /\S/ ) {
      push( @codes, $race->{ 'Code' } );
    }
  }

  # set 'races'
  $self->{ 'races' } = \@codes;

  return $self;
}

# Method: suffix 
# Purpose: Getter only retrieves Suffix from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub suffix {
  my $self = shift;

  if ( exists $self->identification()->{ 'Suffix' } && $self->identification()->{ 'Suffix' } =~ /\S/ ) {
    return $self->identification()->{ 'Suffix' };
  } else {
      return undef;
  }
}

# Method: street_address 
# Purpose: Getter only retrieves StreetAddress from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub street_address {
  my $self = shift;

  if ( exists $self->identification()->{ 'StreetAddress' } && $self->identification()->{ 'StreetAddress' } =~ /\S/ ) {
    return $self->identification()->{ 'StreetAddress' };
  } else {
      return undef;
  }
}

# Method: street_address2 
# Purpose: Getter only retrieves StreetAddress2 from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub street_address2 {
  my $self = shift;

  if ( exists $self->identification()->{ 'StreetAddress2' } && $self->identification()->{ 'StreetAddress2' } =~ /\S/ ) {
    return $self->identification()->{ 'StreetAddress2' };
  } else {
      return undef;
  }
}

# Method: city 
# Purpose: Getter only retrieves City from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub city {
  my $self = shift;

  if ( exists $self->identification()->{ 'City' } && $self->identification()->{ 'City' } =~ /\S/ ) {
    return $self->identification()->{ 'City' };
  } else {
      return undef;
  }
}

# Method: state 
# Purpose: Getter only retrieves state from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub state {
  my $self = shift;

  if ( exists $self->identification()->{ 'State' } && $self->identification()->{ 'State' } =~ /\S/ ) {
    return $self->identification()->{ 'State' };
  } else {
      return undef;
  }
}

# Method: zipcode 
# Purpose: Getter only retrieves ZipCode from Identification xml section  
#
# Params: none 
# Returns: string or undef 
#
sub zip_code {
  my $self = shift;

  if ( exists $self->identification()->{ 'ZipCode' } && $self->identification()->{ 'ZipCode' } =~ /\S/ ) {
    return $self->identification()->{ 'ZipCode' };
  } else {
      return undef;
  }
}

# Method: marital_status 
# Purpose: Getter only retrieves identification xml section marital_status 
#
# Params: none 
# Returns: string or undef 
#
sub marital_status {
  my $self = shift;

  if ( exists $self->identification()->{ 'MaritalStatus' } && $self->identification()->{ 'MaritalStatus' } =~ /\S/ ) {
    return $self->identification()->{ 'MaritalStatus' };
  } else {
      return undef;
  }
}

# Method: ethnicity 
# Purpose: Getter only retrieves identification xml section ethnicity 
#
# Params: none 
# Returns: string or undef 
#
sub ethnicity {
  my $self = shift;

  if ( exists $self->identification()->{ 'Ethnicity' } && $self->identification()->{ 'Ethnicity' } =~ /\S/ ) {
    return $self->identification()->{ 'Ethnicity' };
  } else {
      return undef;
  }
}

# Method: height 
# Purpose: Getter only retrieves identification xml section height 
#
# Params: none 
# Returns: string or undef 
#
sub height {
  my $self = shift;

  if ( exists $self->identification()->{ 'Height' } && $self->identification()->{ 'Height' } =~ /\S/ ) {
    return $self->identification()->{ 'Height' };
  } else {
      return undef;
  }
}

# Method: weight 
# Purpose: Getter only retrieves identification xml section weight 
#
# Params: none 
# Returns: string or undef 
#
sub weight {
  my $self = shift;

  if ( exists $self->identification()->{ 'Weight' } && $self->identification()->{ 'Weight' } =~ /\S/ ) {
    return $self->identification()->{ 'Weight' };
  } else {
      return undef;
  }
}

# Method: weight_integer
# Purpose: Getter only retrieves identification xml section weight ( integer before decimal point )
#
# Params: none 
# Returns: string or undef 
#
sub weight_integer {
  my $self = shift;

  if ( exists $self->identification()->{ 'Weight' } && $self->identification()->{ 'Weight' } =~ /\S/ ) {

    my ( $integer, $decimal ) = split( /\./, $self->identification()->{ 'Weight' } );

    return $integer;

  } else {
      return undef;
  }
}

# Method: weight_decimal
# Purpose: Getter only retrieves identification xml section weight ( number after decimal point )

# Params: none 
# Returns: string or undef 
#
sub weight_decimal {
  my $self = shift;

  if ( exists $self->identification()->{ 'Weight' } && $self->identification()->{ 'Weight' } =~ /\S/ ) {

    my ( $integer, $decimal ) = split( /\./, $self->identification()->{ 'Weight' } );

    return $decimal;

  } else {
      return undef;
  }
}


# Method: work_phone 
# Purpose: Getter only retrieves identification xml section work_phone 
#
# Params: none 
# Returns: string or undef 
#
sub work_phone {
  my $self = shift;

  if ( exists $self->identification()->{ 'WorkPhone' } && $self->identification()->{ 'WorkPhone' } =~ /\S/ ) {
    return $self->identification()->{ 'WorkPhone' };
  } else {
      return undef;
  }
}

# Method: home_phone 
# Purpose: Getter only retrieves identification xml section home_phone 
#
# Params: none 
# Returns: string or undef 
#
sub home_phone {
  my $self = shift;

  if ( exists $self->identification()->{ 'HomePhone' } && $self->identification()->{ 'HomePhone' } =~ /\S/ ) {
    return $self->identification()->{ 'HomePhone' };
  } else {
      return undef;
  }
}

# Method: county 
# Purpose: Getter only retrieves identification xml section county 
#
# Params: none 
# Returns: string or undef 
#
sub county {
  my $self = shift;

  if ( exists $self->identification()->{ 'County' } && $self->identification()->{ 'County' } =~ /\S/ ) {
    return $self->identification()->{ 'County' };
  } else {
      return undef;
  }
}

# Method: country_code 
# Purpose: Getter only retrieves identification xml section country_code 
#
# Params: none 
# Returns: string or undef 
#
sub country_code {
  my $self = shift;

  if ( exists $self->identification()->{ 'CountryCode' } && $self->identification()->{ 'CountryCode' } =~ /\S/ ) {
    return $self->identification()->{ 'CountryCode' };
  } else {
      return undef;
  }
}

# Method: language 
# Purpose: Getter only retrieves identification xml section language 
#
# Params: none 
# Returns: string or undef 
#
sub language {
  my $self = shift;

  if ( exists $self->identification()->{ 'Language' } && $self->identification()->{ 'Language' } =~ /\S/ ) {
    return $self->identification()->{ 'Language' };
  } else {
      return undef;
  }
}

# Method: person_id 
# Purpose: Getter only retrieves identification xml section PersonIdentifier 
#
# Params: none 
# Returns: string or undef 
#
sub person_id {
  my $self = shift;

  if ( exists $self->identification()->{ 'PersonIdentifier' } && $self->identification()->{ 'PersonIdentifier' } =~ /\S/ ) {
    return $self->identification()->{ 'PersonIdentifier' };
  } else {
      return undef;
  }
}

# Method: insurance 
# Purpose: Getter/Setter that sets property insurance
#
# Params: none or property value
# Returns: array ref
#
sub insurance {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'Insurance' } = $value;
  } else {
      return $self->{ 'Insurance' };
  }
}

# Method: medications
# Purpose: Getter/Setter that sets property medications
#
# Params: none or property value
# Returns: array ref
#
sub medications {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'medications' } = $value;
  } else {
      return $self->{ 'medications' };
  }
}

# Method: merge
# Purpose: Getter/Setter that sets property merge
#
# Params: none or property value
# Returns: hash ref
#
sub merge {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'merge' } = $value;
  } else {
      return $self->{ 'merge' };
  }
}

# Method: nextofkin 
# Purpose: Getter/Setter that sets property nextofkin
#
# Params: none or property value
# Returns: hash ref
#
sub nextofkin {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'nextofkin' } = $value;
  } else {
      return $self->{ 'nextofkin' };
  }
}

# Method: problems 
# Purpose: Getter/Setter that sets property problems
#
# Params: none or property value
# Returns: hash ref
#
sub problems {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'problems' } = $value;
  } else {
      return $self->{ 'problems' };
  }
}

# Method: rawmessage 
# Purpose: Getter/Setter that sets property rawmessage
#
# Params: none or property value
# Returns: hash ref
#
sub rawmessage {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    # source is HL7 original message base64 encoded
    $self->{ 'rawmessage' } = decode_base64($value);
  } else {
      return $self->{ 'rawmessage' };
  }
}

# Method: visit 
# Purpose: Getter/Setter that sets property visit
#
# Params: none or property value
# Returns: hash ref
#
sub visit {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'visit' } = $value;
  } else {
      return $self->{ 'visit' };
  }
}

# Method: vitalsigns 
# Purpose: Getter/Setter that sets property vitalsigns
#
# Params: none or property value
# Returns: hash ref
#
sub vitalsigns {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'vitalsigns' } = $value;
  } else {
      return $self->{ 'vitalsigns' };
  }
}


## custom code properties ##

# Method: anycode1 
# Purpose: Getter only that returns property anycode1 value 
#
# Params: none 
# Returns: string 
#
sub anycode1 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode1' } && defined $self->customcodes()->{ 'anycode1' } ){
    $value = $self->customcodes()->{ 'anycode1' };
  }

  return $value;
}

# Method: anycode2 
# Purpose: Getter only that returns property anycode2 value 
#
# Params: none 
# Returns: string 
#
sub anycode2 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode2' } && defined $self->customcodes()->{ 'anycode2' } ){
    $value = $self->customcodes()->{ 'anycode2' };
  }

  return $value;
}

# Method: anycode3 
# Purpose: Getter only that returns property anycode3 value 
#
# Params: none 
# Returns: string 
#
sub anycode3 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode3' } && defined $self->customcodes()->{ 'anycode3' } ){
    $value = $self->customcodes()->{ 'anycode3' };
  }

  return $value;
}

# Method: anycode4 
# Purpose: Getter only that returns property anycode4 value 
#
# Params: none 
# Returns: string 
#
sub anycode4 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode4' } && defined $self->customcodes()->{ 'anycode4' } ){
    $value = $self->customcodes()->{ 'anycode4' };
  }

  return $value;
}

# Method: anycode5 
# Purpose: Getter only that returns property anycode5 value 
#
# Params: none 
# Returns: string 
#
sub anycode5 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode5' } && defined $self->customcodes()->{ 'anycode5' } ){
    $value = $self->customcodes()->{ 'anycode5' };
  }

  return $value;
}

# Method: anycode6 
# Purpose: Getter only that returns property anycode6 value 
#
# Params: none 
# Returns: string 
#
sub anycode6 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode6' } && defined $self->customcodes()->{ 'anycode6' } ){
    $value = $self->customcodes()->{ 'anycode6' };
  }

  return $value;
}

# Method: anycode7 
# Purpose: Getter only that returns property anycode7 value 
#
# Params: none 
# Returns: string 
#
sub anycode7 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode7' } && defined $self->customcodes()->{ 'anycode7' } ){
    $value = $self->customcodes()->{ 'anycode7' };
  }

  return $value;
}

# Method: anycode8 
# Purpose: Getter only that returns property anycode8 value 
#
# Params: none 
# Returns: string 
#
sub anycode8 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode8' } && defined $self->customcodes()->{ 'anycode8' } ){
    $value = $self->customcodes()->{ 'anycode8' };
  }

  return $value;
}

# Method: anycode9 
# Purpose: Getter only that returns property anycode9 value 
#
# Params: none 
# Returns: string 
#
sub anycode9 {
  my ( $self ) = @_;
 
  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode9' } && defined $self->customcodes()->{ 'anycode9' } ){
    $value = $self->customcodes()->{ 'anycode9' };
  }

  return $value;
}

# Method: anycode10 
# Purpose: Getter only that returns property anycode10 value 
#
# Params: none 
# Returns: string 
#
sub anycode10 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode10' } && defined $self->customcodes()->{ 'anycode10' } ){
    $value = $self->customcodes()->{ 'anycode10' };
  }

  return $value;
}

# Method: anycode11 
# Purpose: Getter only that returns property anycode11 value 
#
# Params: none 
# Returns: string 
#
sub anycode11 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode11' } && defined $self->customcodes()->{ 'anycode11' } ){
    $value = $self->customcodes()->{ 'anycode11' };
  }

  return $value;
}

# Method: anycode12 
# Purpose: Getter only that returns property anycode12 value 
#
# Params: none 
# Returns: string 
#
sub anycode12 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode12' } && defined $self->customcodes()->{ 'anycode12' } ){
    $value = $self->customcodes()->{ 'anycode12' };
  }

  return $value;
}

# Method: anycode13 
# Purpose: Getter only that returns property anycode13 value 
#
# Params: none 
# Returns: string 
#
sub anycode13 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode13' } && defined $self->customcodes()->{ 'anycode13' } ){
    $value = $self->customcodes()->{ 'anycode13' };
  }

  return $value;
}

# Method: anycode14 
# Purpose: Getter only that returns property anycode14 value 
#
# Params: none 
# Returns: string 
#
sub anycode14 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode14' } && defined $self->customcodes()->{ 'anycode14' } ){
    $value = $self->customcodes()->{ 'anycode14' };
  }

  return $value;
}

# Method: anycode15 
# Purpose: Getter only that returns property anycode15 value 
#
# Params: none 
# Returns: string 
#
sub anycode15 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode15' } && defined $self->customcodes()->{ 'anycode15' } ){
    $value = $self->customcodes()->{ 'anycode15' };
  }

  return $value;
}

# Method: anycode16 
# Purpose: Getter only that returns property anycode16 value 
#
# Params: none 
# Returns: string 
#
sub anycode16 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode16' } && defined $self->customcodes()->{ 'anycode16' } ){
    $value = $self->customcodes()->{ 'anycode16' };
  }

  return $value;
}

# Method: anycode17 
# Purpose: Getter only that returns property anycode17 value 
#
# Params: none 
# Returns: string 
#
sub anycode17 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode17' } && defined $self->customcodes()->{ 'anycode17' } ){
    $value = $self->customcodes()->{ 'anycode17' };
  }

  return $value;
}

# Method: anycode18 
# Purpose: Getter only that returns property anycode18 value 
#
# Params: none 
# Returns: string 
#
sub anycode18 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode18' } && defined $self->customcodes()->{ 'anycode18' } ){
    $value = $self->customcodes()->{ 'anycode18' };
  }

  return $value;
}

# Method: anycode19 
# Purpose: Getter only that returns property anycode19 value 
#
# Params: none 
# Returns: string 
#
sub anycode19 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode19' } && defined $self->customcodes()->{ 'anycode19' } ){
    $value = $self->customcodes()->{ 'anycode19' };
  }

  return $value;
}

# Method: anycode20 
# Purpose: Getter only that returns property anycode20 value 
#
# Params: none 
# Returns: string 
#
sub anycode20 {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'anycode20' } && defined $self->customcodes()->{ 'anycode20' } ){
    $value = $self->customcodes()->{ 'anycode20' };
  }

  return $value;
}

# Method: anotes 
# Purpose: Getter only that returns property anotes value 
#
# Params: none 
# Returns: string 
#
sub anotes {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'Anotes' } && defined $self->customcodes()->{ 'Anotes' } ){
    $value = $self->customcodes()->{ 'Anotes' };
  }

  return $value;
}

# Method: transcode 
# Purpose: Getter only that returns property transcode value 
#
# Params: none 
# Returns: string 
#
sub transcode {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'TransCode' } && defined $self->customcodes()->{ 'TransCode' } ){
    $value = $self->customcodes()->{ 'TransCode' };
  }

  return $value;
}

#  Method: withdraw 
# Purpose: Getter only that returns property withdraw value 
#
#  Params: none 
# Returns: string 
#
sub withdraw {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'WithDraw' } && defined $self->customcodes()->{ 'WithDraw' } ){
    $value = $self->customcodes()->{ 'WithDraw' };
  }

  return $value;
}

## guaranteer properties ##

#  Method: guarantor_name 
# Purpose: Getter only that returns property guarantor_name value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_name {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'Name' } && defined $self->customcodes()->{ 'Name' } ){
    $value = $self->customcodes()->{ 'Name' };
  }

  return $value;
}

#  Method: guarantor_address 
# Purpose: Getter only that returns property guarantor_address value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_address {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'Address' } && defined $self->customcodes()->{ 'Address' } ){
    $value = $self->customcodes()->{ 'Address' };
  }

  return $value;
}

#  Method: guarantor_homephone 
# Purpose: Getter only that returns property guarantor_homephone value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_homephone {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'HomePhone' } && defined $self->customcodes()->{ 'HomePhone' } ){
    $value = $self->customcodes()->{ 'HomePhone' };
  }

  return $value;
}

#  Method: guarantor_ssn 
# Purpose: Getter only that returns property guarantor_ssn value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_ssn {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'SSN' } && defined $self->customcodes()->{ 'SSN' } ){
    $value = $self->customcodes()->{ 'SSN' };
  }

  return $value;
}

#  Method: guarantor_employer 
# Purpose: Getter only that returns property guarantor_employer value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_employer {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'Employer' } && defined $self->customcodes()->{ 'Employer' } ){
    $value = $self->customcodes()->{ 'Employer' };
  }

  return $value;
}

#  Method: guarantor_employeraddress 
# Purpose: Getter only that returns property guarantor_employeraddress value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_employeraddress {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'EmployerAddress' } && defined $self->customcodes()->{ 'EmployerAddress' } ){
    $value = $self->customcodes()->{ 'EmployerAddress' };
  }

  return $value;
}

#  Method: guarantor_employerphone 
# Purpose: Getter only that returns property guarantor_employerphone value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_employerphone {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'EmployerPhone' } && defined $self->customcodes()->{ 'EmployerPhone' } ){
    $value = $self->customcodes()->{ 'EmployerPhone' };
  }

  return $value;
}

#  Method: guarantor_relation 
# Purpose: Getter only that returns property guarantor_relation value 
#
#  Params: none 
# Returns: string 
#
sub guarantor_relation {
  my ( $self ) = @_;

  my $value = '';

  if ( defined $self->customcodes() && exists $self->customcodes()->{ 'Relation' } && defined $self->customcodes()->{ 'Relation' } ){
    $value = $self->customcodes()->{ 'Relation' };
  }

  return $value;
}

## insurance properties ##

#  Method: insurance_planid 
# Purpose: Getter only that returns property insurance_planid value 
#
#  Params: none 
# Returns: string 
#
sub insurance_planid {
  my ( $self ) = @_;
  if ( defined $self->insurance() && exists $self->insurance()->{ 'PlanId' } && $self->insurance()->{ 'PlanId' } =~ /\S/ ) {
    return $self->insurance()->{ 'PlanId' };
  } else {
      return undef;
  }
}

#  Method: insurance_companyname 
# Purpose: Getter only that returns property insurance_companyname value 
#
#  Params: none 
# Returns: string 
#
sub insurance_companyname {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'CompanyName' } && $self->insurance()->{ 'CompanyName' } =~ /\S/ ) {
    return $self->insurance()->{ 'CompanyName' };
  } else {
      return undef;
  }
}

#  Method: insurance_companyaddress 
# Purpose: Getter only that returns property insurance_companyaddress value 
#
#  Params: none 
# Returns: string 
#
sub insurance_companyaddress {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'CompanyAddress' } && $self->insurance()->{ 'CompanyAddress' } =~ /\S/ ) {
    return $self->insurance()->{ 'CompanyAddress' };
  } else {
      return undef;
  }
}

#  Method: insurance_companyphone 
# Purpose: Getter only that returns property insurance_companyphone value 
#
#  Params: none 
# Returns: string 
#
sub insurance_companyphone {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'CompanyPhone' } && $self->insurance()->{ 'CompanyPhone' } =~ /\S/ ) {
    return $self->insurance()->{ 'CompanyPhone' };
  } else {
      return undef;
  }
}

#  Method: insurance_groupnumber 
# Purpose: Getter only that returns property insurance_groupnumber value 
#
#  Params: none 
# Returns: string 
#
sub insurance_groupnumber {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'GroupNumber' } && $self->insurance()->{ 'GroupNumber' } =~ /\S/ ) {
    return $self->insurance()->{ 'GroupNumber' };
  } else {
      return undef;
  }
}

#  Method: insurance_planeffective 
# Purpose: Getter only that returns property insurance_planeffective value 
#
#  Params: none 
# Returns: string 
#
sub insurance_planeffective {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'PlanEffective' } && $self->insurance()->{ 'PlanEffective' } =~ /\S/ ) {
    return $self->insurance()->{ 'PlanEffective' };
  } else {
      return undef;
  }
}

#  Method: insurance_planexpiration 
# Purpose: Getter only that returns property insurance_planexpiration value 
#
#  Params: none 
# Returns: string 
#
sub insurance_planexpiration {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'PlanExpiration' } && $self->insurance()->{ 'PlanExpiration' } =~ /\S/ ) {
    return $self->insurance()->{ 'PlanExpiration' };
  } else {
      return undef;
  }
}

#  Method: insurance_authorization 
# Purpose: Getter only that returns property insurance_authorization value 
#
#  Params: none 
# Returns: string 
#
sub insurance_authorization {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'Authorization' } && $self->insurance()->{ 'Authorization' } =~ /\S/ ) {
    return $self->insurance()->{ 'Authorization' };
  } else {
      return undef;
  }
}

#  Method: insurance_name 
# Purpose: Getter only that returns property insurance_name value 
#
#  Params: none 
# Returns: string 
#
sub insurance_name {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'Name' } && $self->insurance()->{ 'Name' } =~ /\S/ ) {
    return $self->insurance()->{ 'Name' };
  } else {
      return undef;
  }
}

#  Method: insurance_policynumber 
# Purpose: Getter only that returns property insurance_policynumber value 
#
#  Params: none 
# Returns: string 
#
sub insurance_policynumber {
  my ( $self ) = @_;

  if (  defined $self->insurance() && $self->insurance()->{ 'PolicyNumber' } && $self->insurance()->{ 'PolicyNumber' } =~ /\S/ ) {
    return $self->insurance()->{ 'PolicyNumber' };
  } else {
      return undef;
  }
}

#  Method: insurance_relation 
# Purpose: Getter only that returns property insurance_relation value 
#
#  Params: none 
# Returns: string 
#
sub insurance_relation {
  my ( $self ) = @_;

  if ( defined $self->insurance() && exists $self->insurance()->{ 'Relation' } && $self->insurance()->{ 'Relation' } =~ /\S/ ) {
    return $self->insurance()->{ 'Relation' };
  } else {
      return undef;
  }
}

#  Method: merge_medicalrecord 
# Purpose: Getter only that returns property merge_medicalrecord value 
#
#  Params: none 
# Returns: string 
#
sub merge_medicalrecord {
  my ( $self ) = @_;

  if ( defined $self->merge() && exists $self->merge()->{ 'MergeMedicalRecord' } && $self->merge()->{ 'MergeMedicalRecord' } =~ /\S/ ) {
    return $self->merge()->{ 'MergeMedicalRecord' };
  } else {
      return undef;
  }
}

#  Method: merge_accountnumber 
# Purpose: Getter only that returns property merge_accountnumber value 
#
#  Params: none 
# Returns: string 
#
sub merge_accountnumber {
  my ( $self ) = @_;

  if ( defined $self->merge() && exists $self->merge()->{ 'MergeAccountNumber' } && $self->merge()->{ 'MergeAccountNumber' } =~ /\S/ ) {
    return $self->merge()->{ 'MergeAccountNumber' };
  } else {
      return undef;
  }
}

## message properties ##

#  Method: message_facility 
# Purpose: Getter only that returns property message_facility value 
#
#  Params: none 
# Returns: string 
#
sub message_facility {
  my ( $self ) = @_;

  if ( defined $self->message() && exists $self->message()->{ 'Facility' } && $self->message()->{ 'Facility' } =~ /\S/ ) {
    return $self->message()->{ 'Facility' };
  } else {
      return undef;
  }
}

#  Method: message_source 
# Purpose: Getter only that returns property message_source value 
#
#  Params: none 
# Returns: string 
#
sub message_source {
  my ( $self ) = @_;

  if ( defined $self->message() && exists $self->message()->{ 'Source' } && $self->message()->{ 'Source' } =~ /\S/ ) {
    return $self->message()->{ 'Source' };
  } else {
      return undef;
  }
}

#  Method: message_versionid 
# Purpose: Getter only that returns property message_versionid value 
#
#  Params: none 
# Returns: string 
#
sub message_versionid {
  my ( $self ) = @_;

  if ( defined $self->message() && exists $self->message()->{ 'VersionId' } && $self->message()->{ 'VersionId' } =~ /\S/ ) {
    return $self->message()->{ 'VersionId' };
  } else {
      return undef;
  }
}

#  Method: message_controlid 
# Purpose: Getter only that returns property message_controlid value 
#
#  Params: none 
# Returns: string 
#
sub message_controlid {
  my ( $self ) = @_;

  if ( defined $self->message() && exists $self->message()->{ 'ControlId' } && $self->message()->{ 'ControlId' } =~ /\S/ ) {
    return $self->message()->{ 'ControlId' };
  } else {
      return undef;
  }
}

#  Method: message_timestamp 
# Purpose: Getter only that returns property message_timestamp value 
#
#  Params: none 
# Returns: string 
#
sub message_timestamp {
  my ( $self ) = @_;

  if ( defined $self->message() && exists $self->message()->{ 'TimeStamp' } && $self->message()->{ 'TimeStamp' } =~ /\S/ ) {
    return $self->message()->{ 'TimeStamp' };
  } else {
      return undef;
  }
}

#  Method: message_type 
# Purpose: Getter only that returns property message_type value 
#
#  Params: none 
# Returns: string 
#
sub message_type {
  my ( $self ) = @_;

  if ( defined $self->message() && exists $self->message()->{ 'Type' } && $self->message()->{ 'Type' } =~ /\S/ ) {
    return $self->message()->{ 'Type' };
  } else {
      return undef;
  }
}

## patient visit properties ##

#  Method: admitarea 
# Purpose: Getter only that returns property admitarea value 
#
#  Params: none 
# Returns: string 
#
sub admit_area {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmitArea' } && $self->visit()->{ 'AdmitArea' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmitArea' };
  } else {
      return undef;
  }
}

#  Method: ectas_dept 
# Purpose: return the ectas department hardcoded to 'ED' 
#
#  Params: none 
# Returns: hardcoded string 'ED' 
#
sub ectas_dept {

  return 'ED';
}

#  Method: admit_code 
# Purpose: Getter only that returns property admit_code value 
#
#  Params: none 
# Returns: string 
#
sub admit_code {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmitCode' } && $self->visit()->{ 'AdmitCode' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmitCode' };
  } else {
      return undef;
  }
}

#  Method: admit_room 
# Purpose: Getter only that returns property admit_room value 
#
#  Params: none 
# Returns: string 
#
sub admit_room {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmitRoom' } && $self->visit()->{ 'AdmitRoom' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmitRoom' };
  } else {
      return undef;
  }
}

#  Method: admitting_doctor_idnumber 
# Purpose: Getter only that returns property admitting_doctor_idnumber value 
#
#  Params: none 
# Returns: string 
#
sub admitting_doctor_idnumber {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmittingDoctor' }->{ 'IDNumber' } && $self->visit()->{ 'AdmittingDoctor' }->{ 'IDNumber' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmittingDoctor' }->{ 'IDNumber' };
  } else {
      return undef;
  }
}

#  Method: admitting_doctor_familyname 
# Purpose: Getter only that returns property admitting_doctor_familyname value 
#
#  Params: none 
# Returns: string 
#
sub admitting_doctor_familyname {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmittingDoctor' }->{ 'FamilyName' } && $self->visit()->{ 'AdmittingDoctor' }->{ 'FamilyName' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmittingDoctor' }->{ 'FamilyName' };
  } else {
      return undef;
  }
}

#  Method: admitting_doctor_givenname 
# Purpose: Getter only that returns property admitting_doctor_givenname value 
#
#  Params: none 
# Returns: string 
#
sub admitting_doctor_givenname {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmittingDoctor' }->{ 'GivenName' } && $self->visit()->{ 'AdmittingDoctor' }->{ 'GivenName' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmittingDoctor' }->{ 'GivenName' };
  } else {
      return undef;
  }
}

#  Method: admitting_doctor_prefix 
# Purpose: Getter only that returns property admitting_doctor_prefix value 
#
#  Params: none 
# Returns: string 
#
sub admitting_doctor_prefix {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmittingDoctor' }->{ 'Prefix' } && $self->visit()->{ 'AdmittingDoctor' }->{ 'Prefix' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmittingDoctor' }->{ 'Prefix' };
  } else {
      return undef;
  }
}

#  Method: admitting_doctor_suffix 
# Purpose: Getter only that returns property admitting_doctor_suffix value 
#
#  Params: none 
# Returns: string 
#
sub admitting_doctor_suffix {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AdmittingDoctor' }->{ 'Suffix' } && $self->visit()->{ 'AdmittingDoctor' }->{ 'Suffix' } =~ /\S/ ) {
    return $self->visit()->{ 'AdmittingDoctor' }->{ 'Suffix' };
  } else {
      return undef;
  }
}

#  Method: attending_doctor_idnumber 
# Purpose: Getter only that returns property attending_doctor_idnumber value 
#
#  Params: none 
# Returns: string 
#
sub attending_doctor_idnumber {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AttendingDoctor' }->{ 'IDNumber' } && $self->visit()->{ 'AttendingDoctor' }->{ 'IDNumber' } =~ /\S/ ) {
    return $self->visit()->{ 'AttendingDoctor' }->{ 'IDNumber' };
  } else {
      return undef;
  }
}

#  Method: attending_doctor_familyname 
# Purpose: Getter only that returns property attending_doctor_familyname value 
#
#  Params: none 
# Returns: string 
#
sub attending_doctor_familyname {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AttendingDoctor' }->{ 'FamilyName' } && $self->visit()->{ 'AttendingDoctor' }->{ 'FamilyName' } =~ /\S/ ) {
    return $self->visit()->{ 'AttendingDoctor' }->{ 'FamilyName' };
  } else {
      return undef;
  }
}

#  Method: attending_doctor_givenname 
# Purpose: Getter only that returns property attending_doctor_givenname value 
#
#  Params: none 
# Returns: string 
#
sub attending_doctor_givenname {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AttendingDoctor' }->{ 'GivenName' } && $self->visit()->{ 'AttendingDoctor' }->{ 'GivenName' } =~ /\S/ ) {
    return $self->visit()->{ 'AttendingDoctor' }->{ 'GivenName' };
  } else {
      return undef;
  }
}

#  Method: attending_doctor_prefix 
# Purpose: Getter only that returns property attending_doctor_prefix value 
#
#  Params: none 
# Returns: string 
#
sub attending_doctor_prefix {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AttendingDoctor' }->{ 'Prefix' } && $self->visit()->{ 'AttendingDoctor' }->{ 'Prefix' } =~ /\S/ ) {
    return $self->visit()->{ 'AttendingDoctor' }->{ 'Prefix' };
  } else {
      return undef;
  }
}

#  Method: attending_doctor_suffix 
# Purpose: Getter only that returns property attending_doctor_suffix value 
#
#  Params: none 
# Returns: string 
#
sub attending_doctor_suffix {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'AttendingDoctor' }->{ 'Suffix' } && $self->visit()->{ 'AttendingDoctor' }->{ 'Suffix' } =~ /\S/ ) {
    return $self->visit()->{ 'AttendingDoctor' }->{ 'Suffix' };
  } else {
      return undef;
  }
}

#  Method: referring_doctor_idnumber 
# Purpose: Getter only that returns property referring_doctor_idnumber value 
#
#  Params: none 
# Returns: string 
#
sub referring_doctor_idnumber {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'ReferringDoctor' }->{ 'IDNumber' } && $self->visit()->{ 'ReferringDoctor' }->{ 'IDNumber' } =~ /\S/ ) {
    return $self->visit()->{ 'ReferringDoctor' }->{ 'IDNumber' };
  } else {
      return undef;
  }
}

#  Method: referring_doctor_familyname 
# Purpose: Getter only that returns property referring_doctor_familyname value 
#
#  Params: none 
# Returns: string 
#
sub referring_doctor_familyname {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'ReferringDoctor' }->{ 'FamilyName' } && $self->visit()->{ 'ReferringDoctor' }->{ 'FamilyName' } =~ /\S/ ) {
    return $self->visit()->{ 'ReferringDoctor' }->{ 'FamilyName' };
  } else {
      return undef;
  }
}

#  Method: referring_doctor_givenname 
# Purpose: Getter only that returns property referring_doctor_givenname value 
#
#  Params: none 
# Returns: string 
#
sub referring_doctor_givenname {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'ReferringDoctor' }->{ 'GivenName' } && $self->visit()->{ 'ReferringDoctor' }->{ 'GivenName' } =~ /\S/ ) {
    return $self->visit()->{ 'ReferringDoctor' }->{ 'GivenName' };
  } else {
      return undef;
  }
}

#  Method: referring_doctor_prefix 
# Purpose: Getter only that returns property referring_doctor_prefix value 
#
#  Params: none 
# Returns: string 
#
sub referring_doctor_prefix {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'ReferringDoctor' }->{ 'Prefix' } && $self->visit()->{ 'ReferringDoctor' }->{ 'Prefix' } =~ /\S/ ) {
    return $self->visit()->{ 'ReferringDoctor' }->{ 'Prefix' };
  } else {
      return undef;
  }
}

#  Method: referring_doctor_suffix 
# Purpose: Getter only that returns property referring_doctor_suffix value 
#
#  Params: none 
# Returns: string 
#
sub referring_doctor_suffix {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'ReferringDoctor' }->{ 'Suffix' } && $self->visit()->{ 'ReferringDoctor' }->{ 'Suffix' } =~ /\S/ ) {
    return $self->visit()->{ 'ReferringDoctor' }->{ 'Suffix' };
  } else {
      return undef;
  }
}

#  Method: class 
# Purpose: Getter only that returns property class value 
#
#  Params: none 
# Returns: string 
#
sub class {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'Class' } && $self->visit()->{ 'Class' } =~ /\S/ ) {
    return $self->visit()->{ 'Class' };
  } else {
      return undef;
  }
}

#  Method: complaint 
# Purpose: Getter only that returns property complaint value 
#
#  Params: none 
# Returns: string 
#
sub complaint {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'Complaint' } && $self->visit()->{ 'Complaint' } =~ /\S/ ) {
    return $self->visit()->{ 'Complaint' };
  } else {
      return undef;
  }
}

#  Method: unit 
# Purpose: Getter only that returns property unit value 
#
#  Params: none 
# Returns: string 
#
sub unit {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'Unit' } && $self->visit()->{ 'Unit' } =~ /\S/ ) {
    return $self->visit()->{ 'Unit' };
  } else {
      return undef;
  }
}

#  Method: pay_code 
# Purpose: Getter only that returns property pay_code value 
#
#  Params: none 
# Returns: string 
#
sub pay_code {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'Paycode' } && $self->visit()->{ 'Paycode' } =~ /\S/ ) {
    return $self->visit()->{ 'Paycode' };
  } else {
      return undef;
  }
}


#  Method: urgency 
# Purpose: Getter only that returns property urgency value 
#
#  Params: none 
# Returns: string 
#
sub urgency {
  my ( $self ) = @_;

  if ( defined $self->visit() && exists $self->visit()->{ 'Urgency' } && $self->visit()->{ 'Urgency' } =~ /\S/ ) {
    return $self->visit()->{ 'Urgency' };
  } else {
      return undef;
  }
}


#  Method: transport 
# Purpose: Getter only that returns property transport value 
#
#  Params: none 
# Returns: string 
#
sub transport {
  my ( $self ) = @_;

    if ( defined $self->visit() && exists $self->visit()->{ 'Transport' } && $self->visit()->{ 'Transport' } =~ /\S/ ) {
    return $self->visit()->{ 'Transport' };
  } else {
      return undef;
  }
}

## Method:  _reset
## Purpose: Resets the errors array and any properties
##          that would be populated as part of a
##          call to TransferTool::Config::Parse()
## Params:  none
## Returns: none
##
sub _reset {
  my $self = shift;

  # Reset errors array
  $self->_reset_errors();

  foreach my $property ( @{ RESET_PROPERTIES() } ) {
    delete $self->{ $property };
  }

}

1;



