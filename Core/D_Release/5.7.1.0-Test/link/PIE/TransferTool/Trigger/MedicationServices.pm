use strict;

## Package: TransferTool::Trigger::MedicationServices
##
## Purpose: Convert PulseCheck trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.  This module will act as a pass through and 
##          process PulseCheck trigger files that contain XML that need no modification
##          before adding it to the <Data> section.
##
## Methods: _add_data
##
## Test:    t/TransferTool_Trigger_MedicationServices.t

package TransferTool::Trigger::MedicationServices;

use XML::Simple;

# Import Constants
use TransferTool::Constants qw(:all);

use base 'TransferTool::Trigger::Generic';

## Method:  _add_data
## Purpose: Adds the //Trigger/Data XML element to the outgoing XML using the
##          contents from the PulseCheck trigger.
## Parameters: 0: XML Writer
##             1: hashref
##                source - Pulsecheck Trigger File
## Returns: boolean
sub _add_data {
  my ( $self, $writer, $arguments ) = @_;

  my $xml = $arguments->{ entry };

  # Create XML Simple Object
  unless (defined $self->{ xml_simple } ) {
    $self->{ xml_simple } = XML::Simple->new();
  }

  # Verify XML is valid XML
  my $parsed_xml;
  eval { $parsed_xml =  $self->{xml_simple}->XMLin($xml, KeepRoot => 1) };
  if ($@) {
    $self->_add_error( ERROR_INVALID_XML() );
    return FAILURE();
  }

  # //Trigger/Data
  $writer->startTag('Data');
  $writer->raw( $xml );
  $writer->endTag('Data');

  return SUCCESS();
}

1;
