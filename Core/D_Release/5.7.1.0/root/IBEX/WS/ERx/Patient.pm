use strict;

## Package: IBEX::WS::ERx::Patient
##
## Purpose: Used for Patient tags for DrFirst calls
##
## Methods: get_dob
##          get_gender
##          _init
##
## Tests:
package IBEX::WS::ERx::Patient;

use base 'IBEX::WS::ERx';
use IBEX::Patient;

use constant {
  MAIN_TAG => 'Patient',

  DATA_MAPPING => {
    'FirstName' => {'field' => 'fname'},
    'MiddleName' => {'field' => 'mname'},
    'LastName' => {'field' => 'lname'},
    'Suffix' => {'field' => 'suffix'},
    'DOB' => {'function' => \&get_dob},
    'Sex' => {'function' => \&get_gender},
    'SSN' => {'field' => 'ssn'},
    'Address1' => {'function' => sub { my $self = shift; $self->get_address('addr1') }},
    'Address2' => {'function' => sub { my $self = shift; $self->get_address('addr2') }},
    'City' => {'function' => sub { my $self = shift; $self->get_address('city') }},
    'State' => {'function' => sub { my $self = shift; $self->get_address('state') }},
    'Zip' => {'field' => 'zip'},
    'HomePhone' => {'function' => sub { my $self = shift; $self->get_phone($self->data('phone') || $self->data('h_phone')); }},
    'WorkPhone' => {'function' => sub { my $self = shift; $self->get_phone($self->data('w_phone')); }},
    'Weight' => {'function' => sub { my $self = shift; abs($self->data('weight')); }},
    'Height' => {'field' => 'height'},
    'HeightUnit' => {'function' => sub { 'cm' }},
    'RcopiaID' => {'field' => 'rcopia'},
  },

  # DrFirst gender codes, not necessarily the same as those used in PulseCheck
  FEMALE  => 'F',
  MALE    => 'M',
  UNKNOWN => 'U',

  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'patient' => 'IBEX::Patient'}, ## an IBEX::Patient object or parameters suitable for IBEX::Patient->new
  ],
};

## Method: get_address
##
## Purpose: Get the address for the patient, assuming address data
##
## Parameters: None
##
## Returns: The address field
sub get_address {
  my $self = shift;
  my $field = shift;

  return $self->data('addr1') && $self->data('city') && $self->data('state') ? $self->data($field) : '';
}


## Method: get_dob
##
## Purpose: Get the DOB for the patient, in a specific format
##
## Parameters: None
##
## Returns: The DOB, in mm/dd/yyyy format
##
## Note: This format is specifically needed by DrFirst
sub get_dob {
  my $self = shift;

  my ($y, $m, $d) = unpack('A4A2A2', $self->data('dob'));
  return join '/', $m, $d, $y;
}

## Method: get_gender
##
## Purpose: Get the gender for the patient, which has to be 'M', 'F', or 'U'
##
## Parameters: None
##
## Returns: The gender needed for DrFirst
sub get_gender {
  my $self = shift;

  my $gender = $self->data('gender');

  return unless $gender;

  my $drfirst_gender = UNKNOWN();
  if ($self->data('patient')->is_female()) {
    $drfirst_gender = FEMALE();
  } elsif ($self->data('patient')->is_male()) {
    $drfirst_gender = MALE();
  }

  return $drfirst_gender;
}

## Method: get_phone
##
## Purpose: Get the phone number for the patient, modified to split up into a phone number and extension
##
## Parameters: None
##
## Returns: The patient's phone number
##
## Notes: This assumes you only have one extension listed
sub get_phone {
  my $self = shift;
  my $phone = shift;

  ## Get rid of extensions (allow digits, (, ), -, and space)
  if ($phone =~ m/[^\d\(\)\-\s]/g) {
    $phone = substr($phone, 0, pos($phone) - 1);
  }

  return $phone;
}

## Method: _init
##
## Purpose: Initialize the object and set the patient fields for easy access
##
## Parameters: 0: parameters for the object
##
## Returns: None
sub _init {
  my $self = shift;
  my $params = shift;

  $self->SUPER::_init($params);
  $self->dataset($self->data('patient')->get_all_fields());

  return;
}

1;
