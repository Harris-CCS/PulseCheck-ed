use strict;

## Package: IBEX::DrugDB::Medispan
##
## Purpose: Methods to get data from the FDB drug database
##
## Methods: new
##          allow_alg_drug_id_as_med
##          check_if_drug_is_obsolete
##          check_obsoletes
##          check_picklist_alt_name
##          check_picklist_alg_name_id
##          check_picklist_med_name_id
##          database_name
##          drc_available
##          get_allergies
##          get_allergies_and_intolerances
##          get_allergy_brand_by_drug_id
##          get_allergy_category_by_name  - Insight ED Rules
##          get_allergy_class_by_category
##          get_allergy_class_by_drug
##          get_allergy_class_by_name
##          get_allergy_drug_id_by_name
##          get_allergy_info
##          get_allergy_intolerances
##          get_allergy_name_by_id
##          get_allergy_parent_info
##          get_alternate_ndcs
##          get_base_ndc
##          get_barcode_info_by_brand
##          get_barcode_info_by_brand_code
##          get_barcode_info_by_ndc
##          get_brand_by_drug_cat
##          get_brand_by_form_id
##          get_brand_form_id_by_drug_ndc
##          get_brands_by_search_name
##          get_categories
##          get_categories_by_drug_id     - Insight ED Rules
##          get_categories_by_subcat      - Insight ED Rules
##          get_components
##          get_component_info
##          get_current_meds_search
##          get_database_version
##          get_database_info
##          get_drc_data
##          get_drug_category_by_name
##          get_drug_class_by_name
##          get_drug_id_by_formulation_id
##          get_drug_id_by_name           - Insight ED Rules
##          get_drug_ids_by_brand
##          get_drug_info_by_alg_drug_id
##          get_drug_info_by_drug_rcopia
##          get_drug_info_by_brand
##          get_drug_info_by_brand_formulation_id
##          get_drug_info_by_drug_id
##          get_drug_info_by_formulation_id
##          get_drug_info_by_ndc
##          get_drug_info_by_rcopia_id
##          get_drug_info_by_rxcui
##          get_drug_info_for_alternatives
##          get_drug_interactions
##          get_drug_strength_by_ndc
##          get_drugs_in_formulary
##          get_formulary_ndc_matches
##          get_frm_match_info
##          get_generic_name
##          get_interaction_description
##          get_known_allergies_search
##          get_ndc_by_brand
##          get_ndc_by_brand_formulation_id
##          get_ndc_by_formulation_id
##          get_ndc_by_rxcui_and_name
##          get_picklist_alg_add
##          get_picklist_alg_class_cat
##          get_picklist_alg_components
##          get_picklist_med_add
##          get_picklist_med_find
##          get_picklist_ndc_by_ndc_match
##          get_routes
##          get_route_id_by_description
##          get_rx_norm_description
##          get_rx_norm_mapping_by_rxcui - in IBEX::DrugDb
##          get_search_url
##          get_warnings_and_effects
##          has_picklist
##          has_allergy_category
##          has_warnings_and_effects
##          main_drug_code_mnemonic
##          set_rxcui
##          update_ibex_drug_category
##          upload_ibex_drug_category
##          vendor_name
##
##          _get_drug_info_where
##          _get_extra_quick_list_data
##          _get_filtered_quick_list_data
##
##
## Tests:

package IBEX::DrugDB::Medispan;

use parent 'IBEX::DrugDB';

use HTTP::Tiny;
use IBEX::AUTH;
use IBEX::Escape;
use JSON;

use IBEX::Medication;
use IBEX::Medication::Component;

our ( %rxcui_cache, %ddid_cache, %gpi_cache, %brand_cache, %rdid_cache, %dnid_cache, %categories_class_cache, %dategories_drug_cache );

## Method: allow_alg_drug_id_as_med
## Purpose: Have Current Medications allow entries with only an MNID
##
## Parameters: n/a
##
## Returns: A boolean indicator
sub allow_alg_drug_id_as_med {
  return 1;
}

## Method: check_if_drug_is_obsolete
##
## Purpose: Determine if a given drug is totally obsoleted
##
## Parameters: 0 - a routed generic ID, with the R prepended
##
## Returns: A boolean indicating if the drug is not obsolete
sub check_if_drug_is_obsolete {
  return 0;
}

## Method: check_obsoletes
##
## Purpose: Determine if a given drug is totally obsoleted
##
## Parameters: 0 - a routed generic ID, with the R prepended
##
## Returns: A boolean indicating if the drug is not obsolete
sub check_obsoletes {
  return 0;
}

## Method: check_picklist_alt_name
##
## Purpose: Return the name if it is a drug database brand name
##
## Parameters:  0 - name
##
## Returns: name
##
sub check_picklist_alt_name {
  my ( $self, $name ) = @_;
  return '';
}


## Method: check_picklist_alg_name_id
##
## Purpose: Return the name if the name/code is a valid match
##          for either the alg_name or med_name or ingredient name
##
## Parameters:  0 - name
##
## Returns: name
##
sub check_picklist_alg_name_id {
  my ( $self, $name, $id ) = @_;
  return '';
}


## Method: check_picklist_med_name_id
##
## Purpose: Return the name if the name/code is a valid match
##          for the med_name
##
## Parameters:  0 - name
##
## Returns: name
##
sub check_picklist_med_name_id {
  my ( $self, $name, $id ) = @_;

  return '';
}


sub check_reactions {
  my $self = shift;
  my $args = shift;

  my (%allergies, %interactions);

  if (keys %{$args->{'checklist'}}) {
    my $reactions = _invoke_api(
      '/Services/Drug/Reaction.svc/GetReactionsForDrugs',
      {
        'patient' => $args->{'ibex'},
        'drugIds' => [keys %{$args->{'checklist'}}],
      },
      'POST'
    );

    foreach my $allergy_drug (keys %{$reactions->{'Allergies'}}) {
      foreach my $allergy (@{$reactions->{'Allergies'}->{$allergy_drug}}) {
        $allergies{$allergy_drug} = {
          $allergy->{'Message'} => {
            'class' => 0,
            'cat' => 0,
            'drug_id' => $allergy->{'ExistingDrugId'},
            'drug_name' => $allergy->{'ExistingDrugName'},
          }
        };
      }
    }

    my $rxalert = $self->{'org'}->get_field('rxalert');
    foreach my $interaction_drug (keys %{$reactions->{'DrugInteractions'}}) {
      foreach my $int (@{$reactions->{'DrugInteractions'}->{$interaction_drug}}) {
        next if ($rxalert == 1 && $int->{'Severity'} eq 'Minor') ||
                ($rxalert == 2 && ($int->{'Severity'} eq 'Minor' || $int->{'Severity'} eq 'Moderate'));
        unless (exists $interactions{$interaction_drug}) {
          $interactions{$interaction_drug} = [];
        }

        push @{$interactions{$interaction_drug}}, {
          'dname1' => $int->{'ExistingDrugName'},
          'dnum2' => $int->{'ReactingDrugId'},
          'dname2' => $int->{'ReactingDrugName'},
          'sevtxt' => $int->{'Severity'},
        };
      }
    }
  }

  return {
    'allergy_info' => [],
    'ft_allergy_info' => [],
    'curr_meds_info' => [],
    'ft_curr_meds_info' => [],
    'med_svc_info' => $self->set_current_meds($args, {}, {}),
    'dnum2name' => {},
    'dname2num' => {},
    'allergies' => \%allergies,
    'interactions' => \%interactions,
    'combo_interactions' => {},
  };
}

