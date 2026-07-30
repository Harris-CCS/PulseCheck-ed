use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update::AllergyMedication;
##
## Purpose: process patient allergies A60 
##
## Methods: 
##         process_hl7 - uses property 'xml' to process message 
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update::AllergyMedication;

use base 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update';

## new() method in base

sub process_hl7 {

  return 1;
}

1;
