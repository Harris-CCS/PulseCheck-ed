use strict;

## Package: IBEX::DrugDB::Multum
##
## Purpose: Methods to get data from the VantageRx drug database
##
## Methods: new
##          allow_alg_drug_id_as_med
##          check_if_drug_is_obsolete
##          check_picklist_alt_name
##          check_picklist_alg_name_id
##          check_picklist_med_name_id
##          database_name
##          get_allergies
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
##          get_barcode_info_by_brand
##          get_barcode_info_by_brand_code
##          get_barcode_info_by_ndc
##          get_brand_by_drug_cat
##          get_brand_by_form_id
##          get_brand_form_id_by_drug_ndc
##          get_brands_by_search_name
##          get_categories
##          get_categories_by_drug_id     - Insight ED Rules
##          get_categories_by_subcat     - Insight ED Rules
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
##          get_drug_info_by_brand
##          get_drug_info_by_brand_formulation_id
##          get_drug_info_by_drug_id
##          get_drug_info_by_drug_rcopia
##          get_drug_info_by_formulation_id
##          get_drug_info_by_ndc
##          get_drug_info_by_rcopia_id
##          get_drug_info_for_alternatives
##          get_drug_interactions
##          get_drug_strength_by_ndc
##          get_drugs_in_formulary
##          get_formulary_ndc_matches
##          get_frm_match_info
##          get_generic_name
##          get_interaction_description
##          get_known_allergies_search
##          get_leaflet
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
##          get_search_url
##          get_warnings_and_effects
##          has_allergy_category
##          has_picklist
##          has_warnings_and_effects
##          main_drug_code_mnemonic
##          update_ibex_drug_category
##          upload_ibex_drug_category
##          vendor_name
##
##          _fancy_capitals
##          _get_drug_info_where
##
## Tests:
package IBEX::DrugDB::Multum;

use feature 'state';
use parent 'IBEX::DrugDB';

use constant {
  NO_KNOWN_ALLERGIES => {
    -1 => 'No Known Allergies',
    -2 => 'No Known Drug Allergies',
    -3 => 'No Known Intolerances',
    -4 => 'No Known Drug Intolerances',
    -5 => 'No Allergy Information Available',
    -6 => 'Unable to Assess'
  },
};

## keep track of drugs we've already looked up, so that multiple calls don't do multiple DB requests
our %cache;

## Method: allow_alg_drug_id_as_med
## Purpose: Determine if a given drug is totally obsoleted
##
## Parameters: 0 - a routed generic ID, with the R prepended
##
## Returns: A boolean indicator
sub allow_alg_drug_id_as_med {
  return 0;
}

## Method: check_if_drug_is_obsolete
##
## Purpose: Determine if a given drug is totally obsoleted
##
## Parameters: 0 - a drug ID (dnum)
##
## Returns: A boolean indicating if the drug is not obsolete
sub check_if_drug_is_obsolete {
  my $self = shift;
  my $drug = shift;

  return ! $self->{'db'}->select_row('select drug_id from vantagerx..ndc_denorm where drug_id=?', $drug)->{'drug_id'};
}

## Method: check_picklist_alt_name
##
## Purpose: Return the name if it is a drug database brand name
##          or ingredient name
##
## Parameters:  0 - name
##
## Returns: name
##
sub check_picklist_alt_name {
  my $self = shift;
  my $name = shift;

  return $self->{'db'}->select_row( '
    SELECT DISTINCT drug_name
    FROM vantagerx.dbo.multum_drug_name
    WHERE drug_name=?',
    $name
  )->{'drug_name'};
}


## Method: check_picklist_alg_name_id
##
## Purpose: Return the name if the name/code is a valid match
##          for the brand name
##
## Parameters:  0 - name
##
## Returns: name
##
sub check_picklist_alg_name_id {
  my $self = shift;
  my $name = shift;
  my $code= shift;

  return $self->{'db'}->select_row( '
    SELECT DISTINCT brand_description
    FROM vantagerx.dbo.ndc_denorm
    WHERE brand_description=? AND drug_id=?',
    $name, $code
  )->{'brand_description'};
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
  my $self = shift;

  return $self->check_picklist_alg_name_id( @_ );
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
  return 'vantagerx';
}

## Method: get_allergies
##
## Purpose: Identify which drugs in the checklist are associated with the Known Allergy being checked
##
## Parameters:
##   0 - classes         - an array ref for allergy classes
##   1 - checklist_drugs - an array ref for drugs to be presented for ordering
##
## Returns:
##   An array of hash references with the allergy info
##
sub get_allergies {
  my ($self, $classes, $checklist_drugs) = @_;

  my $class_list = join ',', (('?') x @{$classes});
  my @drug_codes = keys %{$checklist_drugs}; # component drug codes
  my @parent_codes;
  for my $code ( keys %{$checklist_drugs} ) {
    push @parent_codes, keys %{$checklist_drugs->{$code}}; # parent codes associated with the component
  }

  my @drug_checklist_clause;
  push @drug_checklist_clause, 'alr_category_drug_map.drug_id IN (' . join (',', (('?') x @drug_codes)) . ')' if @drug_codes;
  push @drug_checklist_clause, 'multum_combination_drug.drug_id IN (' . join (',', (('?') x @parent_codes)) . ')' if @parent_codes;

  my $sql = '
    SELECT DISTINCT
      alr_category_class_map.class_id AS class,
      multum_drug_id.drug_id AS drug,
      multum_drug_name.drug_name AS name,
      multum_combination_drug.drug_id AS parent_id
    FROM vantagerx..multum_drug_id
    LEFT JOIN vantagerx..multum_drug_name ON multum_drug_name.drug_synonym_id = multum_drug_id.drug_synonym_id
    LEFT JOIN vantagerx..alr_category_drug_map ON alr_category_drug_map.drug_id = multum_drug_id.drug_id
    LEFT JOIN vantagerx..multum_combination_drug ON multum_combination_drug.member_drug_id = multum_drug_id.drug_id
    LEFT JOIN vantagerx..alr_category_class_map ON alr_category_class_map.alr_category_id = alr_category_drug_map.alr_category_id
    WHERE alr_category_class_map.class_id IN (' . $class_list . ')';
  if (@drug_checklist_clause) {
    $sql .= ' AND (' . join(' OR ', @drug_checklist_clause) . ')';
  }

  my @info;
  my %drug_done;
  while ( my $res = $self->{'db'}->select_rows( $sql, @{$classes}, @drug_codes, @parent_codes ) ) {
  unless ( $drug_done{$res->{'drug'}} ) {
      push @info, { 'class' => $res->{'class'}, 'name' => $res->{'name'}, 'drug' => $res->{'drug'} };
      $drug_done{$res->{'drug'}} = 1;
    }
    if ( $res->{'parent_id'} && ! $drug_done{$res->{'parent_id'}} ) {
      push @info, { 'class' => $res->{'class'}, 'name' => $res->{'name'}, 'drug' => $res->{'parent_id'} };
      $drug_done{$res->{'parent_id'}} = 1;
    }
  }
  return @info;
}

