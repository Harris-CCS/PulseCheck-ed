use strict;

## Package: IBEX::WS::ERx::update_eligibility
##
## Purpose: Process and store the response data in the database
##
## Methods: new
##          store
package IBEX::WS::ERx::update_eligibility;

## Method - new
##
## Purpose - base object creator
##
## Parameters - 0: database handle
##
## Returns - object ref
sub new {
  my $class = shift;
  my $db = shift;

  my $self = bless { 'db' => $db }, $class;
  return $self;
}

## Method - store
##
## Purpose - load the patient info into the response hash for the discrepancy checking
##
## Parameters - 0 - a reference to a 'response' hash from a call to DrFirst
##              1 - an IBEX::Patient object
##
## Returns - a reference an array of hashes containing the eligibility information
sub store {
  my ( $self, $resp, $pat ) = @_;

  if ( $resp->{'Status'} eq 'ok' ) {
    my $adr = $self->{'db'}->select_rows('SELECT * FROM ibex..adr WHERE site=? AND medrec=?', $pat->get_field('site'), $pat->get_field('medrec') );
    $adr->{'mname'} = $pat->get_field('mname');
    $adr->{'suffix'} = $pat->get_field('suffix');
    my @formularies;
    my $ibex = $pat->ibex();
    if ($resp->{'InsuranceList'}) {
      foreach my $ins (@{$resp->{'InsuranceList'}->{'Insurance'}}) {
        if ($ins->{'FormularyList'}) {
          foreach my $formulary (@{$ins->{'FormularyList'}->{'Formulary'}}) {
            my $formulary_inserts = 'insert into rcopia_formularies(ibex, insurance_check_id, formulary_rcopia_id, srcNetwork, publisherID, type, externalID) Values(?, ?, ?, ?, ?, ?, ?)';
            $self->{'db'}->execute($formulary_inserts, $ibex, $ins->{'CheckID'}, $formulary->{'RcopiaID'}, $formulary->{'SourceNetwork'}, $formulary->{'PublisherID'}, $formulary->{'Type'}, $formulary->{'ExternalID'});
          }
        }
      }
    }
  }
}

1;
