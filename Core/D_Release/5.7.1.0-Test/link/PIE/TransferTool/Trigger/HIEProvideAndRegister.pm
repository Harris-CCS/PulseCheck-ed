use strict;

## Package: TransferTool::Trigger::HIEProvideAndRegister
##
## Purpose: Convert PulseCheck HIE trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.
##
## Methods: document_type
##          _add_data
##
## Test:    t/TransferTool_Trigger_HIEProvideAndRegister.t

package TransferTool::Trigger::HIEProvideAndRegister;

# Import Constants
use TransferTool::Constants qw(:all);

use base 'TransferTool::Trigger::Generic';

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() },
  'document_type'     => 'CCDA',
};


# Error messages
use constant {
  ERROR_EMPTY_TRIGGER_FILE =>
      'PulseCheck HIE trigger file is empty.',
  ERROR_INVALID_TRIGGER_FILE_MULTIPLE_ENTRIES =>
      'PulseCheck HIE trigger is invalid.  It contains multiple entries',
  ERROR_INVALID_TRIGGER_FILE_INVALID_ENTRY =>
      'PulseCheck HIE trigger is invalid.  It does not contain a valid entry',
};

## Method:  document_type
## Purpose: Type of document (i.e. CCD or CCDA) that will be
##          sent in the <Document> element when an PNR trigger is recieved.
## Parameters:  0: document type
##
## Returns : document type
sub document_type {
  my ($self, $document_type) = @_;
  
  $self->{ document_type } = $document_type if defined $document_type;
  
  return $self->{ document_type };
}

## Method:  _add_data
## Purpose: Adds the //Trigger/Data XML element to the outgoing XML using the
##          contents from the current PulseCheck trigger entry ($arguments->{ entry })
##
## Parameters: 0: XML Writer
##             1: hashref
##                patient            trigger patient info (IBEX::Patient)
##                pulsecheck_trigger Pulsecheck trigger File (source)
##                message_id         Pulsecheck trigger message id
##                trigger_id         Trigger XML message id
##                entry              PulseCheck trigger file entry
##
## Returns: boolean
sub _add_data {
  my ( $self, $writer, $arguments ) = @_;

  # Parse each line of PusleCheck Trigger file
  my @entries = split (/\n/, $arguments->{ entry } );

  # If no text entries are found
  # return a failure
  if ( scalar @entries == 0 ) {
    $self->_add_error( ERROR_EMPTY_TRIGGER_FILE() );
    return FAILURE();
  } elsif ( scalar @entries > 1 ) {
    $self->_add_error( ERROR_INVALID_TRIGGER_FILE_MULTIPLE_ENTRIES() );
    return FAILURE();
  }
  
  # Process Entry
  my @entry = split( /\|/, $entries[ 0 ], -1 );
  if ( scalar @entry != 3 ) {
    $self->_add_error( sprintf( ERROR_INVALID_TRIGGER_FILE_INVALID_ENTRY() ) );
    return FAILURE();
  }

  # Start //Trigger/Data
  $writer->startTag('Data');

  # Start //Trigger/Data/ProvideAndRegister
  $writer->startTag('ProvideAndRegister');
  
  # Add //Trigger/Data/ProvideAndRegister/Document
  # Current document is hard coded to CCDA.  In future release, we may
  # support other documents.
  $writer->startTag('Document',  
    Type => $self->document_type(),
    UserID => $entry[ 2 ],
  );
  $writer->endTag('Document');
  
  # End //Trigger/Data/ProvideAndRegister
  $writer->endTag('ProvideAndRegister');

  # End //Trigger/Data
  $writer->endTag('Data');

  return SUCCESS();
}

1;