## Method: get_allergy_brand_by_drug_id
##
## Purpose: Get the Allergy Category ID based on a name
##
## Parameters:
##   0 - name
##
## Returns:
##   Allergy Category ID
sub get_allergy_brand_by_drug_id {
  my $self = shift;
  my $sql = "
    SELECT DISTINCT
      brand_description AS brand,
      drug_id
    FROM vantagerx..ndc_denorm
    WHERE drug_id IN ('" . join("','", @_) . "')";
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql ) ) {
    push @info, $res;
  }
  return @info;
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
  my $name = shift;
  my $sql = '
    SELECT
      alr_category_id
    FROM vantagerx..alr_category
    WHERE category_description = ? OR category_description_plural = ?';
  return $self->{'db'}->select_row($sql, $name, $name)->{'alr_category_id'} || 0;
}

## Method: get_allergy_class_by_category
##
## Purpose: Get the Allergy Class based on a dnum
##
## Parameters:
##   0 - drug id
##
## Returns:
##   array of Allergy class(s) associated with the drug cetegory id
sub get_allergy_class_by_category {
  my $self = shift;
  my $cat = shift;
  my $sql = '
    SELECT DISTINCT class_id
    FROM vantagerx..alr_category_class_map
    WHERE alr_category_class_map.alr_category_id=?';
  my @info;
  while ( my $res = $self->{'db'}->select_rows($sql, $cat) ) {
    push @info, $res->{'class_id'};
  }
  return @info;
}

## Method: get_allergy_class_by_drug
##
## Purpose: Get the Allergy Class based on a dnum
##
## Parameters:
##   0 - drug id
##
## Returns:
##   array of Allergy class(s) associated with the drug id
sub get_allergy_class_by_drug {
  my $self = shift;
  my $drug = shift;
  my $sql = '
    SELECT DISTINCT class_id
    FROM vantagerx..alr_category_class_map
      LEFT JOIN vantagerx..alr_category_drug_map ON alr_category_class_map.alr_category_id = alr_category_drug_map.alr_category_id
    WHERE alr_category_drug_map.drug_id=?';
  my @info;
  while ( my $res = $self->{'db'}->select_rows($sql, $drug) ) {
    push @info, $res->{'class_id'};
  }
  return @info;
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
  return $self->{'db'}->select_row('
    SELECT
      class_id
    FROM vantagerx..alr_class
    WHERE class_description = ?',
    $name
  )->{'class_id'} || 0;
}

## Method: get_allergy_drug_id_by_name
##
## Purpose: Get the allergy drug id (dnum) for a brand name or active ingredient name
##
## Parameters: 0 - name
##
## Returns: An array of drug ids
sub get_allergy_drug_id_by_name {
  return get_drug_id_by_name (@_);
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

  my @class_and_cat_list;
  if ($do_pick_list) {
    while (my $res = $self->{'db'}->select_rows("SELECT class,cat,alg_name as name,alt_name FROM ibex..alg_picklist WHERE alg_drug_id='' AND site=?", $pick_list_cs)) {
      $res->{'name'} = _fancy_capitals($res->{'name'});
      push @class_and_cat_list, $res;
    }
  }
  else {
    my $sql = 'select 0 as class, isnull(cat, alr_category_id) as cat, category_description_plural as name, alt_name '
            . 'from vantagerx..alr_category '
            . 'left outer join alg_picklist on alg_picklist.cat = alr_category.alr_category_id '
            . 'where ((cat > 0 and site = ?) or alr_category_id > 0)'
            . 'union '
            . 'select isnull(class, class_id) as class, 0 as cat, class_description as name, alt_name '
            . 'from vantagerx..alr_class '
            . 'full outer join alg_picklist on alg_picklist.class = alr_class.class_id '
            . 'where ((class > 0 and site = ?) or class_id > 0)';

    my %need_fake_class = map { $_ => 1 } keys %{NO_KNOWN_ALLERGIES()};

    while (my $res = $self->{'db'}->select_rows($sql, $pick_list_cs, $pick_list_cs)) {
      $res->{'name'} = _fancy_capitals($res->{'name'});
      push @class_and_cat_list, $res;

      ## if we have the "fake" classes in the PL, we don't need to add them later
      if (exists $need_fake_class{$res->{'class'}}) {
        delete $need_fake_class{$res->{'class'}};
      }
    }

    ## Add any of the "fake" classes here
    foreach my $fake_class (keys %need_fake_class) {
      push @class_and_cat_list, {'class' => $fake_class, 'name' => NO_KNOWN_ALLERGIES()->{$fake_class}};
    }
  }

  return \@class_and_cat_list;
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
##
sub get_allergy_intolerances {
  my $self = shift;
  my $alg_drugs = shift;
  my $checklist_drugs = shift;
  my $checklist_sel =  ' AND ndc_denorm.drug_id IN (' . join ( ',', (('?') x @{$checklist_drugs}) ) . ')' if @{$checklist_drugs};
  my $sql = '
    SELECT DISTINCT
      CASE WHEN multum_combination_drug.member_drug_id IS NULL THEN ndc_denorm.drug_id ELSE multum_combination_drug.member_drug_id END AS cdrug,
      ndc_denorm.brand_description AS brand,
      ndc_denorm.drug_id AS drug
    FROM vantagerx..ndc_denorm
    LEFT JOIN vantagerx..multum_combination_drug ON multum_combination_drug.drug_id = ndc_denorm.drug_id
    WHERE
		  ( multum_combination_drug.member_drug_id IN (' . join ( ',', (('?') x @{$alg_drugs}) ). ')
		    OR ndc_denorm.drug_id IN (' . join ( ',', (('?') x @{$alg_drugs}) ) . ')
			)
			' . $checklist_sel;
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, @{$alg_drugs}, @{$alg_drugs}, @{$checklist_drugs} ) ) {
    push @info, $res;
  }
  return @info;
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

  if ($search_type eq $self->ALLERGY_CLASS() && exists NO_KNOWN_ALLERGIES->{$search_val}) {
    return NO_KNOWN_ALLERGIES->{$search_val};
  }

  my @allergies;
  my @sql_params = ('pc_vantagerx_get_allergy_name', {'type' => $search_type, 'id' => $search_val});

  if (wantarray) {
    while (my $res = $self->{'db'}->select_rows_sp(@sql_params)) {
      push @allergies, $res->{'name'};
    }
    return @allergies;
  }
  else {
    return $self->{'db'}->select_row_sp(@sql_params)->{'name'};
  }
}


## Method: get_allergy_parent_info
##
## Purpose: Find the allergy info associated with a alg_drug_id
##
## Parameters: 0 - alg_drug_id
##
## Returns:  A hash ref containing the drug,med_drug_id,alg_drug_id
sub get_allergy_parent_info {
  my $self = shift;
  my $alg_drug_id = shift;
  return $self->{'db'}->select_row( '
    SELECT TOP 1
      drug_id as drug,
      drug_id as med_drug_id,
      drug_id as alg_drug_id
    FROM vantagerx..ndc_denorm
    WHERE drug_id=?',
    $alg_drug_id
  );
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
  my %parms = (
    'ndcs' => join ( ',', @_ ),
    'no_obsoletes' => 'Y',
  );
  my @info;
  while (my $res = $self->{'db'}->select_rows_sp( 'pc_vantagerx_get_ndc_match', \%parms)) {
    push @info, $res;
  }
  return @info;
}


