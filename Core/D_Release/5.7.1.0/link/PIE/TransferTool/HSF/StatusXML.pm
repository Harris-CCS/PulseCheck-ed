#!/usr/bin/perl -w
use strict;

## Package: TransferTool::HSF::StatusXML
##
## Purpose: Parses Status XML that is returned from HSF when a
##          trigger is submitted
##
## Methods: new
##          _add_error
##          _reset
##          _reset_errors
##          errors
##          message_id
##          parse
##          session_id
##          status_code
package TransferTool::HSF::StatusXML;

use XML::Simple;
use TransferTool::Constants qw(:all);

# These properties will be reset before every call
# to Builder::Config::parse
use constant RESET_PROPERTIES => [ 'session_id', 'message_id', 'raw', 'status_code' ];

# Error constants
use constant {
  ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse status XML. Missing required field: %s.',
  INVALID_XML_STRING =>
      'Unable to parse status XML. String is not valid XML: %s',
};

## Method:  new
## Purpose: Constructor
##
## Params:  None
## Returns: TransferTool::HSF::StatusXML
sub new {
    my $class = shift;
    my $self = bless {}, $class;
    return $self;
}

## Method:  errors
## Purpose: List of errors that occured during the
##          the last call to TransferTool::Config::parse.
##
## Params:  None
## Returns: arrayref
sub errors {
    my $self = shift;

    return defined $self->{errors} ? $self->{errors} : [];
}

## Method:  message_id
## Purpose: The HSF message ID for the incoming trigger XML
##
## Params:  None
## Returns: integer
sub message_id {
    my $self = shift;
    
    return $self->{ message_id };
}

## Method:  parse
## Purpose: Parses the incoming status XML string
##
## Params:  xml string
## Returns: boolean
sub parse {
    my ( $self, $xml ) = @_;

    # Reset
    $self->_reset();

    # Create parser
    my $parser = new XML::Simple(
        'KeyAttr'       => '',
        'KeepRoot'      => TRUE(),
        'SuppressEmpty' => TRUE(),
        'ForceArray'    => ''
    );
    
    # Parse XML and return hashref
    my $raw;
    eval { $raw = $parser->XMLin($xml); };
    if ($@) {
        $self->_add_error( sprintf( INVALID_XML_STRING(), $@ ) );
        return FAILURE();
    }
    
    # Save filename and timestamp
    $self->{'raw'} = $raw;

    # Get export
    my $status = $raw->{'Status'};
    if ( !defined $status ) {
        $self->_add_error(
            sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Status' ) );
        return FAILURE();
    }
    
    # Verify StatusCode is defined
    if ( !defined $status->{ StatusCode } ) {
        $self->_add_error(
            sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Status/StatusCode' ) );
        return FAILURE();
    }
    $self->{ status_code } = $status->{ StatusCode };
    
    # Verify MessageID is defined
    if ( !defined $status->{ MessageID } ) {
        $self->_add_error(
            sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Status/@MessageID' ) );
        return FAILURE();
    }
    $self->{ message_id } = $status->{ MessageID };
    
    # Verify SessionID is defined
    if ( !defined $status->{ SessionID } ) {
        $self->_add_error(
            sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Status/@SessionID' ) );
        return FAILURE();
    }
    $self->{ session_id } = $status->{ SessionID };
    
    return SUCCESS();

}

## Method:  session_id
## Purpose: The HSF session ID that processed the trigger XML
##
## Params:  None
## Returns: integer
sub session_id {
    my $self = shift;
    
    return $self->{ session_id };
}


## Method:  status_code
## Purpose: The HTML status code returned by HSF
##
## Params:  None
## Returns: integer
sub status_code {
    my $self = shift;
    
    return $self->{ status_code };
}

# Method:  _add_error
# Purpose: Adds error message to Configuration::errors
# Params:  string
# Returns: Nothing
sub _add_error {
    my ( $self, $error ) = @_;

    if ( !defined $self->{errors} ) {
        $self->{errors} = [];
    }

    if ( ref($error) eq 'ARRAY' ) {
        push @{ $self->{errors} }, @{$error};
    }
    else {
        push @{ $self->{errors} }, $error;
    }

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
        delete $self->{$property};
    }

}

## Method:  _reset
## Purpose: Resets the errors array
##
## Params:  none
## Returns: none
sub _reset_errors {
    my $self = shift;

    # Reset errors array
    $self->{errors} = [];

}

1;