## Method: database_name
##
## Purpose:
##   provide the name of the database to be used in Sql requests
##
## Parameters:
##   none
##
## Returns:
##   databaes name
sub database_name {
  return 'medispan';
}


## Method: drc_available
##
## Purpose:
##   Define whether Dose Range Checking is available
##
## Parameters:
##   none
##
## Returns:
##   0 = false
sub drc_available {
  return 0;
}


## Method: get_allergies
##
## Purpose: Identify which drugs in the checklist are associated with the Known Allergy being checked
##
## Parameters:
##   0 - classes         - an array ref for allergy classes
##
## Returns:
##   An array of hash references with the allergy info
##
sub get_allergies {
  my ($self, $classes, $checklist_drugs) = @_;

  my %drugs;
  for my $class ( @{$classes} ) {
    my $group_info = _invoke_api (
      '/mas/Services/AllergyService.svc/GetDrugNamesInAllergyGroup',
      {
        'allergyGroupId' => $class
      },
      'POST'
    );
    for ( @{ $group_info } ) {
      $drugs{ $_->{'Name'} } = 1;
    }
  }
  return sort { lc $a cmp lc $b } keys %drugs;
}

## Method: get_allergies_and_intolerances
##
## Purpose: Get drug info when in an allergy class
##
## Parameters: list of allergy classes
##
## Returns: list of hashes containing drug info
sub get_allergies_and_intolerances {
  my $self = shift;
  my $class = shift;
  my $cat = shift;
  my $drug = shift;

  my %drugs;
  my $allergy_info = _invoke_api (
    '/Services/Drug/MedNames.svc/getAllergies',
    {
      'allergyGroup' => ( $class || '0' ),
      'drugNameId' => ( $drug || 0 ),
    },
    'POST'
  );
  for ( @{ $allergy_info } ) {
    $_->{'brand'}  = $_->{'DrugName'};
    $_->{'class'} = $_->{'AlgGroupId'};
    $_->{'type'}  = $_->{'AlgGroupType'};
  }

  return $self->get_component_info($drug), $allergy_info;
}

## Method: get_allergy_brand_by_drug_id
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_allergy_brand_by_drug_id {
  my $self = shift;
  return;
}

## Method: get_allergy_category_by_name
##
## Purpose: Get the Allergy Category ID based on a name
##
## Parameters:
##   0 - name
##
## Returns:
##   Allergy Category ID
sub get_allergy_category_by_name {
  my $self = shift;
  die ( "Allergy 'Category' is not supported'" );
}

## Method: get_allergy_class_by_category
##
## Purpose: Get the Allergy Class based on a category
##
## Parameters:
##   0 - drug category id
##
## Returns:
##   array of Allergy class(s) associated with the drug category id
##
sub get_allergy_class_by_category {
  my $self = shift;
  my $cat = shift;

  return 0;
}

# Method: get_allergy_class_by_drug
##
## Purpose: Get the Allergy Class based on a HIC
##
## Parameters:
##   0 - drug id (not used)
##   1 - drug name
##
## Returns:
##   array of Allergy class(s) associated with the drug is
##
sub get_allergy_class_by_drug {
  my $self = shift;
  my $drug = shift;
  my $name = shift;

  my $group_info = _invoke_api (
    '/mas/Services/AllergyService.svc/SearchAllergies',
    {
      'filter' => {
        'SearchTerm' => $name,
        'AllergyTypes' => [
          {
            'Code' => 'Allergen Group'
          }
        ]
      },
      'searchCustom' => 'false'
    },
    'POST'
  );
  return map { $_->{'ID'} } @{ $group_info };
}


## Method: get_allergy_class_by_name
##
## Purpose: Get the Allergy Class ID based on a name
##
## Parameters:
##   0 - name
##
## Returns:
##   Allergy Class ID
sub get_allergy_class_by_name {
  my $self = shift;
  my $name = shift;

  return $self->get_allergy_class_by_drug( '', $name );
}

## Method: get_allergy_drug_id_by_name
##
## Purpose: get the Allergy drug ids by name
##
## Parameters:
##   0 - name
##
## Returns:
##   Allergy drug ids
sub get_allergy_drug_id_by_name {
  my $self = shift;
  my $name = shift;

  my @info;
  for ( @{ _invoke_api (
    '/mas/Services/MedicationService.svc/SearchMedication',
    {
      'searchTerm' => $name,
      'searchMethodType' => 'Equals',
      'phoneticSearchType' => 'NoPhonetic',
      'searchLimit' => '100',
    },
    'POST'
  ) } ) {
    push @info, $_->{'ID'};
  }
	return @info;
}

## Method: get_allergy_info
##
## Purpose: Get the Allergy information
##
## Parameters: 0 - the pick list code share site
##
## Returns: an array ref of Allergy information (class, cat, name, and alt_name)
sub get_allergy_info {
  my $self = shift;
  my $pick_list_cs = shift;
  my $do_pick_list = shift;

  my $group_info = _invoke_api (
    '/mas/Services/AllergyService.svc/SearchAllergies',
    {
      "filter" => {
        "SearchTerm" => '',
        "AllergyTypes" => [
          {
            "Code" => "Allergen Group"
          }
        ]
      },
      "searchCustom" => 'false'
    },
    'POST'
  );

  my @cat_info;
  for my $class ( sort { $a->{'Description'} cmp $b->{'Description'} } @{$group_info} ) {
    push @cat_info, {
      'name'     => $class->{'Description'},
      'class'    => $class->{'ID'},
      'cat'      => 0,
      'alt_name' => ''
    };
  }

  return \@cat_info;
}

## Method: get_allergy_intolerances
##
## Purpose:
##   Gather the orderable drug ids based on the components of the drug
##   in the Known Allergy info that are also in the ordering checklist
##
## Parameters:
##   Array of components that comprise the selected drug.
##
## Returns:
##   array of info in drugs that contain any of the components.
sub get_allergy_intolerances {
  return;
}

## Method: get_allergy_name_by_id
##
## Purpose: Find the allergy name for a drug
##
## Parameters: 0 - an IBEX::DrugDB::ALLERGY_ constant
##             1 - an ID, either drug's id (dnum), class id, or cat id
##
## Returns: The allergy name, or an array of names, if desired
sub get_allergy_name_by_id {
  my $self = shift;
  my $search_type = shift;
  my $search_val = shift;

  my $drug_data = [];
  if ( $search_type eq IBEX::DrugDB::ALLERGY_CLASS ) {
    my $group_info = _invoke_api (
      '/mas/Services/AllergyService.svc/GetAllergyGroupById ',
      {
        "allergyGroupId" => $search_val
      },
      'POST'
    );
    push @{$drug_data}, $group_info->{'Description'};
  }
  elsif ( $search_type eq IBEX::DrugDB::ALLERGY_CAT ) {
    $drug_data = [];
  }
  elsif ( $search_type eq IBEX::DrugDB::ALLERGY_DRUG ) {
    $drug_data = _invoke_api(
      '/Services/Drug/MedNames.svc/getMedNamesByDNID',
      {
        'nameId' => $search_val,
      },
      'POST'
    );
  }
  else {
    die "IBEX::DrugDB::Medispan->get_allergy_name_by_id - Unknown allergy type '$search_type'";
  }

  if ( wantarray ) {
    return @{$drug_data};
  }
  return $drug_data->[0];
}