sub get_barcode_info_by_brand {
  my $self = shift;
  my @info;
  for my $res ( @{ $self->get_drug_info_by_brand(@_) } ) {
    $res->{'code'} = $res->{'multum'};
    push @info, $res;
  }
  return \@info;
}


sub get_barcode_info_by_brand_code {
  my $self = shift;
  my @info;
  for my $res ( @{ $self->get_drug_info_by_brand_formulation_id(@_) } ) {
    $res->{'code'} = $res->{'multum'};
    push @info, $res;
  }
  return \@info;
}


sub get_barcode_info_by_ndc {
  my $self = shift;
  my $ndc = shift;
  my @info;
  for my $res ( @{ $self->get_drug_info_by_ndc([$ndc]) } ) {
    $res->{'code'} = $res->{'multum'};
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

  my ( $sql, @params );
  my $filters = $self->_formulary_filters($formulary);
  my $exact_match = $self->{'org'}->get_field($formulary.'exactmatch') eq 'Y';
  if ($filters) {
    $sql = '
      SELECT DISTINCT
        nd.brand_description AS brand
      FROM ibex..frm';
    if ( $exact_match ) { $sql .= '
      LEFT JOIN vantagerx..ndc_denorm nd ON nd.ndc_code = frm.ndc';
    }
    else { $sql .= '
      LEFT JOIN vantagerx..multum_category_drug_xref cdx ON cdx.drug_id = frm.dnum
      LEFT JOIN vantagerx..ndc_denorm nd ON nd.drug_id = frm.dnum'
    }
    $sql .= '
      WHERE drugcat=? AND site=?';
    $sql .= ' AND ' . $filters if $filters;
    @params = ( $drugcat, $self->{'org'}->get_field('frmcs') );
  }
  else {
    $sql .= '
      SELECT DISTINCT
        brand_description AS brand
      FROM vantagerx..ndc_denorm
      LEFT join vantagerx..multum_category_drug_xref ON multum_category_drug_xref.drug_id = ndc_denorm.drug_id
      WHERE multum_category_id = ?
      ORDER BY brand';
    @params = ( $drugcat );
  }

  my @info;
  while (my $res = $self->{'db'}->select_rows( $sql, @params ) ) {
    push @info, $res->{'brand'};
  }
  return @info;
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
  my @info;
  while (my $res = $self->{'db'}->select_rows( '
    SELECT DISTINCT
      brand_description AS brand
    FROM vantagerx..ndc_denorm
    WHERE main_multum_drug_code = ?
    ORDER BY brand',
    $_[0]
  ) ) {
    push @info, $res;
  }
  return @info;
}

## Method: get_brand_form_id_by_drug_ndc
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_brand_form_id_by_drug_ndc {
  my $self = shift;
	my @ndc_list = @_;

	my $sql = "
    SELECT DISTINCT
			ndc_code as erx_ndc,
			ndc_code as ndc,
      ( brand_description + ' ' + product_strength_description + ' ' + dose_form_description ) as long_brand,
      brand_description as brand,
      main_multum_drug_code as multum,
			drug_id AS drug
    FROM vantagerx..ndc_denorm
    WHERE ndc_code IN (" . join ( ',', map { '?' } keys @ndc_list ) . ')';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, @ndc_list ) ) {
    push @info, $res;
  }
  return @info;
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
  my $search = shift;
  ## escape single-ticks and place square brackets around SQL special characters
  $search =~ s/([%\[\]_])/\[$1\]/g;
  $search .= '%';

  my @info;
  my %brand_done;
  while ( my $res = $self->{'db'}->select_rows( '
    SELECT DISTINCT TOP 80
      brand_description,
      depth=1
    FROM vantagerx..ndc_denorm
    WHERE brand_description LIKE ?
    UNION SELECT DISTINCT TOP  80
      brand_description,
      depth=2
    FROM vantagerx..ndc_denorm
    WHERE brand_description LIKE ?
    UNION SELECT DISTINCT TOP  80
      brand_description,
      depth=3
    FROM vantagerx..ndc_denorm
    WHERE active_ingredient LIKE ?
    order by depth, brand_description',
    $search, $search, $search
  ) ) {
    next if $brand_done{$res->{'brand_description'}};
    $brand_done{$res->{'brand_description'}} = 1;
    push @info, { 'value' => $res->{'brand_description'}, 'key' => $res->{'brand_description'}.'|' };
    last if @info == 80;
  }
  return \@info;
}


## Method: get_categories
##
## Purpose: Get the different categories of drugs
##
## Parameters: name      - The leading portion of a name to match
##             formulary - the ID of the formulary settings group (med or rx)
##
## Returns: An array ref of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          is_cat - a boolean indicating it's a category
##          name - the name for the sub category
##          sub_cat - the sub category
sub get_categories {
  my $self = shift;
  my $opts = shift;

  my ( $filters, $subcat, $name, $formulary );
  if ( $opts ) {
    $name = $opts->{'name'};
    $formulary = $opts->{'formulary'};
    $filters = $formulary ? $self->_formulary_filters($formulary) : '';
  }

  my $exact_match = $self->{'org'}->get_field($formulary.'exactmatch') eq 'Y';
  ## get the category data
  my ( $sql, @sql_params );
  if ( $filters ) {
    $sql = '
      SELECT DISTINCT
        dc1.multum_category_id AS cat,
        UPPER(dc1.category_name) AS name,
        csx.sub_category_id AS sub_cat,
        UPPER(LEFT(dc2.category_name,1))+LOWER(RIGHT(dc2.category_name,LEN(dc2.category_name)-1)) AS sub_cat_name
      FROM ibex..frm
      LEFT JOIN vantagerx..multum_category_drug_xref cdx ON cdx.drug_id = frm.dnum
      LEFT JOIN vantagerx..multum_category_sub_xref csx ON csx.sub_category_id = cdx.multum_category_id
      LEFT JOIN vantagerx..multum_drug_categories dc1 ON dc1.multum_category_id = csx.multum_category_id
      LEFT JOIN vantagerx..multum_drug_categories dc2 ON dc2.multum_category_id = csx.sub_category_id
      WHERE csx.sub_category_id NOT IN (select DISTINCT multum_category_id FROM vantagerx..multum_category_sub_xref)';
    if ( $exact_match ) {
      $sql .= '
        AND frm.site = ? AND csx.sub_category_id = frm.drugcat AND ' . $filters;
    }
    else {
      $sql .= '
        AND frm.site = ? AND dc1.multum_category_id > 0 AND ' . $filters;
   }
    push @sql_params, $self->{'org'}->get_field('frmcs');
  }
  else {
    # No filters applied
    $sql = '
      SELECT DISTINCT
        dc1.multum_category_id AS cat,
        UPPER(dc1.category_name) AS name,
        dc2.multum_category_id AS sub_cat,
        UPPER(LEFT(dc2.category_name,1))+LOWER(RIGHT(dc2.category_name,LEN(dc2.category_name)-1)) AS sub_cat_name
      FROM vantagerx..multum_category_sub_xref csx
      LEFT JOIN vantagerx..multum_drug_categories dc1 ON dc1.multum_category_id = csx.multum_category_id
      LEFT JOIN vantagerx..multum_drug_categories dc2 ON dc2.multum_category_id = csx.sub_category_id
      WHERE csx.sub_category_id NOT IN (select DISTINCT multum_category_id FROM vantagerx..multum_category_sub_xref)';

    if ( $subcat ) {
      $sql .= '
        AND csx.sub_category_id = ?';
      push @sql_params, $subcat;
    }
    if ( $name ) {
      $sql .= '
        AND dc2.category_name LIKE ?';
      push @sql_params, $name . '%';
    }
  }
  $sql .= ' order by name,sub_cat_name';

  my (%cats, %category_list, %is_category, %category_data);
  while (my $res = $self->{'db'}->select_rows($sql, @sql_params)) {
    unless ( $cats{$res->{'cat'}} ) {
      $cats{$res->{'cat'}}->{'cat_info'} = {
        'is_cat' => 1,
        'name' => ucfirst lc $res->{'name'},
        'cat' => $res->{'cat'},
      };
      $cats{$res->{'cat'}}->{'subcats'}  = [];
    }
    push @{ $cats{$res->{'cat'}}->{'subcats'} }, {
      'cat'     => $res->{'cat'},
      'sub_cat' => $res->{'sub_cat'},
      'name'    => ucfirst lc $res->{'sub_cat_name'},
    };
  }
  return {} if $subcat;

  ## sort them by category, then list all of the subcategories beneath the category
  my @sorted_cats;
  foreach my $cat (sort { $cats{$a}->{'cat_info'}->{'name'} cmp $cats{$b}->{'cat_info'}->{'name'} } keys %cats) {
    push @sorted_cats, $cats{$cat}->{'cat_info'}, @{$cats{$cat}->{'subcats'}};
  }
  return \@sorted_cats;
}

## Method: get_categories_by_drug_id
##
## Purpose: Get the different categories of drugs based on drug ids
##
## Parameters: A list of drug ids to look up
##
## Returns: An array ref of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          sub_cat - the sub category
##          drug_id
sub get_categories_by_drug_id {
  my $self = shift;
  my $sql = '
    SELECT
      drug_id,
      c.multum_category_id AS subcat,
      s.multum_category_id AS cat
    FROM vantagerx..multum_category_drug_xref c
    LEFT JOIN vantagerx..multum_category_sub_xref s ON s.sub_category_id = c.multum_category_id
    WHERE drug_id IN (' . join (',', map { '?' } @_) . ')';
  my @info;
  while (my $res = $self->{'db'}->select_rows($sql, @_)) {
    push @info, $res;
  }
  return @info;
}

## Method: get_categories_by_subcat
##
## Purpose: Get the different categories of drugs based on subcats
##
## Parameters: A list of sub_cat ids to look up
##
## Returns: An array ref of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          sub_cat - the sub category
sub get_categories_by_subcat {
  my $self = shift;
  my $sql = '
    SELECT
      s.multum_category_id AS cat,
      c.multum_category_id AS subcat
    FROM vantagerx..multum_drug_categories c
    INNER JOIN vantagerx..multum_category_sub_xref s ON s.sub_category_id = c.multum_category_id
    WHERE sub_category_id IN (' . join ( ',', @_ ) . ')';
  my @info;
  while (my $res = $self->{'db'}->select_rows($sql)) {
    push @info, $res;
  }
  return @info;
}

## Method: get_components
##
## Purpose: Gather component drug ids for the entered drug ids
##
## Parameters: A list of drug ids
##
## Returns: An array of the components associated with the list of drugs
##
sub get_components {
  my $self = shift;
  my $sql = '
    SELECT DISTINCT
			CASE WHEN member_drug_id IS NULL THEN drug_id ELSE member_drug_id END
    FROM vantagerx..multum_combination_drug
    WHERE multum_combination_drug.drug_id IN (' . join (',', (('?') x @_)) . ')';
  my @info = @_; # include the selected drug ids
  while (my $res = $self->{'db'}->select_rows($sql, @_)) { # include component ids
    push @info, $res->{'member_drug_id'};
  }
  return @info;
}

## Method: get_component_info
##
## Purpose: Gather component drug information for the entered drug ids
##
## Parameters: A list of drug ids
##
## Returns: An array of hash refs with the component information associated with the list of drugs
##
sub get_component_info {
  my $self = shift;
  my %parms = (
    'drugs' => join ( ',', @_ ),
  );
  my @info;
  while (my $res = $self->{'db'}->select_rows_sp( 'pc_vantagerx_get_component_info', \%parms)) {
    push @info, $res;
  }
  return \@info;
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
  my $search_site = shift;

  my $sql;
  my @search_parms;
  if ($s_type eq 'pl') {
    $sql = '
      SELECT DISTINCT
        st.ndc,
        st.brand AS name,
        md.main_multum_drug_code as form_id,
        md.drug_id AS drug,
        ni.packaging,
        ni.strength,
        md.dose_form_description as doseform,
        md.route_description as route,
        st.med_dose,
        st.med_unit,
        st.med_route,
        st.med_sched,
        st.alt_name
      FROM ibex..med_picklist AS st
      LEFT JOIN ibex..vantagerx_ndc_info AS ni ON ni.ndc = st.ndc
      LEFT JOIN vantagerx..ndc_denorm AS md ON md.ndc_code = st.ndc
      WHERE ( st.med_name=? OR st.alt_name=? ) AND site=?
      ORDER BY name, doseform, strength';
    @search_parms = ( $search_text, $search_text, $search_site );
  }
  else {
    $sql = '
      SELECT DISTINCT
        ndc_code AS ndc,
        brand_description AS name,
        main_multum_drug_code as form_id,
        drug_id AS drug,
        ni.packaging,
        ni.strength,
        dose_form_description as doseform,
        route_description as route,
        obsolete_date
      FROM vantagerx..ndc_denorm
      LEFT JOIN ibex..vantagerx_ndc_info AS ni ON ni.ndc = ndc_denorm.ndc_code
      WHERE brand_description = ? AND ndc_code = base_ndc
      ORDER BY name, doseform, strength, obsolete_date';
    @search_parms = ( $search_text );
  }
  my @info;
  while (my $res = $self->{'db'}->select_rows( $sql, @search_parms )) {
    push @info, $res;
  }
  return \@info;
}

## Method: get_drc_data
##
## Purpose: Get the Dose Range Check data for user display
##
## Parameters: 0 - name
##
## Returns: Array of hash refs with the table data
sub get_drc_data {
  my $self = shift;
  my $gcnseqno = shift;
  my $sql = '
    SELECT
      main_multum_drug_code,
      type_description,
      age_description,
      weight_description,
      condition1_description,
      renal_description,
      route_description,
      amount_low,
      amount_high,
      unit_dose_abbreviation,
      max_frequency
    FROM vantagerx..drc_denorm WHERE main_multum_drug_code = ?';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $gcnseqno ) ) {
    push @info, $res;
  }
  @info;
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
  return $self->{'db'}->select_row('
    SELECT DISTINCT sub_category_id
    FROM vantagerx..multum_category_sub_xref
    WHERE sub_category_id = ( SELECT multum_category_id FROM vantagerx..multum_drug_categories WHERE category_name = ? )',
    $name
  )->{'sub_category_id'};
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

  return $self->{'db'}->select_row('
    SELECT DISTINCT multum_category_id,*
    FROM vantagerx..multum_category_sub_xref
    WHERE multum_category_id = ( SELECT multum_category_id FROM vantagerx..multum_drug_categories WHERE category_name = ? )',
    $name
  )->{'multum_category_id'};
}

