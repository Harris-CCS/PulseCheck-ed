use strict;

## Package: medication_services_transfer
##
## Purpose: Customized for parsing the ibex value from medication service trigger file

package medication_services_transfer;
use base 'generic_transfer';

use TransferTool::Constants qw(:all);


## Method:  get_ibex
## Purpose: Override generic_transfer.pm method get_ibex()
##          Retrieve the patient's IBEX number from
##          the PulseCheck trigger file
##
## Params:  filename
##          regex to find IBEX
## Returns: IBEX number
##
sub get_ibex {
  my ( $self, $filename, $regex ) = @_;

  # Match if regex group is defined in trigger regex
  if (defined $regex && $filename =~ $regex) {
    my $ibex = $1;
    return $ibex if defined $ibex && $ibex =~ /^\d{14}$/;
  }

  return;
}

1;
