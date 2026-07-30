use strict;

## Package: IBEX::WS::ERx::SearchPharmacy
##
## Purpose: Create the tags to do a pharmacy search in DrFirst
##
## Methods: get_all_day
##          get_long_term
##          get_mail_order
##          get_specialty
##          _convert_checkbox
##
## Tests:
package IBEX::WS::ERx::SearchPharmacy;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Search',

  DATA_MAPPING => {
    'Name' => {'field' => 'name'},
    'Is24Hour' => {'function' => \&get_all_day},
    'LongTermCare' => {'function' => \&get_long_term},
    'Specialty' => {'function' => \&get_specialty},
    'MailOrder' => {'function' => \&get_mail_order},
    'Retail' => {'function' => \&get_retail },
    'Address' => {'field' => 'address'},
    'City' => {'field' => 'city'},
    'State' => {'field' => 'state'},
    'Zip' => {'field' => 'zip'},
    'Phone' => {'field' => 'phone'},
    'RcopiaID' => {'field' => 'rcopia'},
    'MaxResults' => {'field' => 'max_results', 'default' => 50},
  },

  PARAMS => [
    'name',
    'address',
    'city',
    'state',
    'zip',
    'phone',
    'rcopia',
    'max_results',
    'all_day',
    'mail_order',
    'specialty',
    'long_term',
  ],
};

## Method: get_all_day
##
## Purpose: Get the value for the Is24Hour tag
##
## Parameters: None
##
## Returns: The converted checkbox value of the all_day input
sub get_all_day {
  my $self = shift;
  return $self->_convert_checkbox('all_day');
}

## Method: get_long_term
##
## Purpose: Get the value for the LongTermCare tag
##
## Parameters: None
##
## Returns: The converted checkbox value of the long_term input
sub get_long_term {
  my $self = shift;
  return $self->_convert_checkbox('long_term');
}

## Method: get_mail_order
##
## Purpose: Get the value for the MailOrder tag
##
## Parameters: None
##
## Returns: The converted checkbox value of the mail_order input
sub get_mail_order {
  my $self = shift;
  return $self->_convert_checkbox('mail_order');
}

## Method: get_retail
##
## Purpose: Get the value for the Retail tag
##
## Parameters: None
##
## Returns: The converted checkbox value of the retail input
sub get_retail {
  my $self = shift;
  # Retail should be set to the opposite of mail order
  return ($self->_convert_checkbox('mail_order') eq IBEX::WS::ERx::YES()) ? '' : IBEX::WS::ERx::YES();
}

## Method: get_specialty
##
## Purpose: Get the value for the Specialty tag
##
## Parameters: None
##
## Returns: The converted checkbox value of the specialty input
sub get_specialty {
  my $self = shift;
  return $self->_convert_checkbox('specialty');
}

## Method: _convert_checkbox
##
## Purpose: Convert checkbox responses to 'y' or 'n' for DrFirst
##
## Parameters: The checkbox paramter that should be converted
##
## Returns: IBEX::WS::ERx::YES() or an empty string, depending on the checkbox state
sub _convert_checkbox {
  my $self = shift;
  my $field = shift;

  return $self->data($field) ? IBEX::WS::ERx::YES() : '';
}

1;