## Method: get_drug_id_by_formulation_id
##
## Purpose: Get the drug id (dnum) for a formulation id (multum number)
##
## Parameters: 0 - a formulation id (multum number)
##
## Returns: A drug id for the formulation id
sub get_drug_id_by_formulation_id {
  my $self = shift;
  my $form_id = shift;

  return $self->{'db'}->select_row('select top 1 drug_id from vantagerx..ndc_denorm where main_multum_drug_code=?', $form_id)->{'drug_id'};
}

## Method: get_drug_id_by_name
##
## Purpose: Get the drug id (dnum) for a brand name or active ingredient name
##
## Parameters: 0 - name
##
## Returns: An array of drug ids
sub get_drug_id_by_name {
  my $self = shift;
  my $name = shift;
  $name =~ s/%/[%]/g;
  $name = '%'.$name.'%';
  my @drugs;
  while ( my $res = $self->{'db'}->select_rows('
    SELECT DISTINCT drug_id
    FROM vantagerx..ndc_denorm
    WHERE brand_description LIKE ? OR active_ingredient LIKE ?',
    $name, $name
  ) ) {
    push @drugs, $res->{'drug_id'};
  }
  @drugs;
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

  my $sql = '
	  select DISTINCT
      brand_description AS brand,
      drug_id AS drug
    FROM vantagerx..ndc_denorm
    WHERE brand_description IN (' . ( join ',', ('?') x @_ ) . ')';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, @_ ) ) {
    push @info, $res;
  }
  @info;
}