## Method: get_allergy_parent_info
##
## Purpose: Find the allergy info associated with a alg_drug_id
##
## Parameters: 0 - alg_drug_id
##
## Returns: A hash ref containing the drug,med_drug_id,alg_drug_id
sub get_allergy_parent_info {
  my $self = shift;
  my $alg_drug_id = shift;

  die "IBEX::DrugDB::Medispan->get_allergy_parent_info - not available";
}

## Method: get_alternate_ndcs
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_alternate_ndcs {
  my $self = shift;

  my @get_ddid;
  my @ndc_info;
	for my $ddid ( @_ ) {
	  if ( exists $ddid_cache{$ddid} && $ddid_cache{$ddid}->{'ndcs'} ) {
			push @ndc_info, $ddid_cache{$ddid};
		}
		else {
		  push @get_ddid, $ddid;
		}
	}

	if ( @get_ddid ) {
		my $ddid_info = _invoke_api (
			'/Services/Drug/Medication.svc/GetMedicationInfo',
			{
				'medIds' => \@get_ddid,
			},
			'POST'
		);
		for my $drug ( @{$ddid_info} ) {
			my $info = _convert_meds_from_api($drug);
			push @ndc_info, $info;
		}
	}

	my @ndc_codes;
	for my $info ( @ndc_info ) {
		my $ndc_code = $info->{'ndcs'}->[0];
		for my $ndc_skip ( @{$info->{'ndcs'}} ) {
  	  push @ndc_codes, {
			  'med_id'        => $info->{'ndc'},
			  'ndc_code'      => $ndc_code,
				'ndc_skip'      => $ndc_skip,
				'obsolete_date' => undef,
        'obsolete'      => 'N',
			};
		}
	}
	return @ndc_codes;
}


## Method: get_base_ndc
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_base_ndc {
  my $self = shift;
	my $ndc = shift;
  my @ndcs = $self->get_alternate_ndcs( $ndc );
	return $ndcs[0]->{'ndc_code'} || '';
}


sub get_barcode_info_by_brand {
  my $self = shift;
  my @info;
  for my $res ( @{ $self->get_drug_info_by_brand(@_)  } ) {
    $res->{'code'} = $res->{'ndc'};
    push @info, $res;
  }
  return \@info;
}


sub get_barcode_info_by_brand_code {
  my $self = shift;
  my $brand = shift; # not used
  my $ddid = shift;
  my @info;
  for my $res ( @{ $self->get_drug_info_by_ndc([$ddid]) } ) {
    $res->{'code'} = $res->{'ndc'};
    push @info, $res;
  }
  return \@info;
}


sub get_barcode_info_by_ndc {
  my $self = shift;
  my $ndc = shift;
  my @info;
  for my $res ( @{ $self->get_drug_info_by_ndc([$ndc]) } ) {
    $res->{'code'} = $res->{'ndc'};
    push @info, $res;
  }
  return \@info;
}


## Method: get_brand_by_drug_cat
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_brand_by_drug_cat {
  my ( $self, $formulary, $drugcat ) = @_;

  my $drug_info = _invoke_api (
		'/Services/Drug/MedNames.svc/getMedNamesByDrugCategory',
		{
			'drugCategoryId' => $drugcat,
		},
    'POST'
	);
	my @drug_names;
	for my $drug ( @{ $drug_info } ) {
		push @drug_names, $drug->{'DrugName'};
	}
  return ( sort { lc $a cmp lc $b } @drug_names );
}

## Method: get_brand_by_form_id
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_brand_by_form_id {
  my $self = shift;
  my $form_id = shift;
  die "IBEX::DrugDB::Medispan->get_brand_by_form_id - not available";
  return _invoke_api ( 'Drug', { 'get' => 'brand', 'form_id' => $form_id } );
}

## Method: get_brand_form_id_by_drug_ndc
##
## Purpose: get drug info by actual NDC codes, not the DDID codes
##
## Parameters:
##
## Returns:
sub get_brand_form_id_by_drug_ndc {
  my $self = shift;

	my @ndcs;
	for my $ndc ( @_ ) {
	  push @ndcs, join ( '-', substr($ndc,0,5), substr($ndc,5,4), substr($ndc,9,2) );
	}
	my $ndc_info = _invoke_api (
		'/Services/Drug/MedNames.svc/getMedNamesByNDC',
		{
			'ndcList' => \@ndcs,
		},
		'POST'
	);
	my @ndc_info;
	for my $drug ( @{$ndc_info} ) {
		my $info = _convert_meds_from_api($drug);
		$info->{'erx_ndc'} = $drug->{'ErxNdc'};
		$info->{'erx_ndc'} =~ s/\-//g;
		push @ndc_info, $info;
	}
	return @ndc_info;
}

## Method: get_brands_by_search_name
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_brands_by_search_name {
  my $self = shift;
  my $name = shift;
  die "IBEX::DrugDB::Medispan->get_brands_by_search_name - not available";

  return _invoke_api ( 'Drug', { 'get' => 'search', 'name' => $name } );
}

## Method: get_categories
##
## Purpose: Get the different categories of drugs
##
## Parameters: name      - The leading portion of a name to match
##             formulary - the ID of the formulary settings group (med or rx)
#
## Returns: An array ref of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          is_cat - a boolean indicating it's a category
##          name - the name for the class (category) or cat (sub category)
##          sub_cat - the sub category
my $group_info;
sub get_categories {
  my $self = shift;
  my $opts = shift || '';

  my ( $name);

	unless ( $group_info ) {
		$group_info = _invoke_api (
			'/mas/Services/MedicationService.svc/DrugGroups',
			{
				'loadSubComponents' => 'true'
			},
			'POST'
		);
  }

  my %cats;
  for my $class ( @{ $group_info } ) {
    next if $name && lc $name ne lc $class->{'Name'} ;
	  my $class_id = $class->{'DrugGroupId'};
    $cats{$class_id}{'cat_info'} = {
			'is_cat'  => 1,
			'cat'     => $class_id,
			'name'    => uc $class->{'Name'},
		};
		$cats{$class_id}{'subcats'}  = [];
    for my $subclass ( @{$class->{'DrugClassifications'}} ) {
			my $sub_cat = $subclass->{'DrugClassificationId'};
			my $sub_cat_name = ucfirst lc $subclass->{'Name'};
      push @{$cats{$class_id}{'subcats'}}, {
				'cat'     => $class_id,
				'sub_cat' => $subclass->{'DrugClassificationId'},
				'name'    => ucfirst lc $subclass->{'Name'},
			};
	  }
  }

  ## sort them by category, then list all of the subcategories beneath the category
  my @sorted_cats;
  foreach my $cat ( sort { $cats{$a}->{'cat_info'}->{'name'} cmp $cats{$b}->{'cat_info'}->{'name'} } keys %cats ) {
    push @sorted_cats, $cats{$cat}->{'cat_info'}, sort { $a->{'name'} cmp $b->{'name'} } @{ $cats{$cat}->{'subcats'} };
  }
  return \@sorted_cats;
}

