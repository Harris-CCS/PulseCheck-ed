use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge;
##
## Purpose: patient merges supports ADT types A18, A34, A35, A36 
##
## Methods: 
##         process_hl7 - uses property 'xml' to process message 
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge;

use base 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT';

## new() method in base

sub process_hl7 {

  return 1;
}

1;
