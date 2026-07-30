use strict;

## Package: TransferTool::Trigger::OutboundDirectMessage
##
## Purpose: Format Outbound Direct Message trigger files as HSF XML Trigger File.
##          This module inherits from TransferTool::Trigger::GenericXML and behaves
##          exactly the same with exception it does not require a <Patient> segment
##
## Test:    t/TransferTool_Trigger_OutboundDirectMessage.t

package TransferTool::Trigger::OutboundDirectMessage;

# Import Constants
use TransferTool::Constants qw(:all);

use constant INCLUDE_PATIENT => FALSE();

use base 'TransferTool::Trigger::GenericXML';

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
  
  # Remove XML declaration
  $xml =~ s/<\?xml.*?\?>//;

  # //Trigger/Data
  $writer->startTag('Data');
  $writer->startTag('DirectOutgoingMessage');
  $writer->raw( $xml );
  $writer->endTag('DirectOutgoingMessage');
  $writer->endTag('Data');

  return SUCCESS();
}

1;
