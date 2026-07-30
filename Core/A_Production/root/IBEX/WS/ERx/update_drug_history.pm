use strict;

## Package: IBEX::WS::ERx::update_drug_history
##
## Purpose: Process and store the response data in the database
##
## Methods: new
##          store
##
package IBEX::WS::ERx::update_drug_history;

use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::DrugDB;

## Method - new
##
## Purpose - base object creator
##
## Parameters - 1: database handle
##
## Returns - opject ref
##
sub new {
  my $class = shift;
  my $db = shift;

  my $self = bless {'db' => $db }, $class;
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

  if ( $resp->{'Status'} eq 'ok' ) {
    my ( %name, %form_id, %alg_ndc );

    my $ORG = IBEX::Org->new( $pat->get_field('site') );
    my $OPTS = $ORG->org_options();
    my $pl_optional = $OPTS->is_OPTIONAL( IBEX::OrgOptions::CURRENT_MEDS_PICK_LIST() );
    my $pl_required = $OPTS->is_REQUIRED( IBEX::OrgOptions::CURRENT_MEDS_PICK_LIST() );
    my $table = $pat->archived() ? 'hst' : 'pat';
    my $drugdb  = IBEX::DrugDB->new();

    my $sql = 'SELECT ndc, form_id FROM dbo.alg WHERE ibex=? AND type=?';
    while (  my $alg = $self->{'db'}->select_rows( $sql, $pat->get_field('ibex'), 'M' ) ) {
      $form_id{$alg->{'form_id'}} = 1;
      $alg_ndc{$alg->{'ndc'}} = 1;
    }
    $sql = 'SELECT rcopia FROM dbo.' . $table . ' WHERE ibex=?';
    my $res = $self->{'db'}->select_row( $sql, $pat->get_field('ibex') );
    if ( $res->{'rcopia'} ) {

      if ( $resp->{'MedicationList'}->{'Number'} > 0 ) {
        if ( $resp->{'MedicationList'}->{'Number'} == 1 ) {
          $resp->{'MedicationList'}->{'Medication'} = [$resp->{'MedicationList'}->{'Medication'}];
        }
				
				# gather the drug info for all the returned NDCs
        my %ndc_info;
				for my $med ( @{$resp->{'MedicationList'}->{'Medication'}} ) {
					my $drug = $med->{'Sig'}->{'Drug'};
					$ndc_info{$drug->{'NDCID'}} = {} if $drug->{'NDCID'};
					$ndc_info{$drug->{'SourceNDCID'}} = {} if $drug->{'SourceNDCID'};
				}
				for ( $drugdb->get_brand_form_id_by_drug_ndc( keys %ndc_info ) ) {
					$ndc_info{$_->{'erx_ndc'}} = $_;
				}
				
				# Clear the history to have the current data match the Dr. First info
				$self->{'db'}->execute('DELETE FROM rcopia_drug_history WHERE patient_rcopia=?', $pat->get_field('rcopia'));
				
				# process the information
        for my $med ( @{$resp->{'MedicationList'}->{'Medication'}} ) {
          my $sig  = $med->{'Sig'};
          my $drug = $sig->{'Drug'};
          my $diag = $sig->{'DiagnosisList'}->{'Diagnosis'} || [];
          $drug->{'SourceDrugDescription'} =~ s/\s*$//; # strip trailing spaces

          # gather the denorm info needed by update_drug_history.js to determine whether this drug can be selected
          my $denorm = $ndc_info{$drug->{'SourceNDCID'}} || $ndc_info{$drug->{'NDCID'}};
          $med->{'noSelect'} = $denorm->{'erx_ndc'} ? 'N' : 'Y';
					if ( $denorm ) {
						$med->{'denormBrand'} = $denorm->{'brand'};
						$med->{'formID'}   = $denorm->{'multum'} || 0;
						$med->{'drugID'}   = $denorm->{'drug'} || 'ft';
						if ( $form_id{$denorm->{'multum'}} || $alg_ndc{$denorm->{'ndc'}} ) {
							$med->{'seeAbove'} = 1;
						}
						$med->{'noForm'} = $denorm->{'multum'} || ( $drugdb->allow_alg_drug_id_as_med() && $denorm->{'alg_drug_id'} ) ? 'N' : 'Y';
					}
          
          $drug->{'Schedule'} = '' if $drug->{'Schedule'} =~ /\D/ || length $drug->{'Schedule'} > 1;
					
          # store the response information in the database
          my %drug_info = (
            'patient_rcopia' => $res->{'rcopia'}, 'fill_date' => $med->{'FillDate'},
            'drug_rcopia' => $drug->{'RcopiaID'}, 'drug_ndc' => $drug->{'NDCID'}, 'source_ndc' => $drug->{'SourceNDCID'},
            'drug_brand' => $drug->{'BrandName'}, 'drug_generic' => $drug->{'GenericName'},
            'source_drug_description' => $drug->{'SourceDrugDescription'}, 'source_not_selectable' => $med->{'noSelect'},
            'drug_form' => $drug->{'Form'}, 'drug_strength' => $drug->{'Strength'}, 'drug_dea_schedule' => $drug->{'Schedule'}, 'drug_route' => $drug->{'Route'},
            'action' => $sig->{'Action'}, 'dose' => $sig->{'Dose'}, 'dose_unit' => $sig->{'DoseUnit'}, 'dose_timing' => $sig->{'DoseTiming'},
            'dose_other' => $sig->{'DoseOther'}, 'route' => $sig->{'Route'}, 'duration' => $sig->{'Duration'},
            'quantity' => $sig->{'Quantity'}, 'quantity_unit' => $sig->{'QuantityUnit'}, 'refills' => $sig->{'Refills'}, 'schedule' => $sig->{'Schedule'},
            'substitution_permitted' => $sig->{'SubstitutionPermitted'},
            'other_notes' => $sig->{'OtherNotes'}, 'patient_notes' => $sig->{'PatientNotes'}, 'comments' => $sig->{'Comments'},
            'data_source' => $med->{'DataSource'},
            'pharmacy_rcopia' => $med->{'Pharmacy'}->{'RcopiaID'},
            'provider_rcopia' => $med->{'Provider'}->{'RcopiaID'},
            'written_date'    => $sig->{'WrittenDate'},
            'effective_date'  => $sig->{'EffectiveDate'},
            'last_fill_date'  => $sig->{'LastFillDate'},
            'sold_date'       => $sig->{'SoldDate'},
            'diagnosis_source_1'                => $diag->[0]->{'DiagnosisSource'},
            'diagnosis_primary_code_1'          => $diag->[0]->{'DiagnosisPrimaryCode'},
            'diagnosis_primary_code_system_1'   => $diag->[0]->{'DiagnosisPrimaryCodeSystem'},
            'diagnosis_secondary_code_1'        => $diag->[0]->{'DiagnosisSecondaryCode'},
            'diagnosis_secondary_code_system_1' => $diag->[0]->{'DiagnosisSecondaryCodeSystem'},
            'diagnosis_source_2'                => $diag->[1]->{'DiagnosisSource'},
            'diagnosis_primary_code_2'          => $diag->[1]->{'DiagnosisPrimaryCode'},
            'diagnosis_primary_code_system_2'   => $diag->[1]->{'DiagnosisPrimaryCodeSystem'},
            'diagnosis_secondary_code_2'        => $diag->[1]->{'DiagnosisSecondaryCode'},
            'diagnosis_secondary_code_system_2' => $diag->[1]->{'DiagnosisSecondaryCodeSystem'},
						'ndc' => $denorm->{'ndc'},
						'drug' => $denorm->{'drug'},
          );

          $sql = 'INSERT INTO ibex..rcopia_drug_history (' . ( join ',', keys %drug_info ) . ') VALUES('
                  . ( join ', ', ( ('?') x keys %drug_info ) ) . '); select @@IDENTITY as id;';
          $med->{'id'} = $self->{'db'}->select_row($sql, map { $_ || '' } values %drug_info)->{'id'};
          if ( $pl_optional || $pl_required ) {
            # Identify drugs that can be cross-referenced to a Pick List drug to display the icon
            my $pl_ndc = $drugdb->get_picklist_ndc_by_ndc_match( $ORG->get_field('currentmedspicklistcs'), $drug->{'NDCID'} );
            if ($pl_ndc) {
              $med->{'plIcon'} = 1;
            } elsif ( $pl_required ) {
              # don't allow selection of drugs that can't map to Pick List
              $med->{'plRequired'} = 1;
            }
          }

        }
      }
      $sql = 'UPDATE ibex..' . $table . ' SET rcopia_drug_history=? WHERE ibex=?';
      $self->{'db'}->execute( $sql, 'Y', $pat->get_field('ibex') );
    }
  }
}

1;