## Method: get_drug_info_by_alg_drug_id
##
## Purpose: Get the base drug codes and descriptions for drugs by drug_id
##
## Parameters: an allergy drug id
##
## Returns: An array of hash in the basic denorm table mapping
##
## Note: in Multum, the alg_drug_id, med_drug_id, and drug are all the same
sub get_drug_info_by_alg_drug_id {
  my $self = shift;
  my $alg_drug_id = shift;

  my $sql = "SELECT
      rxn_map.rxcui,
      rxn_map.tty,

      ( nd.brand_description + ' ' + nd.product_strength_description + ' ' + nd.dose_form_description ) as long_brand,

      nd.brand_description AS brand,
      nd.drug_id AS drug,

      nd.brand_description AS med_name,
      nd.drug_id AS med_drug_id,

      nd.brand_description AS alg_name,
      nd.drug_id AS alg_drug_id
    FROM vantagerx.dbo.ndc_denorm nd
		LEFT JOIN vantagerx.dbo.rxn_map ON rxn_map.drug_id = nd.drug_id
    WHERE nd.drug_id=?";

  my @denorm_list;
  while (my $res = $self->{'db'}->select_rows($sql, $alg_drug_id)) {
    push @denorm_list, $res;
  }
  return \@denorm_list;
}

## Method: get_drug_info_by_brand
##
## Purpose: Get the codes and descriptions for drugs by brand
##          with only 1 NDC associated with a brand / multum (doseform/strength)
##          to find all formulations of a drug
##
## Parameters: brand
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_brand {
  my ( $self, $brand, $formulary ) = @_;

  my ($sql, @denorm_list );
  my $filters = $self->_formulary_filters( $formulary );
  my $exact_match = $self->{'org'}->get_field($formulary.'exactmatch') eq 'Y';

  my $where_sql = 'bi.brand=?';
  my @params = ( $brand );
  if ($filters) {
    $filters = ' AND ' . $filters if $filters;
    $where_sql .= '
      AND ni.ndc in (';
    if ( $exact_match ) {
      $where_sql .= '
        SELECT frm.ndc
        FROM ibex..frm
        INNER JOIN ibex..vantagerx_ndc_info ni_1 ON ni_1.ndc = frm.ndc
        INNER JOIN ibex..vantagerx_brand_info bi_1 ON bi_1.base_ndc = ni_1.base_ndc';
    }
    else {
      $where_sql .= '
        SELECT bi_1.base_ndc
        FROM ibex..frm
        LEFT JOIN ibex..vantagerx_brand_info bi_1 ON bi_1.drug = frm.dnum';
    }
    $where_sql .= '
        WHERE bi_1.brand = ? AND site = ?'  . $filters . ' )';
    push @params, $brand, $self->{'org'}->get_field('frmcs');
  } else {
    $where_sql .= ' AND ni.ndc=ni.base_ndc';
  }

  if ( $formulary eq 'rx' ) {
    $where_sql .= '
      AND days_obsolete = ? AND repackaged=?';
    push @params, 0, 'F';
  }

  return $self->_get_drug_info_where( $where_sql, @params );
}


## Method: get_drug_info_by_drug_id
##
## Purpose: Get the base drug codes and descriptions for drugs by drug_id
##
## Parameters: drug id
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_drug_id {
  return get_drug_info_by_alg_drug_id( @_ );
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

  my $res =$self->{'db'}->select_row('SELECT ndc FROM vantagerx_rcopia_mapping WHERE rcopia=?', $rcopia );
  return $self->get_drug_info_by_ndc( [ $res->{'ndc'} ]  )
}


## Method: get_drug_info_by_brand_formulation_id
##
## Purpose: Get the codes and descriptions for drugs by brand
##          with only 1 NDC associated with a brand/multum
##          to find all formulations of a drug
##
## Parameters:
##     1 - brand
##     2 - formulation_id
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_brand_formulation_id {
  my $self = shift;
  my $brand = shift;
  my $formulation_id = shift;

  return $self->_get_drug_info_where('bi.brand=? AND bi.multum=? AND ni.ndc=ni.base_ndc', $brand, $formulation_id);
}

## Method: get_drug_info_by_formulation_id
##
## Purpose: Get the codes and descriptions for drugs by formulation_id
##          for finding equivalent medications.
##
## Parameters: formulation_id
##
## Returns: An array of hash in the basic denorm table mapping
##          with only 1 NDC associated with a brand/multum
sub get_drug_info_by_formulation_id {
  my $self = shift;
  my $form_id = shift;

  return $self->_get_drug_info_where( 'bi.multum=? AND ni.ndc=ni.base_ndc', $form_id );
}

