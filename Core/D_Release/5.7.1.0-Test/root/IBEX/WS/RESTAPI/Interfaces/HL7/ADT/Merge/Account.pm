use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT::MergeAccount;
##
## Purpose: patient merges supports ADT types A44
##
## Methods: 
##         process_hl7 - uses property 'xml' to process message 
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge::Account;

use base 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge';

## new() method in base

sub process_hl7 {

  return 1;
}

1;