## Method: get_categories_by_drug_id
##
## Purpose: Get the different categories of drugs based on drug ids
##
## Parameters: A list of drug ids to look up
##
## Returns: An array of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          sub_cat - the sub category
##          drug_id
sub get_categories_by_drug_id {
  my $self = shift;
  my @routed_ids = @_;

  my @drug_data;
	for my $routed_id ( @routed_ids ) {
		if ( $rdid_cache{$routed_id} ) {
			push @drug_data, @{ $rdid_cache{$routed_id} };
		}
		else {
			push @drug_data, @{ $self->get_drug_info_by_drug_id( $routed_id ) };
		}
	}

	my @info;
	for my $drug_info ( @drug_data ) {
			push @info, {
				'cat'     => $drug_info->{'druggroup'},
				'subcat'  => $drug_info->{'drugcat'},
				'drug_id' => $drug_info->{'drug_id'},
			};
	}
	return @info;
}

## Method: get_categories_by_subcat
##
## Purpose: Get the different categories of drugs based on sub_cats
##
## Parameters: A list of sub_cat ids to look up
##
## Returns: An array ref of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          sub_cat - the sub category
sub get_categories_by_subcat {
  my $self = shift;

	_get_categories_cache();

	my @info;
	for my $subcat ( @_ ) {
	  for my $cat ( keys %{ $categories_class_cache{$subcat} } ) {
		  push @info, {
				'cat'    => $cat,
				'subcat' => $subcat,
			};
		}
	}
	return @info;
}

## Method: _get_categories_cache
##
## Purpose: Build lookup tables for drug group/category mapping
##
## Parameters:
##
## Returns:
sub _get_categories_cache {
  return if keys %categories_class_cache;

	unless ( $group_info ) {
		$group_info = _invoke_api (
			'/mas/Services/MedicationService.svc/DrugGroups',
			{
				'loadSubComponents' => 'true'
			},
			'POST'
		);
  }
  for my $group ( @{ $group_info } ) {
    for my $class ( @{$group->{'DrugClassifications'}} ) {
		  $categories_class_cache{$class->{'DrugClassificationId'}}->{$group->{'DrugGroupId'}} = 1;
	  }
	}
}

## Method: get_components
##
## Purpose: Gather component drug ids (HIC) for the entered drug ids
##
## Parameters: A list of drug ids
##
## Returns: An array of the components associated with the list of drugs
##
## Note: Also filters components that have a HIC_SEQN of 9870 which is for
## Preservative Free designation for a drug that will cause false positives for allergy notifications
##
sub get_components {
  my $self = shift;





  ## TODO: something sensible
  return [];
}

## Method: get_component_info
##
## Purpose: Gather component drug information for the entered drug ids
##
## Parameters: A list of drug ids
##
## Returns: An array of hash refs with the component information associated with the list ofget_allergies drugs
##
## Note: Also filters components that have a HIC_SEQN of 9870 which is for
## Preservative Free designation for a drug that will cause false positives for allergy notifications
##
sub get_component_info {
  my $self = shift;
  my @codes = @_;





  ## TODO: something sensible

  return [];
}

## Method: get_current_meds_search
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_current_meds_search {
  my $self = shift;
  my $s_type = shift;
  my $search_text = shift;

  my $info = _invoke_api (
    '/Services/Drug/Search.svc/GetDispensableDrugs',
    {
      'name' => $search_text,
    },
    'GET'
  );

  my @dispensable_info;
  # Create the base DNID selection with no DDID/GPI
  push @dispensable_info, _convert_meds_from_api($info->[0]);
  $dispensable_info[0]->{'ndc'} = 0;
  $dispensable_info[0]->{'form_id'} = '';
  $dispensable_info[0]->{'name'} = $search_text;

  # Add the other selections
  for my $search_info ( @{$info} ) {
    $search_info->{'Name'} = $search_text;
    push @dispensable_info, _convert_meds_from_api($search_info);
  }

  return \@dispensable_info;
}



## Method: get_database_info
##
## Purpose: Get the basic information about the drug database
##
## Parameters: None
##
## Returns: A hash with the following set:
##            change_date (ibex number format)
##            data_version
##            date_loaded (SQL date format)
##            domain_name
##            vendor
sub get_database_info {
  my $self = shift;

  my $info = _invoke_api ( '/mas/Services/AllergyService.svc/GetDatabaseVersionInfo', {}, 'GET' );
  return {
    'vendor'       => $info->{'DatabaseFramework'},
    'data_version' => $info->{'DatabaseBuildVersion'},
    'change_date'  => $info->{''},
    'domain_name'  => 'US',
    'date_loaded'  => '',
  };
}

## Method: get_drc_data
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_drc_data {
  my $self = shift;
  my %parms = (
    'gcn_seqno' => $_[0],
  );
  die 'IBEX::DrugDB::Medispan->get_drc_data - not available';
  my @info;
  return @info;
}

## Method: get_drug_category_by_name
##
## Purpose: Get the drug cat by the category name
##
## Parameters: 0 - name
##
## Returns: A drug category
sub get_drug_category_by_name {
  my $self = shift;
  my $name = shift;

	$group_info = _invoke_api (
		'/mas/Services/MedicationService.svc/DrugGroups',
		{
			'loadSubComponents' => 'true'
		},
		'POST'
	);

	for my $class ( @{ $group_info } ) {
		for my $subclass ( @{$class->{'DrugClassifications'}} ) {
			return $subclass->{'DrugClassificationId'} if lc $name eq lc $subclass->{'Name'};
		}
	}
}

## Method: get_drug_class_by_name
##
## Purpose: Get the drug class by the class name
##
## Parameters: 0 - name
##
## Returns: A drug class
sub get_drug_class_by_name {
  my $self = shift;
  my $name = shift;
	$group_info = _invoke_api (
		'/mas/Services/MedicationService.svc/DrugGroups',
		{
			'loadSubComponents' => 'false'
		},
		'POST'
	);

	for my $class ( @{$group_info} ) {
	  return $class->{'DrugGroupId'} if lc $name eq lc $class->{'Name'} ;
	}
}

## Method: get_drug_id_by_formulation_id
##
## Purpose: Get the drug id (dnum) for a formulation id (multum number)
##
## Parameters: 0 - a formulation id (multum number)
##
## Returns: A drug id for the formulation id
sub get_drug_id_by_formulation_id {
  return '';
}


## Method: get_drug_id_by_name
##
## Purpose: Get the drug id (dnum) for a brand name.
##          We don't support ingredient name/codes in Medispan
##          We don't support search using contains.
##
## Parameters: 0 - name
##
## Returns: A drug id
sub get_drug_id_by_name {
  my $self = shift;
  my $name = shift;

  my %drugs;
  for ( @{ $self->get_drug_info_by_brand( $name ) } ) {
    $drugs{$_{'drug_id'}} = 1;
  }
  return ( keys %drugs );
}


## Method: get_drug_ids_by_brand
##
## Purpose: Get the drug ids (dnum) for brand names
##
## Parameters: 0 - list of brand names
##
## Returns: an array of hash refs with the brand name/drug id
sub get_drug_ids_by_brand {
  my $self = shift;
  my $brand = shift;
  return ( @{ $self->get_drug_info_by_brand( $brand ) } );
}


