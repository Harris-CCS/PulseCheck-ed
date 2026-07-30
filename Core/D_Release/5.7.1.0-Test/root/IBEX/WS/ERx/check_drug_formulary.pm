use strict;

## Package: IBEX::WS::ERx::check_drug_formulary
##
## Purpose: Process and store the response data in the database
##
## Methods: new
##          store
##
package IBEX::WS::ERx::check_drug_formulary;

use constant ERROR_CODE => 'ER';

## Method - new
##
## Purpose - base object creator
##
## Parameters - 1: database handle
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
## Purpose - Find the mappings for the NDC codes searched for
##
## Parameters - 0: the response from DrFirst
##              1: a mapping of ndcs in the skips table to the one used in the search
##             
## Returns - None, but modifies the $response object
sub store {
  my $self = shift;
  my $response = shift;
  my $mappings = shift;

  ## keep track of the NDCs we still need returned
  ## the values of $mappings are them, so just make a hash based off it
  my %needed_drugs = reverse %{$mappings};
  my %found_drug_data;
  if ($response->{'Status'} eq 'ok') {
    foreach my $drug (@{$response->{'ReactionList'}->{'Reaction'}}) {
      my $drug_id = $drug->{'IndexDrug'}->{'NDCID'};
      my $to_ndc = $mappings->{$drug_id};
      next unless exists $needed_drugs{$to_ndc};
      my $found_info;
      if ($drug->{'WarningList'}->{'Warning'}->[0]->{'WarningCode'} ne ERROR_CODE) {
        $found_drug_data{$to_ndc} = $drug;        
        delete $needed_drugs{$to_ndc};
        $found_info = 1;
      }
      elsif ($drug_id eq $mappings->{$drug_id}) {
        $found_drug_data{$drug_id} = $drug;
        $found_info = 1;
      }
      
      ## just set the NDCID, because we don't care about the other info
      $drug->{'IndexDrug'} = {'NDCID' => $drug_id, 'PC_NDCID' => $to_ndc} if $found_info;
      last unless keys %needed_drugs;
    }
  }

  ## set the list here, so that we'll only print out the drugs we need
  $response->{'ReactionList'}->{'Reaction'} = [values %found_drug_data];
  return;
}

1;