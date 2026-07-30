use strict;

## Package: TransferTool::Trigger::Instructions
##
## Purpose: Convert PulseCheck allergy and home medication trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.
##
## Methods: _add_data
##
## Test:    t/TransferTool_Trigger_AllergyHomeMedication.t

package TransferTool::Trigger::AllergyHomeMedication;

use XML::Simple;

# Import Constants
use TransferTool::Constants qw(:all);

use base 'TransferTool::Trigger::Generic';

# Error messages
use constant {
  ERROR_INVALID_XML_SEGEMENT => 'Entry #%d is invalid.  The XML field is not a valid XML structure.',
  ERROR_INVALID_XML_ELEMENT => 'Entry #%d is invalid.  The element must either a <allergy> or <medication> element.',
  ERROR_TRIGGER_NO_VALID_ENTRIES => 'PulseCheck trigger file does not contain any valid allergy or medication entries.',
};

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
  
  # Create XML Simple Object
  unless (defined $self->{ xml_simple } ) {
    $self->{ xml_simple } = XML::Simple->new();
  }

  # Retrieve user id from source PulseCheck trigger file
  my @allergies;
  my @home_medications;
  my @lines = split (/\n/, $arguments->{ entry } );
  for ( my $index = 0; $index < @lines; $index++) {
    my @entry = split( /\|/, $lines[ $index ], 6);
    
    my $parsed_xml;
    eval { $parsed_xml =  $self->{xml_simple}->XMLin($entry[5], KeepRoot => 1) };
    if ($@) {
      $self->_add_warning( sprintf( ERROR_INVALID_XML_SEGEMENT(), $index + 1) );
      next;
    }
    
    if (defined $parsed_xml->{ allergy } ) {
      push @allergies, $entry[5];  
    } elsif (defined $parsed_xml->{ medication } ) {
      push @home_medications, $entry[5]; 
    } else {
      $self->_add_warning( sprintf( ERROR_INVALID_XML_ELEMENT(), $index + 1 ) );
      next;
    }
    
  }
  
  # If no allergies and home medications entries exists
  # return a failure
  if (scalar @allergies == 0 && scalar @home_medications == 0) {
    $self->_add_error( ERROR_TRIGGER_NO_VALID_ENTRIES() );
    return FAILURE();
  }

  # Start //Trigger/Data
  $writer->startTag('Data');

  # Start //Trigger/Data Allergies
  $writer->startTag('Allergies');

  foreach my $allergy (@allergies) {
    $writer->raw( $allergy);
  }

  # Start //Trigger/Data Allergies
  $writer->endTag('Allergies');

  # Start //Trigger/HomeMedications
  $writer->startTag('HomeMedications');

  foreach my $home_medication (@home_medications) {
     $writer->raw( $home_medication);
  }

  # Start //Trigger/HomeMedications
  $writer->endTag('HomeMedications');

  # End //Trigger/Data
  $writer->endTag('Data');

  return SUCCESS();
}

1;
