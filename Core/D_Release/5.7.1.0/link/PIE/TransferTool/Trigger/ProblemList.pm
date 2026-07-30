use strict;

## Package: TransferTool::Trigger::ProblemList
##
## Purpose: Convert PulseCheck trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.  This module will act as a pass through and 
##          process PulseCheck trigger files that contain XML that need no modification
##          before adding it to the <Data> section.
##
## Methods: _add_data
##
## Test:    t/TransferTool_Trigger_ProblemList.t

package TransferTool::Trigger::ProblemList;

use XML::Simple;

# Import Constants
use TransferTool::Constants qw(:all);

use base 'TransferTool::Trigger::Generic';

# Error messages
use constant {
  ERROR_INVALID_XML_SEGEMENT => 'Entry #%d is invalid.  The XML field is not a valid XML structure.',
  ERROR_INVALID_XML_ELEMENT => 'Entry #%d is invalid.  The element must a <problem> element.',
  ERROR_TRIGGER_NO_VALID_ENTRIES => 'PulseCheck trigger file does not contain any valid problem list episodes.',
};

## Method:  _add_data
## Purpose: Adds the //Trigger/Data XML element to the outgoing XML using the
##          contents from the PulseCheck trigger.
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
  
  # Create XML Simple Object
  unless (defined $self->{ xml_simple } ) {
    $self->{ xml_simple } = XML::Simple->new();
  }
  
  # Read in contents of file
  my @episodes;
  my @raw = split (/\n/, $arguments->{ entry } );
  for ( my $index = 0; $index < @raw; $index++) {
    
    # Split fields
    # episode id | episode XML
    my @fields = split( /\|/, $raw[ $index ], 2 );
    my $parsed_xml;
    eval { $parsed_xml =  $self->{xml_simple}->XMLin($fields[1], KeepRoot => 1) };
    if ($@) {
      $self->_add_warning( sprintf( ERROR_INVALID_XML_SEGEMENT(), $index + 1) );
      next;
    }
    
    # Verify contains <problem> element
    if (defined $parsed_xml->{ problem } ) {
      push @episodes, $fields[1]; 
    } else {
      $self->_add_warning( sprintf( ERROR_INVALID_XML_ELEMENT(), $index + 1 ) );
      next;
    }
    
  }
  
  # If trigger file contains no valid entries return a failure
  if (scalar @episodes == 0) {
    $self->_add_error( ERROR_TRIGGER_NO_VALID_ENTRIES() );
    return FAILURE();
  }
  
  # Start //Trigger/Data
  $writer->startTag('Data');
  
  # Add Problems
  $writer->startTag('ProblemList');
  foreach my $episode (@episodes) {
    $writer->raw(  $episode );
  }
  $writer->endTag('ProblemList');
  
  # Start //Trigger/Data
  $writer->endTag('Data');

  return SUCCESS();
}

1;
