use strict;

## Package: IBEX::WS::ERx::send_patient
##
## Purpose: Process and store the response data in the database
##
## Methods: new
##          store
##
package IBEX::WS::ERx::send_patient;

## Method - new
##
## Purpose - base object creator
##
## Parameters - 1: fatabase handle
##             
## Returns - opject ref
##
sub new {
  my $class = shift;
  my $db = shift;
  
  my $self = bless { 'db' => $db }, $class;
  return $self; 
}

  
## Method - store
##
## Purpose - get the display values of schedules from the idx table
##
## Parameters - 0 - package specification
##              1 - a referenct to an 'response' hash
##              2 - a reference to a 'pat' object
##             
## Returns - a reference an array of hashes containing the historical drug information
##
sub store {
  my ( $self, $resp, $pat ) = @_;
  my $addr_ok = $pat->get_field('addr1') && $pat->get_field('city') && $pat->get_field('state') ? 'Y' : 'N';

  my $table = $pat->archived() ? 'hst' : 'pat';
  $self->{'db'}->execute(
    'UPDATE ' . $table . ' SET rcopia=?, epcs_addr_ok=? WHERE ibex=?',
    $resp->{'PatientList'}->{'Patient'}->{'RcopiaID'}, $addr_ok, $pat->get_field('ibex') );
}

1;