## Method: get_drug_info_by_alg_drug_id
##
## Purpose: Get the base drug codes and descriptions for drugs by drug_id
##
## Parameters: an allergy or med drug id
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_alg_drug_id {
  my $self = shift;
  my $alg_drug_id = shift;

  return $dnid_cache{$alg_drug_id} if exists $dnid_cache{$alg_drug_id};

  my $response = _invoke_api (
    '/Services/Drug/MedNames.svc/getMedNamesByDNID',
    {
      'nameId' => $alg_drug_id,
    },
    'POST'
  );
  my @drug_data;
  for my $drug ( @{$response} ) {
		my $info = _convert_meds_from_api($drug);
		$info->{'tty'} = 'DNID' if $info->{'rxcui'};
    push @drug_data, $info;
  }
  push $dnid_cache{$alg_drug_id},
  return \@drug_data;
}


## Method: get_drug_info_by_drug_rcopia
##
## Purpose: Get the base drug codes and descriptions for drugs by drug_rcopia
##
## Parameters: a med drug rcopia
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_drug_rcopia {
  my $self = shift;
  my $rcopia = shift;

  my $res =$self->{'db'}->select_row('SELECT ndc FROM medispan_rcopia_mapping WHERE rcopia=?', $rcopia );
  return $self->get_drug_info_by_ndc( [ $res->{'ndc'} ]  )
}


## Method: get_drug_info_by_brand
##
## Purpose: Get the codes and descriptions for drugs by brand
##          with only 1 NDC associated with a brand/formulation_id
##          to find all formulations of a drug
##
## Parameters: brand
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_brand {
  my $self = shift;
  my $brand = shift;
  my $formulary = shift;

  return $brand_cache{$brand}{$formulary} if $brand_cache{$brand}{$formulary};
  my @info;
  for my $drug ( @{ _invoke_api (
    '/Services/Drug/MedNames.svc/GetMedNamesByDrugName',
    {
      'name' => $brand,
    },
    'POST'
  ) } ) {
		my $info = _convert_meds_from_api($drug);
    push @info, $info if @{$info->{'ndcs'}} > 0 || $formulary ne 'rx';
  }
  $brand_cache{$brand}{$formulary} = \@info;
  return \@info;
}


## Method: get_drug_info_by_brand_formulation_id
##
## Purpose: Get the codes and descriptions for a drug by brand and formulation_id
##          with an appropriate NDC.
##
## Parameters:
##     1 - brand
##     2 - formulation_id
##
## Returns: An array of hash info in the basic denorm table mapping
##          with only 1 NDC associated with a brand/formulation_id
sub get_drug_info_by_brand_formulation_id {
  my $self = shift;
  return [];
}

## Method: get_drug_info_by_drug_id
##
## Purpose:
##
## Parameters:
##
## Returns: An array of hash info in the names
sub get_drug_info_by_drug_id {
  my $self = shift;
  my $routed_id = shift;

  return [] if $routed_id !~ /^\d+$/;
  return $rdid_cache{$routed_id} if exists $rdid_cache{$routed_id};

  my $response = _invoke_api(
    '/Services/Drug/MedNames.svc/getMedNamesByRDID',
    {
      'routedId' => $routed_id,
    },
    'POST'
  );
  my @drug_data;
  for my $drug( @{$response} ) {
		my $info = _convert_meds_from_api($drug);
    push @drug_data, $info;
  }
  $rdid_cache{$routed_id} = \@drug_data;
  return \@drug_data;
}


## Method: get_drug_info_by_formulation_id
##
## Purpose: Get the base drug codes and descriptions for drugs by drug_id
##
## Parameters: drug_id (either med_drug_id or alg_drug_id)
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_formulation_id {
  my $self = shift;
  my $gpi = shift;
  my $name_id = shift;

  return $gpi_cache{$gpi} if exists $gpi_cache{$gpi};

  my $response = _invoke_api(
    '/Services/Drug/MedNames.svc/getMedNamesByGPI',
    {
      'gpiId' => $gpi,
      'nameId' => $name_id,
    },
    'POST'
  );

  my @drug_data;
  for my $drug ( @{$response} ) {
		my $info = _convert_meds_from_api($drug);
    push @drug_data, $info;
  }

  $gpi_cache{$gpi} = \@drug_data;
  return \@drug_data;
}


## Method: get_drug_info_by_ndc
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: array  ref of 'ddid' codes
##             RxNorm info request
##
## Returns: An array of hash info in the basic denorm table mapping
sub get_drug_info_by_ndc {
  my $self = shift;
  my $ddids = shift;
  my $rxnorm = shift;
  my $not_all_data = shift;

  my @drug_info;
  my $drug_data = [];

  my @load_ddids;
  for ( @{$ddids} ) {
    if ( exists $ddid_cache{$_} ) {
      push @drug_info, $ddid_cache{$_};
    }
    else {
      push @load_ddids, $_;
    }
  }

  if ( @load_ddids ) {
    if ( $rxnorm ) {
      $drug_data = _invoke_api(
        '/Services/Drug/MedNames.svc/getMedNamesByDDID',
        {
          'dispenseId' => $ddids->[0],
        },
        'POST'
      );
    }
    else {
      $drug_data = _invoke_api(
        '/mas/Services/MedicationService.svc/GetMedicationInfo',
        {
          'medications' => [map { {'ID' => $_} } @load_ddids],
          'categories' => [0],
        },
        'POST'
      );
    }
  }

  foreach my $drug (@{$drug_data}) {
	  my $info = _convert_meds_from_api($drug);
		$info->{'tty'} = 'DDID' if $info->{'rxcui'};
    push @drug_info, $info;
  }

  return \@drug_info;
}


## Method: get_drug_info_by_rcopia_id
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: patient rcopia id
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_rcopia_id {
  my $self = shift;
  my $rcopia_id = shift;

  my @info;
  while ( my $res = $self->{'db'}->select_rows( 'SELECT * FROM ibex..rcopia_drug_history WHERE patient_rcopia=?', $rcopia_id ) ) {
    push @info, $res;
  }
  return @info;
}


## Method: get_drug_info_by_rxcui
##
## Purpose: Get the codes and descriptions for drugs by rxciu
##
## Parameters: patient rcopia id
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_rxcui {
  my $self = shift;
  my $rxcui = shift;

  return $rxcui_cache{$rxcui} if exists $rxcui_cache{$rxcui};

  my $response = _invoke_api(
    '/Services/Drug/MedNames.svc/getMedNamesByRxNormId',
    {
      'rxnormId' => $rxcui
    },
    'POST'
  );
  my @drug_data;
  for my $drug ( @{$response} ) {
		my $info = _convert_meds_from_api($drug);
    push @drug_data, $info;
  }

  $rxcui_cache{$rxcui} = \@drug_data;
  return \@drug_data;
}

## Method: get_drug_info_for_alternatives
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: array of NDC codes
##
## Returns: An array of hash info in the basic denorm table mapping
sub get_drug_info_for_alternatives {
  my $self = shift;
  my $alternatives = shift;
  die "IBEX::DrugDB::Medispan->get_drug_info_for_alternatives - not available";
  my @alternative_list;
  return \@alternative_list;
}

## Method: get_drug_interactions
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: array of NDC codes
##
## Returns: An array of hash info in the basic denorm table mapping
sub get_drug_interactions {
  my $self = shift;

  my @info;
  return @info;
}


