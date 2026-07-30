use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Transfer;
##
## Purpose: patient merges supports ADT types A02
##
## Methods: 
##         process_hl7 - uses property 'xml' to process message 
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Transfer;

use base 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT';

## new() method in base

sub process_hl7 {

  return 1;
}

1;