## Method: get_drug_info_by_ndc
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: array of NDC codes
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_ndc {
  my $self = shift;
  my $params = shift;

  my @ndcs = grep { !exists $cache{$_} } @{$params};

  if (@ndcs) {
    $self->_get_drug_info_where( 'ni.ndc IN (' . (join ',', ('?') x @ndcs) . ')', @ndcs );
  }

  return [@cache{@{$params}}];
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
  my %parms = (
    'rcopia_id'   => join ( ',', @_ ),
  );
  my @info;
  while ( my $res = $self->{'db'}->select_rows_sp( 'pc_vantagerx_get_drug_info_by_rcopia_id', \%parms ) ) {
    push @info, $res;
  }
  return @info;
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

  my @params;
  foreach my $ndc (keys %{$alternatives}) {
    my $alternative = $alternatives->{$ndc};
    push @params, $alternative->{'NDCID'}, $alternative->{'BrandName'};
  }
  my $med_where = '( ndc_code=? AND brand_description=? )';
  my $where = '(' . ( join ' OR ', ($med_where) x keys %{$alternatives} ) . ')';
  my $sql = q[
    SELECT DISTINCT
      ndc_code AS ndc,
      ( brand_description + ' ' + product_strength_description + ' ' + dose_form_description ) as long_name,
      ndc_denorm.drug_id AS drug
    FROM vantagerx..ndc_denorm
    WHERE ] . $where;

  my @alternative_list;
  while (my $res = $self->{'db'}->select_rows($sql,@params)) {
    push @alternative_list, $res;
  }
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
  my %parms = (
    'drugs'   => join ( ',', @_ ),
  );
  my @info;
  while ( my $res = $self->{'db'}->select_rows_sp( 'pc_vantagerx_get_drug_interactions', \%parms ) ) {
    push @info, $res;
  }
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
  my $sql = 'SELECT product_strength_description FROM vantagerx..ndc_denorm WHERE ndc_code=?';
  my $res = $self->{'db'}->select_row($sql,@_);
  return $res->{'product_strength_description'};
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
  my %parms = (
    'site'      => $site,
    'drug_ids'  => join ( ',', @_ ),
  );
  my @info;
  while ( my $res = $self->{'db'}->select_rows_sp( 'pc_vantagerx_drugs_in_formulary', \%parms ) ) {
    push @info, $res;
  }
  return @info;
}

## Method: get_formulary_ndc_matches
##
## Purpose: Gather ndc entries to update from the 'formulary_lookup' table
##
## Parameters: 0 - a list of drug IDs (dnum)
##
## Returns: a hash of ndcs from the formulary_match table that the drug IDs belong to
sub get_formulary_ndc_matches {
  my $self = shift;
  my $drug_ids = shift;

  my %match_ndcs;
  if (@{$drug_ids}) {
    my $sql = 'select formulary_match.ndc FROM formulary_match inner join vantagerx..ndc_denorm on ndc_denorm.ndc_code = formulary_match.ndc ' .
           'where drug_id IN(' . join(', ', ('?') x scalar @{$drug_ids}) . ')';
    while (my $res = $self->{'db'}->select_rows($sql, @{$drug_ids})) {
      $match_ndcs{$res->{'ndc'}} = 1;
    }
  }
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

  my $sql = '
    SELECT
      ibex..frm.*,
      (SELECT base_ndc FROM ibex..vantagerx_ndc_info WHERE ndc = frm.ndc) AS base_ndc
    FROM frm
    WHERE site=? AND (ndc IN (' . join(',', ('?') x @{$ndcs}) . ')'
    . ( @{$form_ids} ? (' OR multum IN (' . join(',', ('?') x @{$form_ids}) . ')') : '' )
    . ( @{$drug_ids}   ? (' OR dnum IN ('   . join(',', ('?') x @{$drug_ids})   . ')') : '' )
    . ')';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $self->{'org'}->get_field('frmcs'), @{$ndcs}, @{$form_ids}, @{$drug_ids} ) ) {
    push @info, $res;
  }
  return \@info;
}

## Method: get_generic_name
##
## Purpose: Get the generic name for a drug
##
## Parameters: 0 - a drug ID (dnum)
##
## Returns: The generic name for a drug
sub get_generic_name {
  my $self = shift;
  my $drug_id = shift;

  my $sql = 'SELECT multum_drug_name.drug_name '
          . 'FROM vantagerx..multum_drug_name inner join vantagerx..multum_drug_id ON multum_drug_name.drug_synonym_id = multum_drug_id.drug_synonym_id '
          . 'WHERE drug_id = ?';

  return $self->{'db'}->select_row($sql, $drug_id)->{'drug_name'};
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
  return $self->{'db'}->select_row('
    SELECT int_description
    FROM vantagerx..int_interaction_description
    WHERE int_id=?',
    $id
  )->{'int_description'};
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
  my $search_site = shift;

  my $sql;
  my @search_parms;
  if ($s_type eq 'pl') {
    $sql = '
      SELECT DISTINCT
        alg_name AS name,
        alg_drug_id AS drug,
        alt_name,
        class,
        cat,
        reaction,
        severity,
        source
      FROM ibex..alg_picklist
      WHERE ( alg_name=? OR alt_name=? ) AND site=?
      ORDER BY name';
    @search_parms = ( $search_text, $search_text, $search_site );
  }
  else {
    $sql = '
      SELECT DISTINCT
        brand_description AS name,
        drug_id AS drug
      FROM vantagerx..ndc_denorm
      WHERE brand_description = ?
      ORDER BY name';
    @search_parms = ( $search_text );
  }
  my @info;
  while (my $res = $self->{'db'}->select_rows( $sql, @search_parms )) {
    push @info, $res;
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
  return $self->{'db'}->select_row_sp(
    'pc_vantagerx_get_ndc_by_brand',
    [ $brand, $self->{'org'}->get_field('frmcs') ]
  )->{'ndc'};
}


## Method: get_leaflet
##
## Purpose: built a leaflet from the Patient Education Module
##
## Parameters: 0 - drug info
##
## Returns:    filename of the generated leaflet
sub get_leaflet {
  my $self  = shift;
  my $ndc = shift;
	my $language = shift || 'a1';

	my $drug_id = $self->{'db'}->select_row('SELECT TOP 1 drug_id FROM vantagerx..ndc_denorm WHERE ndc_code = ?', $ndc)->{'drug_id'};
  open my $tx, '<', $self->{'org'}->get_field('root')."/exit/leaflets/$drug_id$language.txt";
	my @leaflet = <$tx>;
	close $tx;
	return @leaflet;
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
  my $self           = shift;
  my $brand = shift;
  my $formulation_id = shift;
  return $self->{'db'}->select_row_sp(
    'pc_vantagerx_get_ndc_by_brand_formulation_id',
    [ $brand, $formulation_id, $self->{'org'}->get_field('frmcs') ]
  )->{'ndc'};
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

  return $self->{'db'}->select_row_sp(
    'pc_vantagerx_get_ndc_by_formulation_id',
    [ $formulation_id, $self->{'org'}->get_field('frmcs') ]
  )->{'ndc'};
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

  my $sql = 'SELECT ndc_denorm.ndc_code '
          . 'FROM vantagerx..ndc_denorm inner join vantagerx..rxn_ndc_rxcui ON ndc_denorm.ndc_code = rxn_ndc_rxcui.ndc '
          . "WHERE rxn_ndc_rxcui.rxcui = ? and (brand_description = ? or brand_description + ' ' + product_strength_description + " #packaging_info +
          . " ' ' + dose_form_description = ?)";

  return $self->{'db'}->select_row($sql, $rxcui, $drug_name, $drug_name)->{'ndc'};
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

  my $sql = '
    SELECT DISTINCT
      brand_description AS med_name,
      drug_id AS med_drug_id,
      brand_description as alg_name,
      drug_id as alg_drug_id
    FROM vantagerx..ndc_denorm
    WHERE brand_description = ?
    ORDER BY alg_name';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $med_name ) ) {
    push @info, $res;
  }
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

  my $sql = '
    SELECT DISTINCT
      0 AS class,
      alr_category.alr_category_id AS cat,
      category_description_plural AS alg_name
    FROM vantagerx..alr_category
    LEFT JOIN vantagerx..alr_category_class_map on alr_category_class_map.alr_category_id = alr_category.alr_category_id
    WHERE category_description_plural = ?
    UNION
    SELECT DISTINCT
      class_id as class,
      0 AS cat,
      class_description AS alg_name
    FROM vantagerx..alr_class
    WHERE class_description = ?';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $name, $name ) ) {
    push @info, $res;
  }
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

  my $sql = '
    SELECT * FROM ibex..alg_picklist
    WHERE site=?
      AND (
        alg_drug_id IN (
          SELECT distinct member_drug_id
          FROM vantagerx..multum_combination_drug
          WHERE drug_id IN (
            SELECT distinct drug_id
            FROM vantagerx..ndc_denorm
            WHERE brand_description = ?
          )
        )
        OR
        alg_drug_id IN (
          SELECT TOP 1 drug_id
          FROM  vantagerx..ndc_denorm
          WHERE brand_description = ?
        )
      )';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $site, $search, $search ) ) {
    push @info, $res;
  }
  return @info;
}