## Method: get_drug_strength_by_ndc
##
## Purpose: Get the strength description for drugs by NDC
##
## Parameters: NDC code
##
## Returns: strength description
sub get_drug_strength_by_ndc {
  my $self = shift;
  my $ndc = shift;

  my $info = $self->get_drug_info_by_ndc( [ $ndc ] );
  return ( $info->[0]->{'strength'} );
}


## Method: get_drugs_in_formulary
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_drugs_in_formulary {
  my $self = shift;
  my $site = shift;

  my @info;
  return @info;
}


## Method: get_formulary_ndc_matches
##
## Purpose: Gather ndc entries to update from the 'formulary_lookup' table
##
## Parameters: 0 - a list of routed generic drug IDs
##
## Returns: a hash of ndcs from the formulary_match table that the drug IDs belong to
sub get_formulary_ndc_matches {
  my $self = shift;
  my $drug_ids = shift;

  my %match_ndcs;
  return \%match_ndcs;
}

## Method: get_frm_match_info
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_frm_match_info {
  my ( $self, $site, $ndcs, $form_ids, $drug_ids ) = @_;

  my @info;
  return \@info;
}

## Method: get_generic_name
##
## Purpose: Get the generic name for a drug
##
## Parameters: 0 - a drug ID ('L' . hicl or 'R' . routed generic)
##
## Returns: name info
sub get_generic_name {
  my $self = shift;
  my $id   = shift;
  my $type = shift;

  my $response;
  if ( $type eq 'A' ) {
    $response = $self->get_drug_info_by_alg_drug_id( $id );
  }
  else {
    $response = $self->get_drug_info_by_drug_id( $id );
  }
  if ( @{$response} ) {
  }
  return '';
}

## Method: get_interaction_description
##
## Purpose: Get the interaction description
##
## Parameters: 0 - interaction ID
##
## Returns: The description text
sub get_interaction_description {
  my $self = shift;
  my $id = shift;

  my @info;
  return join ( "\n", @info );
}


## Method: get_known_allergies_search
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_known_allergies_search {
  my $self = shift;
  my $s_type = shift;
  my $search_text = shift;

  my @info;
  for ( @{ _invoke_api (
    '/mas/Services/MedicationService.svc/SearchMedication',
    {
      'searchTerm' => $search_text,
      'searchMethodType' => 'Equals',
      'phoneticSearchType' => 'NoPhonetic',
      'searchLimit' => '100',
    },
    'POST'
  ) } ) {
    push @info, { 'name' => $_->{'Description'}, 'drug' => $_->{'ID'} };
  }

  return \@info;
}


## Method: get_ndc_by_brand
##
## Purpose: Gather an NDC for the supplied brand
##          From the Formulary, if one exists
##          Otherwise, from the drug database
##
## Parameters: 0 - brand name
##
## Returns:    NDC
sub get_ndc_by_brand {
  my $self  = shift;
  my $brand = shift;

  return '';
}


## Method: get_ndc_by_brand_formulation_id
##
## Purpose: Gather an NDC for the supplied brand and formualtion id
##          From the Formulary, if one exists
##          Otherwise, from the drug database
##
## Parameters: 0 - brand name
##             1 - formulation id
##
## Returns:    NDC
sub get_ndc_by_brand_formulation_id {
  my $self   = shift;
  my $brand = shift;
  my $formulation_id = shift;

  return '';
}


## Method: get_ndc_by_formulation_id
##
## Purpose: Gather an NDC for the supplied formualtion id
##
## Parameters: 0 - a list of drug IDs (dnum)
##
## Returns: a hash of ndcs from the formulary_match table that the drug IDs belong to
sub get_ndc_by_formulation_id {
  my $self = shift;
  my $formulation_id = shift;

  return '';
}


## Method: get_ndc_by_rxcui_and_name
##
## Purpose: Get an NDC based on an rxcui and a drug name
##
## Parameters: 0 - an rxcui
##             1 - the name of the drug
##
## Returns: The ndc for the drug
sub get_ndc_by_rxcui_and_name {
  my $self = shift;
  my $rxcui = shift;
  my $drug_name = shift;

  return '';
}


## Method: get_picklist_alg_add
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_picklist_alg_add {
  my $self = shift;
  my $med_name = shift;

  my @info;
  return @info;
}

## Method: get_picklist_alg_class_cat
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_picklist_alg_class_cat {
  my $self = shift;
  my $name = shift;

  my @info;
  return @info;
}

## Method: get_picklist_alg_components
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_picklist_alg_components {
  my $self = shift;
  my $site = shift;
  my $search = shift;

  my @info;
  return @info;
}

## Method: get_picklist_med_add
##
## Purpose: Get the data for a picklist entry using the supplied NDC or med name
##          all info is from the database
##
## Parameters:  0 - NDC or med name
##
## Returns: hash reference with the info
##
sub get_picklist_med_add {
  my $self = shift;
  my $sel = shift;

  my @info;
  return @info;
}

## Method: get_picklist_med_find
##
## Purpose: Get the data for a picklist entry using the supplied NDC or med name
##          Most info is from the picklist, but doseform, strngth and route are from the database
##
## Parameters:  0 - NDC or med name
##
## Returns: hash reference with the info
##
sub get_picklist_med_find {
  my $self = shift;
  my $site = shift;
  my $sel  = shift;

  my $field;
  if ( $sel =~ /^\d*$/ ) {
    $field = 'med_picklist.ndc = ? OR med_picklist.alt_name';
  }
  else {
    $field = 'med_name = ? OR med_picklist.alt_name';
  }

  my @info;
  return @info;
}

sub get_picklist_ndc_by_ndc_match {
  my $self = shift;
  my $site = shift;
  my $ndc  = shift;
  my @sql_params = (
    'pc_fdb_get_ndc_match',
    { 'ndcs'     => $ndc,
      'pl_site' => $site
    }
  );
  return $self->{'db'}->select_row_sp(@sql_params)->{'ndc'} || $ndc;
}

## Method: get_routes
##
## Purpose: Get the codes and descriptions for drug routes
##          Generate a cache of the codes by name
##
## Parameters: None
##
## Returns: A hash of route code => route description
our %route_code;
sub get_routes {
  my $self = shift;

  my %drug_routes;
  return \%drug_routes;
}

## Method: get_route_id_by_description
##
## Purpose: Get the route code adssociated with a description
##
## Parameters: 1) route description
##
## Returns: Either the route code or the description when there is no code
sub get_route_id_by_description {
  my $self = shift;
  my $route = shift;

  return '';
}


## Method: get_rx_norm_description
##
## Purpose: Get the route code adssociated with a description
##
## Parameters: 1) route description
##
## Returns: Either the route code or the description when there is no code
sub get_rx_norm_description {
  my $self = shift;
  my $rxcui = shift;

  my @info;
  for my $drug ( @{ _invoke_api (
    '/mas/Services/MedicationService.svc/GetMedicationsByExternalVocabulary',
    {
      'category' => 0,
      'extVocabId' => $rxcui
    },
    'POST'
  ) } ) {
		my $info = _convert_meds_from_api($drug);
    push @info, $info;
  }

  $rxcui_cache{$rxcui} = \@info;
  return $info[0]->{'long_brand'};
}


## Method: get_search_url
##
## Purpose: Get the basic information about the drug database
##
## Parameters: None
##
## Returns: the PulseCheck url for api searches
sub get_search_url {
  my $self = shift;
  my $formulary = shift;

  return '/Services/Drug/Search.svc/' . ( $formulary eq 'rx' ? 'getPrescriptions' : 'getMedications' );
}


