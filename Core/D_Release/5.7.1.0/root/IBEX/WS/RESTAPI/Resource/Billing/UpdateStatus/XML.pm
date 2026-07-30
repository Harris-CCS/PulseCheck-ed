use strict;

## Package: IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML
##
## Purpose: 
##
## Methods: new
##          errors
##          is_blank
##          new
##          parse
##          raw
##          status_elements
##          successful_updates
##          unsuccessful_updates
##          update
##          _add_error
##          _add_successful_updates
##          _add_unsuccessful_updates
##          _is_valid_status_element
##          _reset
##          _reset_errors
package IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML;

use IBEX::WS::RESTAPI::Constants qw(:all);

use XML::Simple;

use constant {
    ERROR_INVALID_XML => 'Incoming XML is not valid: %s',
    ERROR_MISSING_XML => 'Incoming XML is blank or not defined.',
    ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse incoming XML. Missing required field: %s.',
    ERROR_NO_STATUS_ELEMENTS =>
      'Unable to parse incoming XML.  No <Status> elements defined.',
    UPDATE_STATUS_QUERY => 'UPDATE trx SET status=? WHERE ibex=? and losecs=?',
};

# These properties will be reset before every call to parse
use constant RESET_PROPERTIES => [ 'raw' ];

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless class
  my $self = bless {}, $class;

  return $self;
}

## Method:  errors
## Purpose: List of errors that occured during the
##          the last call to
##          IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse.
##
## Params:  None
## Returns: arrayref
sub errors {
  my ($self) = @_;

  return defined $self->{ errors } ? $self->{ errors } : [];

}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
sub is_blank {
  my ($self, $value) = @_;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

## Method:  parse
## Purpose: Parses XML for status that need to be updated
##          If any errors occurs, it will return FALSE and populate
##          IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::errors
##          with any error messages.
##
## Params:  0: XML string
## Returns: boolean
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
    'ForceArray'    => ['Status'],
    'SuppressEmpty' => TRUE()
  );

  # Parse XML and return hashref
  my $raw;
  eval { $raw = $parser->XMLin($string); };
  if ($@) {
    $self->_add_error( sprintf( ERROR_INVALID_XML(), $@ ) );
    return FAILURE();
  }
  
  # Get BillingUpdateStatus
  my $billing_update_status = $raw->{ 'BillingUpdateStatus' };
  if ( !defined $billing_update_status ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//BillingUpdateStatus' ) );
    return FAILURE();
  }
  
  # Get Status
  my $status_elements = $billing_update_status->{ 'Status' };
  if ( !defined $status_elements  || ref($status_elements) ne 'ARRAY' ) {
    $self->_add_error( ERROR_NO_STATUS_ELEMENTS() );
    return FAILURE();
  }
  $self->{ status_elements } = $status_elements;

  # Save raw results
  $self->{ 'raw' }       = $raw;

  return SUCCESS();

}

# Method: raw
# Purpose: Stores the unaltered hashref results
#          from XML::Simple
#
# Params: none
# Returns: hashref
sub raw {
  my $self = shift;

  return $self->{ 'raw' };
}

# Method: status_elements
# Purpose: Return the status elements that were
#          found when the XML was parsed
#
# Params: none
# Returns: hashref
sub status_elements {
  my $self = shift;
  
  return defined $self->{ 'status_elements' } ? $self->{ 'status_elements' } : [];
}

## Method:  successful_updates
## Purpose: List of errors that occured during the
##          the last call to TransferTool::Config::parse.
##
## Params:  None
## Returns: arrayref
sub successful_updates {
  my $self = shift;

  return defined $self->{ successful_updates } ? $self->{ successful_updates } : [];

}

## Method:  unsuccessful_updates
## Purpose: List of errors that occured during the
##          the last call to TransferTool::Config::parse.
##
## Params:  None
## Returns: arrayref
sub unsuccessful_updates {
  my $self = shift;

  return defined $self->{ unsuccessful_updates } ? $self->{ unsuccessful_updates } : [];

}

# Method:  update
# Purpose: Loop through <Status> elements
# Params:  <Status> element as a hashref
#
# Returns: Nothing
sub update {
  my ($self, $dbh) = @_;
  
  foreach my $element ( @{ $self->{ 'status_elements' } } ) {
    if ( ! $self->_is_valid_status_element( $element ) ) {
      $self->_add_unsuccessful_updates( $element );
      next;
    }
    my $status = 0;
    
    if ($dbh->execute( UPDATE_STATUS_QUERY(), $element->{ Code }, $element->{ IBEX }, $element->{ Losecs })) {
      $status++; 
    } else {
      $status--;
    }
    
    if( $element->{ Code } eq FAILED() ){
    	
    	# Effectively a very short sleep to ensure database entries for failed and active don't have the same timestamp
    	select(undef, undef, undef,  0.001);
    	
    	if ($dbh->execute( UPDATE_STATUS_QUERY(), ACTIVE(), $element->{ IBEX }, $element->{ Losecs })) {
      	$status++; 
    	} else {
      	$status--;
    	}
    }
    
    if ( $status > 0 ){
    	$self->_add_successful_updates( $element ); 
    }
    else{
    	$self->_add_unsuccessful_updates( $element );
    }
    
  }
  
  return SUCCESS();
}

# Method:  _add_error
# Purpose: Adds error message to Configuration::errors
# Params:  string
# Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }
  
  if (ref($error) eq 'ARRAY') {
    push @{ $self->{ errors } }, @{ $error };  
  } else {
    push @{ $self->{ errors } }, $error;  
  }

}

# Method:  _add_successful_updates
# Purpose: Adds <Status> elements whose update was
#          successful
# Params:  <Status> element as a hashref
#
# Returns: Nothing
sub _add_successful_updates {
  my ( $self, $element ) = @_;

  if ( !defined $self->{ successful_updates } ) {
    $self->{ successful_updates } = [];
  }
  
  push @{ $self->{ successful_updates } }, $element;

}

# Method:  _add_unsuccessful_updates
# Purpose: Adds <Status> elements whose update was
#          unsuccessful 
# Params:  <Status> element as a hashref
#
# Returns: Nothing
sub _add_unsuccessful_updates {
  my ( $self, $element ) = @_;

  if ( !defined $self->{ unsuccessful_updates } ) {
    $self->{ unsuccessful_updates } = [];
  }
  
  push @{ $self->{ unsuccessful_updates } }, $element;

}

## Method:  _is_valid_status_element
## Purpose: Validates <Status> element
## Params:  hashref
##
## Returns: boolean
sub _is_valid_status_element {
  my ($self, $element) = @_;
  
  return FALSE() if !defined $element->{ IBEX } || $element->{ IBEX } !~/^\d{14}$/;
  return FALSE() if !defined $element->{ Code } || $self->is_blank($element->{ Code });
  return FALSE() if !defined $element->{ Losecs } || $element->{ Losecs } !~/^\-?\d+$/;
  
  return TRUE();
}

## Method:  _reset
## Purpose: Resets the errors array and any properties
##          that would be populated as part of a
##          call to TransferTool::Config::Parse()
## Params:  none
## Returns: none
sub _reset {
  my $self = shift;

  # Reset errors array
  $self->_reset_errors();

  foreach my $property ( @{ RESET_PROPERTIES() } ) {
    delete $self->{ $property };
  }

}

## Method:  _reset_errors
## Purpose: Resets the errors array 
##
## Params:  none
## Returns: none
sub _reset_errors {
  my $self = shift;

  # Reset errors array
  $self->{ errors } = [];

}

1;