## Method: get_picklist_med_add
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_picklist_med_add {
  my $self = shift;
  my $sel = shift;

  my $field = $sel =~ /^\d*$/ ? 'ndc_code' : 'ndc=base_ndc AND brand_description';
  my $sql = '
    SELECT DISTINCT
      ndc_code AS ndc,
      ndc_denorm.drug_id AS med_drug_id,
      brand_description AS brand,
      brand_description AS med_name,
      ni.packaging,
      ni.strength,
      dose_form_description AS dose,
      route_description AS route,
      obsolete_date
    FROM vantagerx..ndc_denorm
    LEFT JOIN ibex..vantagerx_ndc_info AS ni ON ni.ndc = ndc_denorm.ndc_code
    WHERE ' . $field . ' = ?
    ORDER BY obsolete_date,brand,dose,strength';
  my @info;
  my %done;
  while ( my $res = $self->{'db'}->select_rows( $sql, $sel ) ) {
    push @info, $res;
  }
  return @info;
}

## Method: get_picklist_med_find
##
## Purpose: Get the data for a picklist entry using the supplied NDC or med name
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
    $field = 'med_picklist.ndc = ? OR alt_name';
  }
  else {
    $field = 'med_name = ? OR alt_name';
  }

  my $sql = '
    SELECT DISTINCT
      med_picklist.*,
      ni.packaging,
      ni.strength,
      dose_form_description AS dose,
      route_description AS route
    FROM ibex..med_picklist
    LEFT JOIN ibex..vantagerx_ndc_info AS ni ON ni.ndc = med_picklist.ndc
    LEFT JOIN vantagerx..ndc_denorm ON ndc_denorm.ndc_code = med_picklist.ndc
    WHERE site = ? AND (' . $field . ' = ?)
    ORDER BY brand,dose,strength';
    my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $site, $sel, $sel ) ) {
    push @info, $res;
  }
  return @info;
}


## Method: get_picklist_ndc_by_ndc_match
##
## Purpose: Get the ndc from the med_picklist where the entered ndc
##          is for the a drug with the same brand name / formulation
##
## Parameters: ndc
##
## Returns: the matched ndc or the entered ndc
sub get_picklist_ndc_by_ndc_match {
  my $self = shift;
  my $site = shift;
  my $ndc  = shift;
  my @sql_params = (
    'pc_vantagerx_get_ndc_match',
    { 'ndcs'    => $ndc,
      'pl_site' => $site,
      'no_obsoletes' => '',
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

  ## Find the routes
  ## We need to get the various injectable routes for DRC (concept_id = 8)
  ##
  ## BIG IMPORTANT NOTE: Not using placeholders here because weird things can happen with UNION in DBI
  my $sql = "SELECT vantagerx..drc_nomenclature.nomenclature_id as route_code, nomenclature_description as route_description
             FROM vantagerx..drc_nomenclature
             INNER JOIN vantagerx..drc_case_map ON drc_nomenclature.nomenclature_id = drc_case_map.nomenclature_id
             WHERE drc_case_map.concept_id = 8
             UNION
             SELECT route_code, route_description
             FROM vantagerx..multum_product_route
             WHERE multum_product_route.route_description <> 'injectable'";

  my %drug_routes;
  while (my $res = $self->{'db'}->select_rows($sql)) {
    $res->{'route_description'} =~ s/\b(\w+)\b/ucfirst($1)/ge;
    $drug_routes{$res->{'route_code'}} = $res->{'route_description'};
    $route_code{$res->{'route_description'}} = $res->{'route_code'};
  }

  return \%drug_routes;
}

## Method: get_route_id_by_description
##
## Purpose: Use a cached route code or get the route code associated with a description
##
## Parameters: 1) route description
##
## Returns: Either the route code or the description when there is no code
sub get_route_id_by_description {
  my $self = shift;
  my $route = shift;

  unless ( $route_code{$route} ) {
    my $sql = '
      SELECT route_code
      FROM vantagerx..multum_product_route
      WHERE multum_product_route.route_description=?';
    $route_code{$route} = $self->{'db'}->select_row( $sql, $route )->{'route_code'} || $route;
  }
  return return $route_code{$route};
}

## Method: get_warnings_and_effects
##
## Purpose: Get the text of the warnings and effects for a drug list
##
## Parameters: 0 - A list of drugs to get the warnings/effects for
##
## Returns: A hash ref of the warnings and effects for the drugs
sub get_warnings_and_effects {
  my $self = shift;
  my @drug_ids = @_;

  my $sql = 'select syst_name as side_effect_name, severity_desc as warning_name, clinical_text, drug_id from '
          . 'vantagerx..xp_clinical_text_xref left join vantagerx..xp_clinical_text on xp_clinical_text_xref.text_id = xp_clinical_text.text_id '
          . 'left join vantagerx..multum_severity on multum_severity.severity_id = xp_clinical_text_xref.severity_id '
          . 'left join vantagerx..multum_syst_id on xp_clinical_text_xref.syst_id = multum_syst_id.syst_id '
          . 'where drug_id in (' . (join ',', ('?') x @drug_ids) . ')';

  ## There is a specific sort order, but we also want to have the warnings before the side effects
  $sql .= ' order by display_order, case when xp_clinical_text_xref.severity_id IS null then 1 else 0 end';

  my %warnings;
  while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
    state $title;

    ## The warning name should take priority over the side effect name
    ## Default to Additional Info if we don't have a name
    $res->{'side_effect_name'} ||= 'Additional Info';
    my $temp_title = $res->{'warning_name'} || $res->{'side_effect_name'};
    if ($temp_title ne $title) {
      $title = $temp_title;
      push @{$warnings{$res->{'drug_id'}}}, {
        'warning_name' => $res->{'warning_name'},
        'side_effect_name' => $res->{'side_effect_name'},
        'text' => [$res->{'clinical_text'}],
      };
    }
    else {
      if (defined @{$warnings{$res->{'drug_id'}}} ) {
        push @{$warnings{$res->{'drug_id'}}->[-1]->{'text'}}, $res->{'clinical_text'};
      }
    }
  }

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
  return 1;
}

## Method: has_picklist
##
## Purpose: identify support for allergy/current med picklists
##
## Parameters: none
##
## Returns: valus for true
sub has_picklist {
  return 1;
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
  my @drug_ids = grep { $_ ne 'ft' } @_;

  my $sql = 'select distinct drug_id from vantagerx..xp_clinical_text_xref';

  if (@drug_ids) {
    $sql .= ' where drug_id in (' . (join ',', ('?') x @drug_ids) . ')';
  }

  my %has_we;
  while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
    $has_we{$res->{'drug_id'}} = 'Y';
  }
  return \%has_we;
}