## Method: get_warnings_and_effects
##
## Purpose: Get the text of the warnings and effects for a drug list
##
## Parameters: 0 - A flag indicating we want the warnings
##             1 - A flag indicating we want the side effects
##             2+ - a list of drugs to get the warnings/effects for
##
## Returns: An array ref of the warnings for the drugs
sub get_warnings_and_effects {
  my $self = shift;

  my %warnings;
  return \%warnings;
}


## Method: has_allergy_category
##
## Purpose: identify support for allergy categories
##
## Parameters: none
##
## Returns: has_allergy_category for false
sub has_allergy_category {
  return 0;
}


## Method: has_picklist
##
## Purpose: identify support for allergy/current med picklists
##
## Parameters: none
##
## Returns: valus for false
sub has_picklist {
  return 0;
}


## Method: has_warnings_and_effects
##
## Purpose: Determine if there are warnings and effects for a drug list
##
## Parameters: 0+ - a list of drugs to get the warnings/effects for
##
## Returns: A hash ref of drug_id => 1 for drugs that have warnings/effects
sub has_warnings_and_effects {
  my $self = shift;

  my %has_we;
  return \%has_we;
}

## Method: main_drug_code_mnemonic
##
## Purpose: Return the Medispan GPI drug code mnemonic
##          The first return value is for PulseCheck internals (reports, etc.)
##          The second returned value is used as the <tag> for XML
##
## Parameters: n/a
##
## Returns: 'GPI'
sub main_drug_code_mnemonic {
  return 'DDID', 'NDC';
}


## Method: set_rxcui
##
## Purpose:do nothing
sub set_rxcui {
  my $self = shift;
  my $args = shift;

  my $type = $args->{'ndc'} ? 3 : ( $args->{'alg_drug_id'} || $args->{'parent_id'} ? 1 : 0 );
  return unless $type;
  my $id = $args->{'ndc'} ? $args->{'ndc'} : ( $args->{'alg_drug_id'} ?  $args->{'alg_drug_id'} : $args->{'parent_id'} );

  my $rxcui;
  for ( @{ _invoke_api (
    '/mas/Services/MedicationService.svc/GetExternalVocabularyByCategory',
    {
      'category' => 0,
      'medication' => {
        'ID' => "$id",
        'MedicationType' => $type
      }
    },
    'POST' ) }
  ) {
    $rxcui = $_->{'VocabularyId'};
  }

  if ($args->{'ndc'} || $args->{'alg_drug_id'}) {
    $args->{'rxcui'} = $rxcui;
  }
  if ($args->{'parent_id'}) {
    $args->{'parent_rxcui'} = $rxcui;
  }
}


## Method: _get_drug_info_where
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: array of NDC codes
##
## Returns: An array of hash in the basic denorm table mapping
sub _get_drug_info_where {
  my $self = shift;
  my $where = shift;

  my (%ndc_denorm, %used_actives, @denorm_list);
  return \@denorm_list;
}

## Method: update_ibex_drug_category
##
## Parameters:
##
## Returns:
##
sub update_ibex_drug_category {
  my $self = shift;
  my $action = shift;

  my $site = $self->{'org'}->site();

  my %id_info;
  while ( my $res = $self->{'db'}->select_rows( 'SELECT id FROM ibex..idx WHERE site=? AND type=? AND misc=?', $site, 'BC', 'M' ) ) {
    $id_info{$res->{'id'}} = 1;
  }

  my @new_info;
  for ( @{ _invoke_api (
	  '/mas/Services/MedicationService.svc/DrugGroups',
		{ 'loadSubComponents' => 'false',
		},
	  'POST' ) }
	) {
    push @new_info, {
		  'name' => $_->{'Name'},
			'id' => $_->{'DrugGroupId'},
			'code' => $_->{'d'}
		} unless exists $id_info{$_->{'DrugGroupId'}};
  }

  return @new_info if $action eq 'new';

  # action = 'add'
  for ( @new_info ) {
    $self->{'db'}->execute(
      'INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 ) VALUES (?,?,?,?,?,?,?,?,?)',
      'BC', $site, $_->{'id'}, 'I', $_->{'name'}, 'M' , $_->{'code'}, '', '' );
  }
}

## Method: upload_ibex_drug_category
##
## Parameters:
##
## Returns:
##
sub upload_ibex_drug_category {
  my $self = shift;

  my $site = $self->{'org'}->site();

  $self->{'db'}->execute( 'DELETE FROM ibex..idx WHERE type = ? AND site = ?', 'BC', $site );
  $self->{'db'}->execute( "
    INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 )
      VALUES ( 'BC', $site, '000', 'A', 'Other', 'M', '', '', '' )" );

  for ( @{ _invoke_api (
		'/mas/Services/MedicationService.svc/DrugGroups',
		{
			'loadSubComponents' => 'false'
		},
		'POST'
	) } ) {
    $self->{'db'}->execute(
      'INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 ) VALUES (?,?,?,?,?,?,?,?,?)',
      'BC', $site, $_->{'DrugGroupId'}, 'A', $_->{'Name'}, 'M' , $_->{'Id'}, '', '' );
  }
}


sub vendor_name {
  return 'Medispan';
}


sub _get_extra_quick_list_data {
  my $self = shift;
  my $ibex = shift;
  my $user = shift;
  my $site = shift;
  my $ql_data = shift;

  my (%check_ddid, %ndc_info);
  for my $med ( @{ $ql_data } ) {
	  my $ddid = $med->{'ndc'};
	  if (!exists $ddid_cache{$ddid}) {
			$check_ddid{$ddid} = 1;
		}
  }

  if ( keys %check_ddid ) {
    my $response = _invoke_api(
      '/mas/Services/MedicationService.svc/GetMedicationInfo',
      {
        'medications' => [map { {'ID' => $_} } keys %check_ddid],
        'categories' => [0],
      },
      'POST'
    );
    for my $drug ( @{$response} ) {
  	  _convert_meds_from_api($drug);
    }
  }

  for my $rxl (@{$ql_data}) {
    my $med = IBEX::Medication->new($self->{'db'}, $user, $site);
    $rxl->{'med'}      = $med;
    $med->{'ndc'}      = $rxl->{'ndc'};
    $med->{'name'}     = $rxl->{'name'};
    $med->{'brand'}    = $rxl->{'name'};
    $med->{'strength'} = $rxl->{'dose'};
    $med->{'unit'}     = $rxl->{'unit'};
    $med->{'route'}    = $rxl->{'route'};
    $med->{'notes'}    = $rxl->{'med_notes'};
    $med->{'schedule'} = $rxl->{'schedule'};
    $med->{'repeat'}   = $rxl->{'med_repeat'};

    if ( $rxl->{'ndc'} =~ /\S/ && $rxl->{'ndc'} ne 'ft' ) {
      my $comp = IBEX::Medication::Component->new($self->{'db'}, undef, $site);
      my $drug_info = $ddid_cache{$rxl->{'ndc'}};
      $comp->set_drug_info($drug_info);
      $comp->set_brand_name($rxl->{'brand'});## Need to use the name stored in the rxl table, which should be the QCPR name, not the Medispan name
      $comp->set_product_code($rxl->{'product_id'});
      $comp->set_procedure_code($rxl->{'procedure_id'});
      $med->add_component($comp);
    }
    $rxl->{'full_name'} = $med->get_full_name() if $rxl->{'dnum'};
  }

  return $ql_data;
}


