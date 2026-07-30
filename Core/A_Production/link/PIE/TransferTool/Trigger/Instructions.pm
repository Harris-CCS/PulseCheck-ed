use strict;

## Package: TransferTool::Trigger::Instructions
##
## Purpose: Convert PulseCheck instructions trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.
##
## Methods: _add_data
##
## Test:    t/TransferTool_Trigger_Instructions.t

package TransferTool::Trigger::Instructions;

# Import Constants
use TransferTool::Constants qw(:all);

use base 'TransferTool::Trigger::Generic';

use constant { ESCAPE_CHARACTER => chr(27), };

# Error messages
use constant { ERROR_EMPTY_TRIGGER_FILE =>
      'PulseCheck instructions trigger file is empty.', };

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
  my @text = split (/\n/, $arguments->{ entry } );

  # If no text entries are found
  # return a failure
  if ( scalar @text == 0 ) {
    $self->_add_error( ERROR_EMPTY_TRIGGER_FILE() );
    return FAILURE();
  }

  # Start //Trigger/Data
  $writer->startTag('Data');

  # Start //Trigger/Data Allergies
  $writer->startTag('Instructions');
  foreach my $line (@text) {
    
    # Remove PCL formatting
    #   ESC(s0b - Normal/Bold Off
    #   ESC(s1b - Bold On
    #   ESC(f3  - controls how lines at the end of page are kept together
    #
    # Turn off warnings to ignore "Use of uninitialized value in substitution iterator at ..." error
    # This can occur when the string is empty after the substitution
    no warnings;
    $line =~ s/${\(ESCAPE_CHARACTER)}\(s0B//eg;
    $line =~ s/${\(ESCAPE_CHARACTER)}\(s1B//eg;
    $line =~ s/${\(ESCAPE_CHARACTER)}\(f\d+//eg;

    # Remove NEWPAGE code
    # ie ESC<NEWPAGE-DISCHARGE INSTRUCTIONS RECEIPT>
    $line =~ s/${\(ESCAPE_CHARACTER)}<NEWPAGE-([^>]*)>/$1/eg;
    
    $writer->dataElement( 'Text', $line );
  }
  $writer->endTag('Instructions');

  # End //Trigger/Data
  $writer->endTag('Data');

  return SUCCESS();
}

1;