## Method: main_drug_code_mnemonic
##
## Purpose: Return the US NDC (National Drug Code) mnemonic
##
## Parameters: n/a
##
## Returns: 'NDC'
sub main_drug_code_mnemonic {
  return 'NDC';
}

## Method: _fancy_capitals
##
## Purpose: Capitalize the first letter of every word in a string
##
## Parameters: 0 - a string that needs the words capitalized
##
## Returns: a string
sub _fancy_capitals {
  my $value = shift;
  $value =~ s/(\w+)/\u\L$1/g;
  return $value;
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

  my $sql = q[
    SELECT DISTINCT
      rnr.rxcui,

      ni.ndc AS ndc,

      bi.long_brand,
      bi.multum,

      bi.brand,
      bi.drug,

      bi.brand AS med_name,
      bi.drug AS med_drug_id,

      bi.brand AS alg_name,
      bi.drug AS alg_drug_id,

      bi.active,

      ni.base_ndc,
      ni.packaging,
      ni.strength,
      bi.dose_form,
      bi.route,

      bi.dea_schedule,
      bi.rx_otc,
      ni.days_obsolete,

      case
        when days_obsolete > 0 then 'Y'
        else 'N'
      end as obsolete,
      bi.generic,

      drugcat,
      druggroup

    FROM ibex..vantagerx_ndc_info AS ni
    LEFT JOIN ibex..vantagerx_brand_info AS bi ON bi.base_ndc = ni.base_ndc
    LEFT JOIN vantagerx..rxn_ndc_rxcui rnr ON rnr.ndc = ni.ndc
    WHERE ] . $where;

  my (%ndc_denorm, @denorm_list, %ndc_actives);
  while (my $res = $self->{'db'}->select_rows($sql, @_)) {
    push @denorm_list, $res;
    $cache{$res->{'ndc'}} = $res;
  }

  return \@denorm_list;
}

## Method: update_ibex_drug_category
##
## Parameters: 'get' or 'add'
##
## Returns:
##
sub update_ibex_drug_category {
  my $self = shift;
  my $action = shift;
  my $site = $self->{'org'}->site();
  if ($action eq 'new') {
    my @gets;
    while (my $res = $self->{'db'}->select_rows('
      SELECT DISTINCT
        csx.multum_category_id AS id,
        UPPER(LEFT(dc.category_name,1))+LOWER(RIGHT(dc.category_name,LEN(dc.category_name)-1)) as name
      FROM vantagerx..multum_category_sub_xref csx
      LEFT JOIN vantagerx..multum_drug_categories dc ON dc.multum_category_id =csx.multum_category_id
      WHERE csx.multum_category_id NOT IN (SELECT id FROM ibex..idx  WHERE site=? AND type=? AND misc=?)',
       $site, 'BC', 'M'
    ) ) {
      push @gets, $res;
    }
    return @gets;
  }
  elsif ($action eq 'add') {
    $self->{'db'}->execute( "
      INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 )
        SELECT DISTINCT 'BC', $site, csx.multum_category_id, 'I', UPPER(LEFT(dc.category_name,1))+LOWER(RIGHT(dc.category_name,LEN(dc.category_name)-1)), 'M' , '', '', ''
        FROM vantagerx..multum_category_sub_xref csx
        LEFT JOIN vantagerx..multum_drug_categories dc ON dc.multum_category_id =csx.multum_category_id
        WHERE csx.multum_category_id NOT IN (SELECT id FROM ibex..idx WHERE site=? AND type=? AND misc=?)",
        $site, 'BC', 'M' );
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
  $self->{'db'}->execute( 'DELETE FROM ibex..idx WHERE type = ? AND site = ?', 'BC', $self->{'org'}->site() );
  $self->{'db'}->execute( "
    INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 )
      VALUES ( 'BC', $site, '000', 'A', 'Other', 'M', '', '', '' )" );
  $self->{'db'}->execute( "
    INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 )
      SELECT DISTINCT 'BC', $site, csx.multum_category_id, 'A', UPPER(LEFT(dc.category_name,1))+LOWER(RIGHT(dc.category_name,LEN(dc.category_name)-1)), 'M' , '', '', ''
      FROM vantagerx..multum_category_sub_xref csx
      LEFT JOIN vantagerx..multum_drug_categories dc ON dc.multum_category_id =csx.multum_category_id" );
}

sub vendor_name {
  return 'Multum VantageRX';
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
    "SELECT distinct $top rxl.*, csa_schedule AS dea_schedule, md.gbo as generic, case when otc_status = 'T' then 'O' else 'R' end as rx_otc
     FROM $formulary_match rxl LEFT JOIN vantagerx..ndc_denorm AS md ON md.ndc_code=rxl.ndc
     WHERE rxl.usr = $user $cat_clause AND rxl.ndc IS NOT NULL AND rxl.site = $site AND rxl.type = '$type' $sql_formulary";
  $sql .= $top ? ' AND rxl.usage > 0 ORDER BY rxl.usage DESC' : ' ORDER BY rxl.usage DESC';

  while (my $rxl = $self->{'db'}->select_rows($sql)) {
    push @RXL_INFO, $rxl;
  }

  ## grab the free text meds if type is 'M' and $top is undefined so free text meds
  ## are always listed in the Med SVC quick list even when restrictions are set
  if ( $type eq 'M' && !$top && $sql_formulary ) {
    while (my $ft = $self->{'db'}->select_rows('SELECT * FROM rxl WHERE site=? AND usr=? AND type=? AND ndc=?', $site, $user, $type, 'ft')) {
      push @RXL_INFO, $ft;
    }
  }

  return \@RXL_INFO;
}

1;
