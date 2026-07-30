use strict;

## Package: TransferTool::Trigger::BedTransfer
##
## Purpose: Convert PulseCheck trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.  When processing the trigger files,
##          entries need to be separated and processed individually resulting in
##          separate XML trigger files.
##
## Methods: _add_data
##
## Test:    t/TransferTool_Trigger_BedTransfer.t

package TransferTool::Trigger::BedTransfer;

use XML::Simple;

# Import Constants
use TransferTool::Constants qw(:all);

use base 'TransferTool::Trigger::Generic';

use constant BED_LOCATIONS => [ 'Assigned', 'Prior' ];

# Error messages
use constant {
  ERROR_INVALID_ENTRY =>
      'Entry #%d is invalid.  The line does not contain a valid bed transfer string.',
  ERROR_TRIGGER_NO_VALID_ENTRIES =>
      'PulseCheck trigger file does not contain any valid problem list episodes.',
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
## Returns: boolean
sub _add_data {
  my ( $self, $writer, $arguments ) = @_;

  # Add //Trigger/Data/UserID
  my $user_id = $arguments->{ entry }->{ User };

  my $drs = IBEX::Drs->new( $user_id );

  my $drs_fields = $drs->get_all_fields();

  # Start //Trigger/Data
  $writer->startTag('Data');

  # Add Bed Transfers
  $writer->startTag('BedTransfer', 'User' => $user_id );
  foreach my $location ( @{ BED_LOCATIONS() } ) {
    $writer->startTag($location);

    foreach my $key ( sort keys %{ $arguments->{ entry }->{ $location } } ) {
      $writer->dataElement( $key, $arguments->{ entry }->{ $location }->{ $key } );
    }

    $writer->endTag($location);
  }
  $writer->endTag('BedTransfer');

  $writer->dataElement( 'UserID', $user_id );
  $writer->dataElement( 'UserFirstName', $drs_fields->{ 'first' } );
  $writer->dataElement( 'UserLastName', $drs_fields->{ 'last' } );
  $writer->dataElement( 'DEA', $drs_fields->{ 'dea' } );
  $writer->dataElement( 'NPI', $drs_fields->{ 'npi' } );
  $writer->dataElement( 'HospID', $drs_fields->{ 'hospid' } );
  $writer->dataElement( 'SecondID', $drs_fields->{ 'hospid2' } );
  $writer->dataElement( 'UserRole', $drs_fields->{ 'type' } );

  # Start //Trigger/Data
  $writer->endTag('Data');

  return SUCCESS();
}

## Method:  _parse_pulsecheck_trigger
## Purpose: Parse the PulseCheck trigger into separate entries.
##          Each entry represents a separate Trigger XML file.
##
## Params:  none
## Returns: none
sub _parse_pulsecheck_trigger {
  my ( $self, $arguments ) = @_;

  # Source PulseCheck trigger file
  my $fh;
  unless ( open( $fh, '<', $arguments->{ pulsecheck_trigger } ) ) {
    $self->_add_error(
      sprintf(
        $self->ERROR_UNABLE_TO_OPEN_PULSECHECK_TRIGGER(),
        $arguments->{ pulsecheck_trigger }, $!
      )
    );
    return;
  }

  # Read in contents of file
  my @entries;
  my $index = 0;
  while (<$fh>) {
    $index++;
    chomp $_;

    # Split fields and verify entry
    # 19824|ED^Holding^|ED^ED^17|
    my @fields = split( /\|/, $_ );
    if ( scalar @fields != 3 ) {
      $self->_add_warning( sprintf( ERROR_INVALID_ENTRY(), $index ) );
      next;
    }
    
    # Each bed location must be made up of three fields
    my @prior    = split( /\^/, $fields[1], -1 );
    my @assigned = split( /\^/, $fields[2], -1 );
    if ( scalar @prior != 3 || scalar @assigned != 3 ) {
      $self->_add_warning( sprintf( ERROR_INVALID_ENTRY(), $index ) );
      next;
    }

    push @entries, {
      'User'     => $fields[0],
      'Assigned' => {
        'Bed'        => $assigned[2],
        'Department' => $assigned[0],
        'Ward'       => $assigned[1],
      },
      'Prior' => {
        'Bed'        => $prior[2],
        'Department' => $prior[0],
        'Ward'       => $prior[1],
      },
    };

  }
  close($fh);
  
  # If trigger file contains no valid entries return a failure
  if ( scalar @entries == 0 ) {
    $self->_add_error( ERROR_TRIGGER_NO_VALID_ENTRIES() );
    return;
  }
  
  return @entries;

}

1;