## Method: _get_filtered_quick_list_data
##
## Purpose: Get information needed for the quick list
##
## Parameters: 0 - top quantity used for getting data for most used tabs
##             1 - a formulary table clause
##             2 - a category clause
##             3 - (M)edication or (P)rescription
##             4 - <empty> or id of drug catagory to limit output
##             6 - the user whose quick list we're getting
##
## Returns: An array ref of quick list data
sub _get_filtered_quick_list_data {
  my $self = shift;
  my $top = shift;
  my $formulary_match = shift;
  my $cat_clause = shift;
  my $type = shift;
  my $sql_formulary = shift;
  my $user = shift;

  my @RXL_INFO;
  my $site = $self->{'org'}->site();
  my $sql =
    "SELECT distinct $top *
     FROM $formulary_match rxl
     LEFT JOIN rxl_qcpr ON rxl_qcpr.rxl_num = rxl.num
     WHERE usr = $user $cat_clause AND rxl.ndc IS NOT NULL AND rxl.site = $site AND rxl.type = '$type' $sql_formulary";
  $sql .= $top ? ' AND rxl.usage > 0 ORDER BY rxl.usage DESC' : ' ORDER BY rxl.usage DESC';

  while (my $rxl = $self->{'db'}->select_rows($sql)) {
    push @RXL_INFO, $rxl;
  }

  ## grab the free text meds if type is 'M' and $top is undefined so free text meds
  ## are always listed in the Med SVC quick list even when restrictions are set
  if ( $type eq 'M' && !$top && $sql_formulary ) {
    while (my $ft = $self->{'db'}->select_rows('
      SELECT * FROM rxl
        LEFT JOIN rxl_qcpr ON rxl_qcpr.rxl_num = rxl.num
        WHERE site=? AND usr=? AND type=? AND ndc=?',
      $site, $user, $type, 'ft'
    ) ) {
      push @RXL_INFO, $ft;
    }
  }

  return \@RXL_INFO;
}


sub _invoke_api {
  my ( $api_selector, $api_data, $api_type ) = @_;

  my $url = 'http://localhost' . $api_selector;

  if ( $api_type eq 'GET' ) {
    $url .= '?' . join '&', map { "$_=" . IBEX::Escape::url_escape( $api_data->{$_} ) } keys %{$api_data};
  }

  my ($session_type, $cookie_data) = IBEX::AUTH::cookietype();
  my %options = (
    'headers' => {
      'Cookie' => IBEX::AUTH::get_cookie_name() . '=' . $session_type . $cookie_data,
      'Content-Type' => 'application/json',
    }
  );
  if ( $api_type eq 'POST' ) {
    $options{'content'} = encode_json($api_data);
  }

  my $ua = HTTP::Tiny->new();
  my $response = $ua->request($api_type, $url, \%options);

  if ($response->{'success'}) {
    return decode_json($response->{'content'});
  }

  require Data::Dumper;
  die "Medispan IIS ERROR: " . $response->{'status'} . "\n" . Data::Dumper::Dumper($response);
}

sub _convert_meds_from_api {
  my $drug_data = shift;

	my @ndc_list;
	for my $ndc ( @{$drug_data->{'NdcList'} || $drug_data->{'NDC'} || []} ) {
		$ndc =~ s/-//g;
		push @ndc_list, $ndc;
	}
	my $drug_subcat = $drug_data->{'FormulationId'};
	$drug_subcat =~ s/-//g;
	$drug_subcat = substr ( $drug_subcat, 0, 2 ) . '-' . substr ( $drug_subcat, 2, 2 );

  if (!$drug_data->{'DrugCategories'}) {
    if ($drug_data->{'Classifications'}) {
      _get_categories_cache();

      ## Go through the classifications.  The PulseCheck service would return an array,
      ## but there's really only one group and category per drug.
      foreach my $classification (@{$drug_data->{'Classifications'}}) {
        if ($classification->{'DrugClassificationId'}) {
          $drug_data->{'DrugCategories'} = [$classification->{'DrugClassificationId'}];
          $drug_data->{'DrugGroups'} = [(keys %{$categories_class_cache{$classification->{'DrugClassificationId'}}})[0]];
          last;
        }
      }
    }
    else {
      $drug_data->{'DrugCategories'} = [];
      $drug_data->{'DrugGroups'} = [];
    }
  }
  elsif (ref $drug_data->{'DrugGroups'} eq ref {}) {
    $drug_data->{'DrugGroups'} = [(keys %{$drug_data->{'DrugGroups'}})[0]];
  }

  my $drug_info = {
    'rxcui'       => $drug_data->{'RxNormId'},
    'rxcui_name'  => $drug_data->{'RxNormName'},
    'ndc'         => $drug_data->{'DispenseId'} || $drug_data->{'ID'},
    'base_ndc'    => $drug_data->{'DispenseId'} || $drug_data->{'ID'},
    'long_brand'  => $drug_data->{'DispenseName'} || $drug_data->{'Description'},
    'name'        => $drug_data->{'DrugName'},
    'brand'       => $drug_data->{'DrugName'},
    'form_id'     => $drug_data->{'FormulationId'} || $drug_data->{'UnivID'},
    'multum'      => $drug_data->{'FormulationId'} || $drug_data->{'UnivID'},
    'drug_name'   => $drug_data->{'RoutedDrugName'},
    'drug'        => $drug_data->{'RoutedDrugId'} || $drug_data->{'RoutedDrugID'},
    'drug_id'     => $drug_data->{'RoutedDrugId'} || $drug_data->{'RoutedDrugID'},
    'med_name'    => $drug_data->{'DrugName'},
    'med_drug_id' => $drug_data->{'DrugNameId'} || $drug_data->{'DrugNameID'},
    'alg_name'    => $drug_data->{'DrugName'},
    'alg_drug_id' => $drug_data->{'DrugNameId'} || $drug_data->{'DrugNameID'},
    'active'      => $drug_data->{'IngredientName'},
    'strength'    => ($drug_data->{'Strength'} . ( $drug_data->{'StrengthUnit'} ? " $drug_data->{'StrengthUnit'}" : '' )) || ($drug_data->{'Dosage'} . ( $drug_data->{'Units'} ? " $drug_data->{'Units'}" : '' )),
    'dose_form'   => $drug_data->{'DoseForm'},
    'doseform'    => $drug_data->{'DoseForm'},
    'dose_form_id' => $drug_data->{'DoseFormCode'},
    'route'       => $drug_data->{'Route'},
		'ndcs'        => \@ndc_list,
    'druggroup'   => $drug_data->{'DrugGroups'}->[0],
    'drugcat'     => $drug_data->{'DrugCategories'}->[0],
    'dea_schedule' => $drug_data->{'DEASchedule'} || $drug_data->{'DEACode'},

    # Info used for component info on Med Services orders
    'active_name' => $drug_data->{'IngredientName'},
    'drug_form'   => $drug_data->{'DoseForm'},
    'drug_form_id' => $drug_data->{'DoseFormCode'},
    'drug_category_id' => $drug_data->{'DrugCategories'}->[0],
  };

  $ddid_cache{$drug_info->{'ndc'}} = $drug_info;

  return $drug_info;
}

1;
