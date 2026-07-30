use strict;

## Package: IBEX::DrugDB::FDB
##
## Purpose: Methods to get data from the FDB drug database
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
##          _get_drug_info_where
##          _get_filtered_quick_list_data
##
## Tests:

package IBEX::DrugDB::FDB;

use feature 'state';
use parent 'IBEX::DrugDB';

our %cached_meds;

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
## Parameters: 0 - a routed generic ID, with the R prepended
##
## Returns: A boolean indicating if the drug is not obsolete
sub check_if_drug_is_obsolete {
  my $self = shift;
  my $drug = shift;

  return ! $self->{'db'}->select_row('select PC_ROUTED_GEN_ID from fdb..fdb_brand_name where PC_ROUTED_GEN_ID=?', $drug)->{'PC_ROUTED_GEN_ID'};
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
  my $self = shift;

  my %parms = (
    'name'  => $_[0],
  );
  return $self->{'db'}->select_row_sp( 'pc_check_fdb_picklist_alt_name', \%parms )->{'name'};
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
  my ($self, $name, $id) = @_;

  my %parms = (
    'name'  => $name,
    'id'    => $id,
  );
  my $info = $self->{'db'}->select_row_sp( 'pc_check_fdb_picklist_alg_name_id', \%parms );
  my $alg_id  = $id =~ /^\d+$/ ? substr('00000'.$id, -6) : '';
  return ( $info->{'name'}, $alg_id );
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
  my $name = shift;
  my $code= shift;

  return $self->{'db'}->select_row( '
    SELECT DISTINCT med_name AS name
    FROM ibex..fdb_allergy_name
    WHERE med_name = ? AND PC_MED_NAME_ID = ?',
    $name, $code
  )->{'name'};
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
  return 'fdb';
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
  my @hic_codes = keys %{$checklist_drugs}; # component drug codes
  my @gen_codes;
  for my $hic ( @hic_codes ) {
    push @gen_codes, keys %{$checklist_drugs->{$hic}}; # parente codes associated with the component
  }

  my $drug_checklist;
  $drug_checklist  = ' AND RDAMXHC0_HIC_ALRGN_XSENSE_LINK.HIC_SEQN IN (' . join (',', (('?') x @hic_codes)) . ')' if @hic_codes;
  $drug_checklist .= ' AND fdb_brand_name.PC_ROUTED_GEN_ID IN ( ' . join (',', (('?') x @gen_codes)) . ')' if @gen_codes;
  my $sql = q[
    SELECT DISTINCT
      RDAMXHC0_HIC_ALRGN_XSENSE_LINK.DAM_ALRGN_XSENSE AS class,
      RIGHT('00000' + cast(RDAMXHC0_HIC_ALRGN_XSENSE_LINK.HIC_SEQN as varchar), 6) AS drug,
      RHICD5_HIC_DESC.HIC_DESC AS name,
      fdb_brand_name.PC_ROUTED_GEN_ID
    FROM fdb..RDAMXHC0_HIC_ALRGN_XSENSE_LINK
    LEFT JOIN fdb..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RDAMXHC0_HIC_ALRGN_XSENSE_LINK.HIC_SEQN
    LEFT JOIN fdb..RHICL1_HIC_HICLSEQNO_LINK ON RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN = RDAMXHC0_HIC_ALRGN_XSENSE_LINK.HIC_SEQN
    LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO = RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO
    LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.GCN_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO
    LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMIID1_MED.MEDID
    WHERE RDAMXHC0_HIC_ALRGN_XSENSE_LINK.DAM_ALRGN_XSENSE IN (] . $class_list . ')' . $drug_checklist;
  my ( @info, %drug_done );
  while ( my $res = $self->{'db'}->select_rows( $sql, @{$classes}, @hic_codes, @gen_codes ) ) {
    unless ( $drug_done{$res->{'drug'}} ) {
      push @info, { 'class' => $res->{'class'}, 'drug' => $res->{'drug'}, 'name' => $res->{'name'}, };
      $drug_done{$res->{'drug'}} = 1;
    }
    unless ( $drug_done{$res->{'PC_ROUTED_GEN_ID'}} ) {
      push @info, { 'class' => $res->{'class'}, 'drug' => $res->{'PC_ROUTED_GEN_ID'}, 'name' => $res->{'name'}, } if $res->{'PC_ROUTED_GEN_ID'};
      $drug_done{$res->{'PC_ROUTED_GEN_ID'}} = 1;
    }
  }
  return @info;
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
  my $sql = "
    SELECT DISTINCT
      brand_name AS brand,
      PC_ROUTED_GEN_ID AS drug_id
    FROM ibex..fdb_brand_name
    WHERE PC_ROUTED_GEN_ID IN ('" . join("','", @_) . "')";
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
  return $self->{'db'}->select_row('
    select distinct
      DAM_ALRGN_GRP
    from fdb..RDAMAGD1_ALRGN_GRP_DESC
    where DAM_ALRGN_GRP_DESC = ?',
    $name
  )->{'DAM_ALRGN_GRP'} || 0;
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
  my $sql = '
    SELECT RDAMGX0_ALRGN_GRP_XSENSE_LINK.DAM_ALRGN_XSENSE
    FROM fdb..RDAMGX0_ALRGN_GRP_XSENSE_LINK
    WHERE RDAMGX0_ALRGN_GRP_XSENSE_LINK.DAM_ALRGN_GRP=?';
  my @info;
  while ( my $res = $self->{'db'}->select_rows($sql, $cat) ) {
    push @info, $res->{'DAM_ALRGN_XSENSE'};
  }
  return @info;
}

# Method: get_allergy_class_by_drug
##
## Purpose: Get the Allergy Class based on a HIC
##
## Parameters:
##   0 - drug id
##
## Returns:
##   array of Allergy class(s) associated with the drug is
##
sub get_allergy_class_by_drug {
  my $self = shift;
  my $drug = shift;
  my @components = $self->get_components( $drug );
  my $sql = '
    SELECT * from fdb..RDAMXHC0_HIC_ALRGN_XSENSE_LINK
    WHERE HIC_SEQN in (' . join (',', (('?') x @components)) . ')';
  my @info;
  while ( my $res = $self->{'db'}->select_rows($sql, @components) ) {
    push @info, $res->{'DAM_ALRGN_XSENSE'};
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
    select DAM_ALRGN_XSENSE
    from fdb..RDAMCSD1_XSENSIT_ALLERGY_DESC
    where DAM_ALRGN_XSENSE_DESC = ?',
    $name
  )->{'DAM_ALRGN_XSENSE'} || 0;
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
  my $sql = q[
    select PC_ROUTED_GEN_ID as alg_drug_id
      from ibex..fdb_brand_name
      where brand_name = ?
    union select PC_HICL_SEQNO as alg_drug_id
      from ibex..fdb_allergy_name
      where allergy_name = ?
    union select PC_MED_NAME_ID as alg_drug_id
      from ibex..fdb_allergy_name
      where med_name = ?
    union select RIGHT('00000' + cast(HIC_SEQN as varchar), 6) as alg_drug_id
      from fdb..RHICD5_HIC_DESC
      where HIC_DESC = ?
    union select RIGHT('00000' + cast(HIC_ROOT as varchar), 6) as alg_drug_id
      from fdb..RHICD5_HIC_DESC
      where HIC_DESC = ?];
  while ( my $res = $self->{'db'}->select_rows($sql, $name, $name, $name, $name, $name) ) {
    push @info, $res->{'alg_drug_id'};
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

  my @class_and_cat_list;
  if ($do_pick_list) {
    while (my $res = $self->{'db'}->select_rows("SELECT class,cat,alg_name as name,alt_name FROM ibex..alg_picklist WHERE alg_drug_id='' AND site=?", $pick_list_cs)) {
      push @class_and_cat_list, $res;
    }
  }
  else {
    my $sql = 'select 0 as class, isnull(cat, DAM_ALRGN_GRP) as cat, DAM_ALRGN_GRP_DESC as name, alt_name '
            . 'from fdb..RDAMAGD1_ALRGN_GRP_DESC '
            . 'left outer join alg_picklist on alg_picklist.cat = RDAMAGD1_ALRGN_GRP_DESC.DAM_ALRGN_GRP '
            . 'where ((cat > 0 and site = ?) or DAM_ALRGN_GRP > 0)'
            . 'union '
            . 'select isnull(class, DAM_ALRGN_XSENSE) as class, 0 as cat, DAM_ALRGN_XSENSE_DESC as name, alt_name '
            . 'from fdb..RDAMCSD1_XSENSIT_ALLERGY_DESC '
            . 'full outer join alg_picklist on alg_picklist.class = RDAMCSD1_XSENSIT_ALLERGY_DESC.DAM_ALRGN_XSENSE '
            . 'where ((class > 0 and site = ?) or DAM_ALRGN_XSENSE > 0)';

    while (my $res = $self->{'db'}->select_rows($sql, $pick_list_cs, $pick_list_cs)) {
      push @class_and_cat_list, $res;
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
sub get_allergy_intolerances {
  my $self = shift;
  my $alg_components = shift;
  my $checklist_drugs = shift;
  my @drugs = map { int substr $_, 1 } @{$checklist_drugs};
  my $checklist_sel = ' AND RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.ROUTED_GEN_ID IN (' . join(',', (('?') x @drugs ) ) . ')' if @drugs;
  my $sql = q[
    SELECT DISTINCT
      'R' + RIGHT('0000000' + cast(RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.ROUTED_GEN_ID as varchar), 8) AS drug,
      fdb_brand_name.brand_name AS brand,
      RIGHT('00000' + cast(RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN as varchar), 6) AS cdrug,
      'N' as croot,
      RIGHT('00000' + cast(RHICD5_HIC_DESC.HIC_ROOT as varchar), 6) AS c_root
    FROM fdb..RHICL1_HIC_HICLSEQNO_LINK
    LEFT JOIN fdb..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN
    LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO = RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO
    LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.GCN_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO
    LEFT JOIN fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK ON RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
    LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMIID1_MED.MEDID
    WHERE
      ( RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN IN (] . join(',', (('?') x @{$alg_components} ) ) . ')
        OR RHICD5_HIC_DESC.HIC_ROOT IN (' . join(',', (('?') x @{$alg_components} ) ) . ')
      )
      AND fdb_brand_name.brand_name IS NOT NULL' . $checklist_sel;
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, @{$alg_components}, @{$alg_components}, @drugs ) ) {
    push @info, $res;
    if ( $res->{'cdrug'} ne $res->{'c_root'} ) {
      my %croot = %{$res};
      $croot{'cdrug'} = $res->{'c_root'};
      $croot{'croot'} = 'Y';
      push @info, \%croot;
    }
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

  my @allergies;
  my @sql_params = ('pc_fdb_get_allergy_name', {'type' => $search_type, 'id' => $search_val});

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
## Returns: A hash ref containing the drug,med_drug_id,alg_drug_id
sub get_allergy_parent_info {
  my $self = shift;
  my $alg_drug_id = shift;
  my $res = $self->{'db'}->select_row( '
    SELECT TOP 1
      PC_ROUTED_GEN_ID as drug,
      fdb_allergy_name.PC_MED_NAME_ID as med_drug_id,
      PC_HICL_SEQNO as alg_drug_id
    FROM ibex..fdb_brand_name
    LEFT JOIN ibex..fdb_allergy_name ON fdb_allergy_name.MEDID = fdb_brand_name.MEDID
    WHERE PC_ROUTED_GEN_ID=? OR fdb_allergy_name.PC_MED_NAME_ID=? OR PC_HICL_SEQNO=?',
    $alg_drug_id, $alg_drug_id, $alg_drug_id
  );
  return $res;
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
  while (my $res = $self->{'db'}->select_rows_sp( 'pc_fdb_get_ndc_match', \%parms)) {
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
        fbn.brand_name AS brand
      FROM ibex..frm';
    if ( $exact_match ) { $sql .= '
      LEFT JOIN ibex..fdb_ndc_info fni ON fni.ndc = frm.ndc
      LEFT JOIN ibex..fdb_brand_name fbn ON fbn.MEDID = fni.MEDID';
    }
    else { $sql .= '
      LEFT JOIN ibex..fdb_brand_name fbn ON fbn.PC_ROUTED_GEN_ID = frm.dnum';
    }
    $sql .= '
      WHERE drugcat=? AND site=?
        AND ' . $filters;
    @params = ( $drugcat, $self->{'org'}->get_field('frmcs') );
  }
  else {
    $sql = '
      SELECT DISTINCT
        brand_name AS brand
      FROM ibex..fdb_ndc_info ni
      LEFT JOIN ibex..fdb_brand_name fbn ON fbn.MEDID = ni.medid
      LEFT JOIN fdb..RETCNDC0_ETC_NDC en ON en.NDC = ni.ndc
      WHERE ETC_ID = ?';
    @params = ( $drugcat );
  }

  if ( $self->{'has_erx'} && $formulary eq 'rx' ) {
    $sql .= '
      AND erx_search = ?';
    push @params, 1;

  }

  $sql .= '
    ORDER BY brand';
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
      brand_name AS brand
    FROM fdb..RMINDC1_NDC_MEDID
    LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMINDC1_NDC_MEDID.MEDID
    LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
    WHERE GCN_SEQNO = ?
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

	my $sql = '
    SELECT DISTINCT
			RMINDC1_NDC_MEDID.NDC AS erx_ndc,
			RMINDC1_NDC_MEDID.NDC AS ndc,
      RNDC14_NDC_MSTR.LN as long_name,
      long_brand_name as long_brand,
      brand_name as brand,
      RMIID1_MED.GCN_SEQNO as multum,
      fdb_brand_name.PC_ROUTED_GEN_ID as drug
    FROM fdb..RMINDC1_NDC_MEDID
    LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
    LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMINDC1_NDC_MEDID.MEDID
    LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
    WHERE RMINDC1_NDC_MEDID.NDC IN (' . join ( ',', map { '?' } keys @ndc_list ) . ')';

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
    SELECT DISTINCT TOP  80
      brand_name,
      depth=1
    FROM ibex..fdb_brand_name
    WHERE brand_name LIKE ?
    UNION SELECT DISTINCT TOP  80
      brand_name,
      depth=2
    FROM ibex..fdb_brand_name
    WHERE brand_name LIKE ?
    UNION SELECT DISTINCT TOP  80
      brand_name,
      depth=3
    FROM ibex..fdb_brand_name
    LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = fdb_brand_name.MEDID
    LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
    LEFT JOIN fdb..RHICL1_HIC_HICLSEQNO_LINK ON RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO
    LEFT JOIN fdb..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN
    WHERE HIC_DESC LIKE ?
    order by depth, brand_name',
    $search, $search, $search
  ) ) {
    next if $brand_done{$res->{'brand_name'}};
    $brand_done{$res->{'brand_name'}} = 1;
    push @info, { 'value' => $res->{'brand_name'}, 'key' => $res->{'brand_name'}.'|' };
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
#
## Returns: An array ref of hash refs with the following:
##          cat - the category the sub category belongs to (0 for categories)
##          is_cat - a boolean indicating it's a category
##          name - the name for the class (category) or cat (sub category)
##          sub_cat - the sub category
sub get_categories {
  my $self = shift;
  my $opts = shift;

  my ( $filters, $name, $formulary, $subcat );
  if ( $opts ) {
    $name = $opts->{'name'};
    $formulary = $opts->{'formulary'};
    $subcat = $opts->{'subcat'};
    $filters = $self->_formulary_filters($formulary);
  }

  ## get the category data
  my ( $sql, @sql_params );
  if ( $filters ) {
    $sql = '
      SELECT DISTINCT
        ei1.ETC_ULTIMATE_PARENT_ETC_ID AS cat,
        ei2.ETC_NAME AS name,
        ei1.ETC_ID as sub_cat,
        ei1.ETC_NAME as sub_cat_name
      FROM ibex..frm
      LEFT JOIN fdb..RETCTBL0_ETC_ID ei1 ON ei1.ETC_ID = frm.drugcat
      INNER JOIN fdb..RETCTBL0_ETC_ID ei2 ON ei2.ETC_ID=ei1.ETC_ULTIMATE_PARENT_ETC_ID
      LEFT JOIN fdb..RETCNDC0_ETC_NDC en ON en.NDC = frm.ndc
      LEFT JOIN ibex..fdb_ndc_info fni ON fni.ndc = frm.NDC
      LEFT JOIN ibex..fdb_brand_name fbn ON fbn.MEDID = fni.MEDID
      WHERE fni.ndc IS NOT NULL
        AND en.ETC_COMMON_USE_IND = 1
        AND frm.site = ?
        AND ' . $filters;
    push @sql_params, $self->{'org'}->get_field('frmcs');
  }
  else {
    # No filters applied
    $sql = '
      SELECT DISTINCT
        ei1.ETC_ULTIMATE_PARENT_ETC_ID AS cat,
        ei2.ETC_NAME AS name,
        ei1.ETC_ID as sub_cat,
        ei1.ETC_NAME as sub_cat_name
      FROM fdb..RETCNDC0_ETC_NDC en
      LEFT JOIN fdb..RETCTBL0_ETC_ID ei1 ON ei1.ETC_ID=en.ETC_ID
      INNER JOIN fdb..RETCTBL0_ETC_ID ei2 ON ei2.ETC_ID=ei1.ETC_ULTIMATE_PARENT_ETC_ID
      LEFT JOIN ibex..fdb_ndc_info fni ON fni.ndc = en.NDC
      LEFT JOIN ibex..fdb_brand_name fbn ON fbn.MEDID = fni.MEDID
      WHERE fni.ndc IS NOT NULL AND en.ETC_COMMON_USE_IND = 1';

    if ( $subcat ) {
      $sql .= '
        AND en.ETC_ID = ?';
      push @sql_params, $subcat;
    }
    if ( $name ) {
      $sql .= '
        AND ei1.ETC_NAME LIKE ?';
      push @sql_params, $name . '%';
    }
  }

  if ( $self->{'has_erx'} && $formulary eq 'rx' ) {
    $sql .= '
      AND erx_search = ?';
    push @sql_params, 1;
  }

  $sql .= '
     ORDER BY cat,name,sub_cat_name';

  my %cats;
  while (my $res = $self->{'db'}->select_rows($sql, @sql_params)) {
    unless ( $cats{$res->{'cat'}} ) {
      $cats{$res->{'cat'}}->{'cat_info'} = {
        'is_cat' => 1,
        'name' => $res->{'name'},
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
    select DISTINCT
      rei.ETC_ULTIMATE_PARENT_ETC_ID AS cat,
      reg.ETC_ID as subcat,
      fbn.PC_ROUTED_GEN_ID as drug_id
    FROM ibex..fdb_brand_name fbn
    LEFT JOIN fdb..RMIID1_MED m ON m.MEDID = fbn.MEDID
    LEFT JOIN fdb..RETCGC0_ETC_GCNSEQNO reg ON reg.GCN_SEQNO = m.GCN_SEQNO
    LEFT JOIN fdb..RETCTBL0_ETC_ID rei ON rei.ETC_ID = reg.ETC_ID
    WHERE PC_ROUTED_GEN_ID IN (' . (join ',', ('?') x @_) . ')';
  my @info;
  while (my $res = $self->{'db'}->select_rows($sql, @_)) {
    push @info, $res;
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
  my $sql = '
    select DISTINCT
      ETC_ULTIMATE_PARENT_ETC_ID as cat,
      ETC_ID as subcat
    from fdb..RETCTBL0_ETC_ID
      WHERE ETC_ULTIMATE_PARENT_ETC_ID > 0
        AND ETC_ID IN (' . join ( ',', @_ ) . ')';
  my @info;
  while (my $res = $self->{'db'}->select_rows($sql)) {
    push @info, $res;
  }
  return @info;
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
  my %code_info = (
    'G' => [ 'RMIRMID1_ROUTED_MED.MED_NAME_ID', [] ],
    'R' => [ 'RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.ROUTED_GEN_ID', [] ],
    'L' => [ 'RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO', [] ],
  );
  my %info;
  for my $code ( @_ ) {
    my $key = substr $code, 0, 1;
    if ( $key eq 'G' || $key eq 'R' || $key eq 'L' ) {
      push @{ $code_info{$key}[1] }, int substr ( $code, 1 );
    }
    else {
      $info{int $code} = 1;
    }
  }
  for my $key ( keys %code_info ) {
    my ( $field, $list ) = @{ $code_info{$key} };
    next unless @{$list};
    my $sql = q[
     SELECT DISTINCT
        RIGHT('00000' + cast(RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN as varchar), 6) AS HIC_SEQN,
        RIGHT('00000' + cast(RHICD5_HIC_DESC.HIC_ROOT as varchar), 6) AS HIC_ROOT
      FROM fdb..RMIID1_MED
      LEFT JOIN fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK ON RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
      LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
      LEFT JOIN fdb..RMIRMID1_ROUTED_MED ON RMIRMID1_ROUTED_MED.ROUTED_MED_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_MED_ID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
      LEFT JOIN fdb..RHICL1_HIC_HICLSEQNO_LINK ON RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO
      LEFT JOIN fdb..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN
      WHERE RHICD5_HIC_DESC.HIC_ROOT != 9870
        AND ] . $field . ' IN (' . join (',', (('?') x @{$list })) . ')';
    while (my $res = $self->{'db'}->select_rows($sql, @{$list})) {
      $info{$res->{'HIC_SEQN'}} = 1;
      $info{$res->{'HIC_ROOT'}} = 1;
    }
  }
  return keys %info;
}

## Method: get_component_info
##
## Purpose: Gather component drug information for the entered drug ids
##
## Parameters: A list of drug ids
##
## Returns: An array of hash refs with the component information associated with the list of drugs
##
## Note: Also filters components that have a HIC_SEQN of 9870 which is for
## Preservative Free designation for a drug that will cause false positives for allergy notifications
##
sub get_component_info {
  my $self = shift;
  my @codes = @_;

  my %code_info = (
    'G' => {
      'field' => 'fdb_allergy_name.MED_NAME_ID',
      'drug_id' => 'fdb_allergy_name.PC_MED_NAME_ID',
      'list' => [],
      'joins' => [
        'ibex..fdb_allergy_name ON fdb_allergy_name.HICL_SEQNO = RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO',
      ],
    },
    'R' => {
      'field' => 'RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.ROUTED_GEN_ID',
      'drug_id' => q['R' + RIGHT('0000000' + cast(RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.ROUTED_GEN_ID AS varchar), 8)],
      'list' => [],
      'joins' => [
        'fdb..RGCNSEQ4_GCNSEQNO_MSTR on RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO',
        'fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK on RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.GCN_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO',
      ],
    },
    'L' => {
      'field' => 'RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO',
      'drug_id' => q['L' + RIGHT('00000' + cast(RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO AS varchar), 6)],
      'list' => [],
    },
    '' => {
      'field' => 'RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN',
      'drug_id' => q[RIGHT('00000' + cast(RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN AS varchar), 6)],
      'list' => [],
      'alt_field' => 'RHICD5_HIC_DESC.HIC_ROOT',
    },
  );
  for my $code (@codes) {
    my $key = substr $code, 0, 1;
    if ( $key eq 'R' || $key eq 'L' || $key eq 'G' ) {
      push @{ $code_info{$key}->{'list'} }, int substr $code, 1;

    }
    else {
      push @{ $code_info{''}->{'list'} }, int $code;
    }
  }
  my @info;
  my @joins = ('fdb..RHICL1_HIC_HICLSEQNO_LINK', 'fdb..RHICD5_HIC_DESC ON RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN');

  for my $key (keys %code_info) {
    my $field   = $code_info{$key}->{'field'};
    my $drug_id = $code_info{$key}->{'drug_id'};
    my $list    = $code_info{$key}->{'list'};
    my $alt_field = $code_info{$key}->{'alt_field'};
    $field = "($field" if $alt_field;

    next unless @{$list};

    my $sql = "
        SELECT DISTINCT
          $drug_id AS drug,
          RHICD5_HIC_DESC.HIC_DESC AS name,
          RIGHT('00000' + cast(RHICD5_HIC_DESC.HIC_SEQN as varchar), 6) AS cdrug,
          'N' AS croot,
          RIGHT('00000' + cast(RHICD5_HIC_DESC.HIC_ROOT as varchar), 6) AS c_root
        FROM " . join(' LEFT JOIN ', @joins, @{ $code_info{$key}->{'joins'} || [] }) .
        " WHERE RHICD5_HIC_DESC.HIC_ROOT != 9870
            AND " . $field . ' IN (' . join (',', map { "'$_'" } @{$list} ) . ')';
    $sql .= "OR $alt_field IN (" . join (',', map { "'$_'" } @{$list} ) . '))' if $alt_field;

    while (my $res = $self->{'db'}->select_rows($sql)) {
      push @info, $res;
      if ( $res->{'c_drug'} ne $res->{'c_root'} ) {
        my %croot = %{$res};
        $croot{'cdrug'} = $res->{'c_root'};
        $croot{'croot'} = 'Y';
        push @info, \%croot;
      }
    }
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
      select distinct
        st.ndc,
        fni.base_ndc,
        fni.medid,
        st.brand AS name,
        RMIID1_MED.GCN_SEQNO as form_id,
        fbn.PC_ROUTED_GEN_ID AS drug,
        fni.packaging,
        fni.strength,
        RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC AS doseform,
        RROUTED3_ROUTE_DESC.GCRT_DESC AS route,
        st.med_dose,
        st.med_unit,
        st.med_route,
        st.med_sched,
        st.alt_name
      FROM ibex..med_picklist AS st
      INNER JOIN fdb..RMINDC1_NDC_MEDID nm1 on nm1.NDC = st.ndc
      INNER JOIN fdb..RMINDC1_NDC_MEDID nm2 on nm2.MEDID = nm1.MEDID
      INNER JOIN ibex..fdb_ndc_info AS fni ON fni.ndc = nm2.ndc
      INNER JOIN ibex..fdb_brand_name fbn ON fbn.MEDID = fni.medid
      LEFT JOIN fdb..RNDC14_NDC_MSTR mstr ON mstr.NDC = nm2.NDC
      LEFT JOIN fdb..RMIID1_MED RMIID1_MED on RMIID1_MED.MEDID = nm2.MEDID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
      LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
      LEFT JOIN fdb..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
      LEFT JOIN fdb..RROUTED3_ROUTE_DESC ON RGCNSEQ4_GCNSEQNO_MSTR.GCRT = RROUTED3_ROUTE_DESC.GCRT
      WHERE ( st.med_name=? OR st.alt_name=? ) AND site=?
      ORDER BY name, doseform, strength';
    @search_parms = ( $search_text, $search_text, $search_site );
  }
  else {
    $sql = '
      select
        fdb_brand_name.brand_name AS name,
        RMINDC1_NDC_MEDID.NDC AS ndc,
        RMIID1_MED.GCN_SEQNO as form_id,
        fdb_brand_name.PC_ROUTED_GEN_ID AS drug,
        ni.packaging,
        ni.strength,
        RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC AS doseform,
        RROUTED3_ROUTE_DESC.GCRT_DESC AS route
      FROM ibex..fdb_allergy_name AS st
      LEFT JOIN fdb..RMINDC1_NDC_MEDID on RMINDC1_NDC_MEDID.MEDID = st.MEDID
      LEFT JOIN ibex..fdb_ndc_info AS ni ON ni.ndc = RMINDC1_NDC_MEDID.NDC
      LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMINDC1_NDC_MEDID.MEDID
      LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
      LEFT JOIN fdb..RMIID1_MED on RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
      LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
      LEFT JOIN fdb..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
      LEFT JOIN fdb..RROUTED3_ROUTE_DESC ON RGCNSEQ4_GCNSEQNO_MSTR.GCRT = RROUTED3_ROUTE_DESC.GCRT
      WHERE st.med_name=? AND ni.ndc=ni.base_ndc
      ORDER BY name, doseform, strength';
    @search_parms = ( $search_text );
  }
  my @info;
  while (my $res = $self->{'db'}->select_rows( $sql, @search_parms )) {
    push @info, $res;
  }
  return \@info;
}


## Method: get_database_version
##
## Purpose:
##
## Parameters:
##
## Returns:
sub get_database_version {
  my $self = shift;

  my $res = $self->{'db'}->select_row('select PRODUCTION_DATE as change_date from fdb..NDDF_PRODUCT_INFO');
  $res->{'domain_name'} = 'United States'; ## we only do FDB for US

  return $res;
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
  my @info;
  while (my $res = $self->{'db'}->select_rows_sp( 'pc_fdb_get_drc_info', \%parms)) {
    push @info, $res;
  }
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

  return $self->{'db'}->select_row('
    select ETC_ID
    from fdb..RETCTBL0_ETC_ID
    where ETC_ULTIMATE_PARENT_ETC_ID>0 and ETC_NAME=?',
    $name
  )->{'ETC_ID'};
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
    select ETC_ID as subcat
    from fdb..RETCTBL0_ETC_ID
    where ETC_ULTIMATE_PARENT_ETC_ID=0 and ETC_NAME=?',
    $name
  )->{'subcat'};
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

  return $self->{'db'}->select_row( q[
    select top 1
    'R' + RIGHT('0000000' + cast(ROUTED_GEN_ID as varchar), 8) AS drug
    from fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK
    where GCN_SEQNO=?],
    $form_id
  )->{'drug'};
}

## Method: get_drug_id_by_name
##
## Purpose: Get the drug id (dnum) for a brand name or active ingredient name
##
## Parameters: 0 - name
##
## Returns: A drug id
sub get_drug_id_by_name {
  my $self = shift;
  my $name = shift;

  $name =~ s/%/[%]/g;
  $name = '%'.$name.'%';
  my @drugs;
  while ( my $res = $self->{'db'}->select_rows('
    select distinct PC_ROUTED_GEN_ID
    from ibex..fdb_brand_name
    left join fdb..RMIID1_MED on RMIID1_MED.MEDID = fdb_brand_name.MEDID
    left join fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
    left join fdb..RHICL1_HIC_HICLSEQNO_LINK on RHICL1_HIC_HICLSEQNO_LINK.HICL_SEQNO = RGCNSEQ4_GCNSEQNO_MSTR.HICL_SEQNO
    left join fdb..RHICD5_HIC_DESC on RHICD5_HIC_DESC.HIC_SEQN = RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN
    where brand_name like ? OR HIC_DESC like ?',
    $name, $name
  ) ) {
    push @drugs, $res->{'PC_ROUTED_GEN_ID'};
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
      brand_name AS brand,
      PC_ROUTED_GEN_ID AS drug
    FROM ibex..fdb_brand_name
    WHERE brand_name IN (' . ( join ',', ('?') x @_ ) . ')';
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
## Parameters: an allergy or med drug id
##
## Returns: An array of hash in the basic denorm table mapping
sub get_drug_info_by_alg_drug_id {
  my $self = shift;
  my $alg_drug_id = shift;

  my %brand_multum;
  my @denorm_list;
  ## For FDB, multiple ID types can be used for allergy checking

  my $sql = 'SELECT
      fdb_brand_name.long_brand_name as long_brand,

      fdb_brand_name.brand_name as brand,
      fdb_brand_name.PC_ROUTED_GEN_ID as drug,

      fdb_allergy_name.med_name,
      fdb_brand_name.PC_MED_NAME_ID med_drug_id,

      fdb_allergy_name.allergy_name as alg_name,
      fdb_allergy_name.PC_HICL_SEQNO as alg_drug_id
    FROM
      fdb_brand_name

      LEFT JOIN ibex..fdb_allergy_name ON fdb_allergy_name.MEDID=fdb_brand_name.MEDID

    WHERE
      fdb_brand_name.PC_MED_NAME_ID=? or fdb_allergy_name.PC_HICL_SEQNO=?
      ORDER BY fdb_brand_name.brand_name';

  while (my $res = $self->{'db'}->select_rows($sql, $alg_drug_id, $alg_drug_id)) {
    push @denorm_list, $res;
  }

	while (my $res = $self->{'db'}->select_rows(q[
		SELECT DISTINCT
		  rxcui,
			tty,
		  HIC_DESC as brand,
		  HIC_DESC as med_name,
		  HIC_DESC as alg_name,
			HIC_SEQN  as alg_drug_id
	  FROM fdb..RHICD5_HIC_DESC
		LEFT JOIN fdb..rxn_map ON tty='IN' AND drug_id=RHICD5_HIC_DESC.HIC_SEQN
	  WHERE HIC_SEQN = ?], $alg_drug_id
	) ) {
    push @denorm_list, $res;
	}

  return \@denorm_list;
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
  my ( $self, $brand, $formulary ) = @_;

  my ($sql, @denorm_list );
  my $filters = $self->_formulary_filters( $formulary );
  my $exact_match = $self->{'org'}->get_field($formulary.'exactmatch') eq 'Y';

  my $where_sql = 'fdb_brand_name.brand_name=?';
  my @params = ( $brand );

  if ($filters) {
    $where_sql .= '
      AND fdb_ndc_info.ndc in (
        SELECT fii.ndc
        FROM ibex..frm';
    if ( $exact_match ) { $where_sql .= '
        INNER JOIN ibex..fdb_ndc_info fii ON fii.ndc = frm.ndc
        INNER JOIN ibex..fdb_brand_name fbn ON fbn.MEDID = fii.MEDID';
    }
    else { $where_sql .= '
        LEFT JOIN ibex..fdb_brand_name fbn ON fbn.PC_ROUTED_GEN_ID = frm.dnum
        LEFT JOIN ibex..fdb_ndc_info fii ON fii.medid = fbn.medid AND fii.ndc=fii.base_ndc';
    }
    $where_sql .= '
        WHERE fbn.brand_name = ? AND site = ? AND '  . $filters . ' )';
    push @params, $brand, $self->{'org'}->get_field('frmcs');
  }
  else { $where_sql .= '
      AND fdb_ndc_info.ndc = fdb_ndc_info.base_ndc';
  }

  if ( $self->{'has_erx'} && $formulary eq 'rx' ) {
    $where_sql .= '
      AND erx_search = ? AND repackaged=?';
    push @params, 1, 0;
  }

  return $self->_get_drug_info_where( $where_sql, @params );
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

  return $self->_get_drug_info_where( 'fdb_brand_name.brand_name=? AND RMIID1_MED.GCN_SEQNO=? AND fdb_ndc_info.ndc=fdb_ndc_info.base_ndc', @_ );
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
  my @info;
  while ( my $res = $self->{'db'}->select_rows( '
    SELECT
      long_brand_name as long_brand,
      brand_name as brand,
      fdb_brand_name.PC_ROUTED_GEN_ID as drug,
      med_name,
      fdb_brand_name.PC_MED_NAME_ID med_drug_id,
      allergy_name as alg_name,
      fdb_allergy_name.PC_HICL_SEQNO as alg_drug_id
    FROM ibex..fdb_brand_name
    INNER JOIN ibex..fdb_allergy_name ON fdb_allergy_name.MEDID = fdb_brand_name.MEDID
    WHERE fdb_allergy_name.PC_MED_NAME_ID = ?
       OR PC_ROUTED_GEN_ID = ?
       OR PC_HICL_SEQNO = ?
     ORDER BY brand_name',
    $_[0], $_[0], $_[0]
  ) ) {
    push @info, $res;
  }
  return \@info;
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
  my $res = $self->{'db'}->select_row('SELECT ndc FROM fdb_rcopia_mapping WHERE rcopia=?', $rcopia );
  return $self->get_drug_info_by_ndc( [ $res->{'ndc'} ]  )
}


## Method: get_drug_info_by_formulation_id
##
## Purpose: Get the codes and descriptions for drugs by brand/formulation_id
##          for finding equivalent medications.
##
## Parameters: formulation_id
##
## Returns: An array of hash in the basic denorm table mapping
##          with only 1 NDC associated with a brand/formulation_id
sub get_drug_info_by_formulation_id {
  my $self = shift;
  my $form_id = shift;

  return $self->_get_drug_info_where( 'RMIID1_MED.GCN_SEQNO=? AND fdb_ndc_info.ndc=fdb_ndc_info.base_ndc', $form_id );
}

## Method: get_drug_info_by_med_name_id
##
## Purpose: Get the codes and descriptions for drugs by med_name_id
##          for finding equivalent medications.
##
## Parameters: med_name_id
##
## Returns: An array of hash in the basic denorm table mapping
##          with only 1 NDC associated with a brand/formulation_id
sub get_drug_info_by_med_name_id {
  my $self = shift;

  return $self->_get_drug_info_where( 'RMINMID1_MED_NAME.MED_NAME_ID=? AND fdb_ndc_info.ndc=fdb_ndc_info.base_ndc', @_ );
}

## Method: get_drug_info_by_ndc
##
## Purpose: Get the codes and descriptions for drugs by NDC
##
## Parameters: array of NDC codes
##
## Returns: An array of hash info in the basic denorm table mapping
sub get_drug_info_by_ndc {
  my $self = shift;
  my $params = shift;

  my @ndcs = grep { !exists $cached_meds{$_} } @{$params};

  if (@ndcs) {
    $self->_get_drug_info_where( 'RMINDC1_NDC_MEDID.NDC IN (' . (join ',', ('?') x @ndcs) . ')', @ndcs );
  }

  return [@cached_meds{@{$params}}];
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
    'rcopia_id' => join ( ',', @_ ),
  );
  my @info;
  while ( my $res = $self->{'db'}->select_rows_sp( 'pc_fdb_get_drug_info_by_rcopia_id', \%parms ) ) {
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
    push @params, $alternative->{'NDCID'}, $alternative->{'BrandName'}, $alternative->{'BrandName'};
  }
  my $med_where = '( RMINDC1_NDC_MEDID.NDC=? AND (fdb_brand_name.brand_name=? OR fdb_allergy_name.med_name=?) )';
  my $where = '(' . ( join ' OR ', ($med_where) x keys %{$alternatives}) . ')';
  my $sql = q[
    SELECT
      RMINDC1_NDC_MEDID.NDC AS ndc,
      fdb_brand_name.long_brand_name as long_name,
      fdb_brand_name.PC_ROUTED_GEN_ID as drug
    FROM
      fdb..RMINDC1_NDC_MEDID
      LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
      LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMIID1_MED.MEDID
      LEFT JOIN ibex..fdb_allergy_name ON fdb_allergy_name.MEDID = RMIID1_MED.MEDID
    WHERE
      RMIID1_MED.MED_STATUS_CD IN (0,3)
      AND ] . $where;
  my @alternative_list;
  while (my $res = $self->{'db'}->select_rows($sql, @params)) {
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
  my @drugs = map { substr ( $_, 1 ) } grep { substr ( $_, 0, 1 ) eq 'R' } @_;
  my %parms = (
    'drugs'   => join ( ',', @drugs ),
  );
  my @info;
  while ( my $res = $self->{'db'}->select_rows_sp( 'pc_fdb_get_drug_interactions', \%parms ) ) {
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
  my $sql = '
    SELECT
      RMINDC1_NDC_MEDID.NDC AS ndc,
      RGCNSEQ4_GCNSEQNO_MSTR.STR60
    FROM
      fdb..RMINDC1_NDC_MEDID
      LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
    WHERE
      RMINDC1_NDC_MEDID.NDC=?';
  my $res = $self->{'db'}->select_row($sql, @_);
  return $res->{'STR60'};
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
  while ( my $res = $self->{'db'}->select_rows_sp( 'pc_fdb_drugs_in_formulary', \%parms ) ) {
    push @info, $res;
  }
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
  if (@{$drug_ids}) {
    # it is expected that the drug_ids will be in the PC_ROUTED_GEN_ID format ('R' + leading zeros to make an 8 digit number) - see SP create_FDB_search.
	# however, the fdb..RRTGNND0_ROUTED_GEN_NDC_LINK table uses ROUTED_GEN_ID format.
	# therefore, a conversion must take place before performing the select query.
	my @drug_ids = map {/^R0*(\d+)/} @{$drug_ids};
    my $sql = 'SELECT formulary_match.ndc FROM formulary_match INNER JOIN fdb..RRTGNND0_ROUTED_GEN_NDC_LINK ON RRTGNND0_ROUTED_GEN_NDC_LINK.ndc = formulary_match.ndc ' .
           'WHERE ROUTED_GEN_ID IN(' . join(', ', ('?') x scalar @drug_ids) . ')';
    while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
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
      (SELECT base_ndc FROM ibex..fdb_ndc_info WHERE ndc = frm.ndc) AS base_ndc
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
## Parameters: 0 - a drug ID ('L' . hicl or 'R' . routed generic)
##
## Returns: The generic name for a drug
sub get_generic_name {
  my $self = shift;
  my $drug_id = shift;
  return $self->{'db'}->select_row_sp('pc_fdb_get_generic_name', {'drug' => $drug_id})->{'name'};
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
  while ( my $res = $self->{'db'}->select_rows('
    select IAMTEXTN as int_description
    from fdb..RADIMMO5_MONO
    where DDI_MONOX = ?
    order by ADI_MONOSN',
    $id
  ) ) {
    push @info, $res->{'int_description'};
  }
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
  my $search_site = shift;
  my $med_filter  = shift;

  my $sql;
  my @search_parms;
  if ($s_type eq 'pl') {
    $sql = "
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
      WHERE ( alg_name=? OR med_name=? OR alt_name=? ) AND site=?
      ORDER BY name";
    @search_parms = ( $search_text, $search_text, $search_text, $search_site );
  }
  else {
    my $field_key   = $med_filter ? 'med' : 'allergy';
    my $drug_id_key = $med_filter ? 'MED_NAME_ID' : 'HICL_SEQNO';
    $sql = "
      SELECT DISTINCT
        ${field_key}_name AS name,
        PC_$drug_id_key AS drug
      FROM ibex..fdb_allergy_name
      WHERE med_name = ?
      ORDER BY name";
    @search_parms = ( $search_text );
  }
  my @info;
  while (my $res = $self->{'db'}->select_rows( $sql, @search_parms )) {
    push @info, $res;
  }
  return \@info;
}


## Method: get_leaflet
##
## Purpose: built a leaflet from the Patient Education Module
##
## Parameters: 0 - drug info
##
## Returns:    filename of the generated leaflet
use constant PCL_ESCAPE => chr(27);
use constant PCL_BOLD   => PCL_ESCAPE . '(s1B';
use constant PCL_NORM   => PCL_ESCAPE . '(s0B';
sub get_leaflet {
  my $self  = shift;
  my $ndc = shift;
  my $lanuage_id = shift || 'a1';

	my $pem = $self->{'db'}->select_row(
	  qq[
			SELECT ndc, MED_MEDID_DESC, rm.GCN_SEQNO, m.*
			FROM fdb..RMINDC1_NDC_MEDID rnm
			LEFT JOIN fdb..RMIID1_MED rm ON rm.MEDID = rnm.MEDID
			LEFT JOIN fdb..RPEMGC0_GCNSEQNO_LINK gl ON gl.GCN_SEQNO = rm.GCN_SEQNO
			LEFT JOIN fdb..RPEMMA5_MSTR m ON m.PEC = gl.PEC
			WHERE gl.PEC IS NOT NULL AND ndc = ?
		],
		$ndc
	);

  my %mono_lang = (
	  'a1' => [ 'PEMONO',    'RPEMMOE2_MONO' ],        # English
		'a2' => [ 'PEMONOFRA', 'FPEMMOE1_FRENCH_MONO' ], # French
		'a3' => [ 'PEMONOS',   'SPEMMOE1_MONO' ]         # Spanish ( Used in Multum - if we ever purchase Spanish)
	);
	my ( $lang_field, $lang_table ) = @{ $mono_lang{$lanuage_id} };

	my @hdr_text = (
		PCL_BOLD.$pem->{'DGNAME'}.PCL_NORM."\n\n",
		PCL_BOLD.$pem->{'LBLMSG1'}.' '.$pem->{'LBLMSG2'}.PCL_NORM."\n\n",
	);

	my @body_text;
	my $last_text_id;
	while (my $res = $self->{'db'}->select_rows(
		qq[
			SELECT * FROM fdb..$lang_table
			WHERE $lang_field = ?
			ORDER BY PEMONOE_SN
		],
		$pem->{$lang_field}
	) ) {
		my $text = $res->{'PEMTXTE'} || '';
		if ( $res->{'PEMTXTEI'} eq 'A' || $res->{'PEMTXTEI'} eq 'T' ) {
			$text = PCL_BOLD.$text.PCL_NORM;
		} elsif ( $last_text_id && $res->{'PEMTXTEI'} ne $last_text_id ) {
			my @part = split /:/, $text, 2;
			$text = PCL_BOLD . $part[0] . PCL_NORM if @part > 0;
			$text .= ':' . $part[1] if @part == 2;
		}
		$last_text_id = $res->{'PEMTXTEI'};
		push @body_text, $text."\n";
	}

	return ( @hdr_text, @body_text ) if @body_text;
	return "No Patient Education Material available for '$pem->{'MED_MEDID_DESC'}'";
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
    'pc_fdb_get_ndc_by_brand',
    [ $brand,  $self->{'org'}->get_field('frmcs') ]
  )->{'ndc'};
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

  return $self->{'db'}->select_row_sp(
   'pc_fdb_get_ndc_by_brand_formulation_id',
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
    'pc_fdb_get_ndc_by_formulation_id',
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

  return $self->{'db'}->select_row_sp(
    'pc_fdb_get_ndc_by_rxcui_and_brand',
    [ $drug_name, $rxcui ]
  )->{'ndc'};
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

  my $sql = "
    SELECT DISTINCT
      med_name,
      PC_MED_NAME_ID AS med_drug_id,
      allergy_name as alg_name,
      PC_HICL_SEQNO as alg_drug_id
    FROM ibex..fdb_allergy_name
    WHERE med_name = ?
    ORDER BY allergy_name";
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
    SELECT
      RDAMAGD1_ALRGN_GRP_DESC.DAM_ALRGN_GRP_DESC as alg_name,
      0 as class,
      RDAMAGD1_ALRGN_GRP_DESC.DAM_ALRGN_GRP as cat
    FROM fdb..RDAMAGD1_ALRGN_GRP_DESC
    WHERE DAM_ALRGN_GRP_DESC =?
    UNION
    SELECT
      DAM_ALRGN_XSENSE_DESC as alg_name,
      DAM_ALRGN_XSENSE as class,
      0 AS cat
    FROM fdb..RDAMCSD1_XSENSIT_ALLERGY_DESC
    WHERE DAM_ALRGN_XSENSE_DESC =?';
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

  my $sql = q[
    SELECT * FROM ibex..alg_picklist WHERE site=? AND alg_drug_id IN (
      SELECT DISTINCT RIGHT('00000' + cast(RHICL1_HIC_HICLSEQNO_LINK.HIC_SEQN as varchar), 6) FROM fdb..RHICL1_HIC_HICLSEQNO_LINK
      WHERE HICL_SEQNO IN (
        SELECT DISTINCT HICL_SEQNO FROM ibex..fdb_allergy_name
        WHERE med_name=? OR allergy_name=?
      )
    )];
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $site, $search, $search ) ) {
    push @info, $res;
  }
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

  my $field = $sel =~ /^\d*$/ ? 'RMINDC1_NDC_MEDID.NDC' : 'fdb_ndc_info.ndc=fdb_ndc_info.base_ndc AND fdb_allergy_name.med_name';
  my $sql = '
    SELECT
      RMINDC1_NDC_MEDID.NDC AS ndc,
      fdb_allergy_name.medid,
      fdb_allergy_name.PC_MED_NAME_ID AS med_drug_id,
      fdb_brand_name.brand_name AS brand,
      med_name,
      fdb_ndc_info.packaging,
      fdb_ndc_info.strength,
      RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC AS dose,
      RROUTED3_ROUTE_DESC.GCRT_DESC AS route
    FROM ibex..fdb_allergy_name
      LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = fdb_allergy_name.medid
      LEFT JOIN fdb..RMINDC1_NDC_MEDID ON RMINDC1_NDC_MEDID.MEDID = fdb_allergy_name.medid
      LEFT JOIN ibex..fdb_ndc_info ON fdb_ndc_info.ndc = RMINDC1_NDC_MEDID.NDC
      LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
      LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = fdb_allergy_name.medid
      LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
      LEFT JOIN fdb..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
      LEFT JOIN fdb..RROUTED3_ROUTE_DESC ON RROUTED3_ROUTE_DESC.GCRT = RGCNSEQ4_GCNSEQNO_MSTR.GCRT
    WHERE ' . $field . ' = ?
    ORDER BY ndc, brand, strength, dose';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $sel ) ) {
    push @info, $res;
  }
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

  my $sql = '
    SELECT
      med_picklist.*,
      ni.packaging,
      ni.strength,
      MED_DOSAGE_FORM_DESC AS dose,
      GCRT_DESC AS route
    FROM ibex..med_picklist
      LEFT JOIN ibex..fdb_ndc_info AS ni ON ni.ndc = med_picklist.ndc
      LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = med_picklist.ndc
      LEFT JOIN fdb..RMINDC1_NDC_MEDID ON RMINDC1_NDC_MEDID.NDC = med_picklist.ndc
      LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
      LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
      LEFT JOIN fdb..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO
      LEFT JOIN fdb..RROUTED3_ROUTE_DESC ON RROUTED3_ROUTE_DESC.GCRT = RGCNSEQ4_GCNSEQNO_MSTR.GCRT
    WHERE site = ? AND ( ' . $field. ' = ? )
    ORDER BY brand,dose,strength';
  my @info;
  while ( my $res = $self->{'db'}->select_rows( $sql, $site, $sel, $sel ) ) {
    push @info, $res;
  }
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

sub get_restricted_drug_info {
  my $self = shift;
  my $drug_name = shift;

  my $sql = 'select top 1 fdb_brand_name.PC_ROUTED_GEN_ID as drug, ord_med.ORD_MED_DESC_LONG_TM as brand, DOSAGE_RT_QUALIFIER_SHORT as route, ndc '
          . 'from fdb..ORD_MED '
          . 'left join fdb..ORD_MED_MEDID_LINK on ORD_MED_MEDID_LINK.ORD_MED_ID = ORD_MED.ORD_MED_ID '
          . 'left join ibex..fdb_brand_name on ORD_MED_MEDID_LINK.MEDID = fdb_brand_name.MEDID '
          . 'left join fdb..RMINDC1_NDC_MEDID on RMINDC1_NDC_MEDID.MEDID = fdb_brand_name.MEDID '
          . 'where ORD_MED_DESC_LONG_TM = ?';
  my $res = $self->{'db'}->select_row($sql, $drug_name);
  return $res;
}

our %drug_restrictions;
sub get_restricted_drug_dose_and_unit {
  my $self = shift;
  my $drug_name = shift;
  my $age_in_days = shift;

  my $doses = $self->_get_restricted_info($drug_name, 'dose', $age_in_days);
  my @doses;
  foreach my $dose (sort { $a <=> $b } keys %{$doses}) {
    foreach my $unit (keys %{$doses->{$dose}->{'units'}}) {
      push @doses, {
        'name' => $dose,
        'id' => $dose,
        'unit_id' => $unit,
        'unit_name' => $doses->{$dose}->{'units'}->{$unit}->{'name'},
        'dose' => $dose,
        'freq' => [keys %{$doses->{$dose}->{'units'}->{$unit}->{'freqs'}}],
      };
    }
  }
  return \@doses;
}

sub get_restricted_drug_freq {
  my $self = shift;
  my $drug_name = shift;
  my $age_in_days = shift;

  my $freqs = $self->_get_restricted_info($drug_name, 'freq', $age_in_days);
  my @freqs;
  foreach my $freq (sort { lc $a cmp lc $b } keys %{$freqs}) {
    push @freqs, {
      'name' => $freqs->{$freq}->{'name'},
      'id' => $freq,
      'dose' => [keys $freqs->{$freq}->{'doses'}],
    };
  }
  return \@freqs;
}

sub get_restricted_drug_route {
  my $self = shift;
  my $drug_name = shift;
  my $age_in_days = shift;

  my $routes = $self->_get_restricted_info($drug_name, 'route', $age_in_days);
  my @routes;
  foreach my $route (sort { lc $a cmp lc $b } keys %{$routes}) {
    push @routes, {
      'name' => $routes->{$route},
      'id' => $route,
    };
  }
  return \@routes;
}

sub get_restricted_drug_unit {
  my $self = shift;
  my $drug_name = shift;
  my $age_in_days = shift;

  my $units = $self->_get_restricted_info($drug_name, 'unit', $age_in_days);
  my @units;
  foreach my $unit (sort { $a <=> $b } keys %{$units}) {
    push @units, {
      'name' => $units->{$unit}->{'name'},
      'id' => $unit,
      'dose' => [keys $units->{$unit}->{'doses'}],
      'freq' => [keys $units->{$unit}->{'freqs'}],
    };
  }
  return \@units;
}

sub _get_restricted_info {
  my $self = shift;
  my $drug_name = shift;
  my $info_wanted = shift;
  my $age_in_days = shift;

  state $all_info = $self->_get_all_restricted_info($drug_name, $age_in_days);
  return $all_info->{$info_wanted};
}

sub _get_all_restricted_info {
  my $self = shift;
  my $drug_name = shift;
  my $age_in_days = shift;

  my (%doses, %routes, %freqs);
  while (my $res = $self->{'db'}->select_rows_sp('pc_fdb_get_restricted_info', {'drug' => $drug_name, 'site' => $self->{'org'}->site(), 'age' => $age_in_days})) {
    my $dosage = $self->_clean_up_dose($res->{'dose_amount'});
    my $freq = $res->{'freq_id'};
    my $unit = $res->{'unit_id'};

    $doses{$dosage}->{'units'}->{$unit}->{'name'} = $res->{'unit_name'};
    $doses{$dosage}->{'units'}->{$unit}->{'freqs'}->{$freq} = 1;

    $freqs{$freq}->{'doses'}->{$dosage . ' ' . $unit} = 1;
    $freqs{$freq}->{'name'} = $res->{'freq_name'};

    $routes{$res->{'route_id'}} = $res->{'route_name'};
  }

  return {'dose' => \%doses, 'route' => \%routes, 'freq' => \%freqs};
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
  while ( my $res = $self->{'db'}->select_rows('select DR2_RT, ROUTES_DES from fdb..RDRCRTD0_ROUTE_DESC') ) {
    $res->{'ROUTES_DES'} =~ s/\b(\w+)\b/ucfirst($1)/ge;
    $drug_routes{$res->{'DR2_RT'}} = $res->{'ROUTES_DES'};
    $route_code{$res->{'ROUTES_DES'}} = $res->{'DR2_RT'};
  }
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

  unless ( $route_code{$route} ) {
    $route_code{$route} =  $self->{'db'}->select_row(
      'select DR2_RT from fdb..RDRCRTD0_ROUTE_DESC where ROUTES_DES=?',
      $route
    )->{'DR2_RT'} || $route;
  }
  return $route_code{$route};
}

## Method: get_search_url
##
## Purpose: Get the basic information about the drug database
##
## Parameters: None
##
## Returns: the PulseCheck url for api searches
sub get_search_url {
  return '/pcng/api/drugs';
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
  my @drug_ids = map { substr $_, 1 } @_;##strip off the R in the routed generic id

  my $sql = 'select distinct RLBLWD0_DESC.LBL_WARN, LBL_TEXTSN, LBL_DESC, ROUTED_GEN_ID from fdb..RLBLWD0_DESC '
          . 'left join fdb..RLBLWGC0_GCNSEQNO_LINK on RLBLWGC0_GCNSEQNO_LINK.LBL_WARN = RLBLWD0_DESC.LBL_WARN '
          . 'left join fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK on RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.GCN_SEQNO = RLBLWGC0_GCNSEQNO_LINK.GCN_SEQNO '
          . 'where ROUTED_GEN_ID in (' . (join ',', ('?') x @drug_ids) . ') '
          . 'order by LBL_WARN, LBL_TEXTSN';

  my %warnings;
  while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
    $res->{'ROUTED_GEN_ID'} = 'R' . (sprintf '%08d', $res->{'ROUTED_GEN_ID'});
    state $warning_code;

    ## If we have a different waarning code, store that, but FDB will have multiple entries that are supposed to be
    ## joined to form the complete text
    if ($warning_code ne $res->{'LBL_WARN'}) {
      $warning_code = $res->{'LBL_WARN'};

      push @{$warnings{$res->{'ROUTED_GEN_ID'}}}, {
        'text' => [$res->{'LBL_DESC'}],
      };
    }
    else {
      if (defined @{$warnings{$res->{'ROUTED_GEN_ID'}}} ) {
        $warnings{$res->{'ROUTED_GEN_ID'}}->[-1]->{'text'}->[-1] .= $res->{'LBL_DESC'};
      }
    }
  }

  my %side_effects;
  $sql = 'select DXID_DESC100, SIDE_DRUG_DESC, ROUTED_GEN_ID, SIDE_SN from fdb..RSIDERG0_ROUTED_GEN_LINK '
          . 'left join fdb..RSIDEMA3_MSTR on RSIDERG0_ROUTED_GEN_LINK.SIDE = RSIDEMA3_MSTR.SIDE '
          . 'left join fdb..RSIDEDD0_DRUG_DESC on RSIDEDD0_DRUG_DESC.SIDE = RSIDEMA3_MSTR.SIDE '
          . 'left join fdb..RFMLDX0_DXID on RSIDEMA3_MSTR.DXID = RFMLDX0_DXID.DXID '
          . 'where ROUTED_GEN_ID in(' . (join ',', ('?') x @drug_ids) .') '
          . 'order by SIDE_SN';

  while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
    push @{$side_effects{$res->{'ROUTED_GEN_ID'}}->{$res->{'SIDE_DRUG_DESC'}}}, $res->{'DXID_DESC100'};
  }

  ## Make a comma-delimited list of the side effects
  foreach my $drug (keys %side_effects) {
    foreach my $se (keys %{$side_effects{$drug}}) {
      my $r_drug_code = 'R' . (sprintf '%08d', $drug);
      push @{$warnings{$r_drug_code}}, {
        'side_effect_name' => $se,
        'text' => [join ', ', @{$side_effects{$drug}->{$se}}],
      };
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

  ## We're passed routed gen IDs that start with R, so remove them
  ## Ignore free text entries
  my @drug_ids = map { substr($_, 1) } grep { $_ ne 'ft' } @_;

  my $drug_id_sql;
  if (@drug_ids) {
    $drug_id_sql = ' where ROUTED_GEN_ID in (' . (join ',', ('?') x @drug_ids) . ')';
  }

  my %has_we;

  ## Let's find which ones have side effects
  my $sql = "select ROUTED_GEN_ID from fdb..RSIDERG0_ROUTED_GEN_LINK $drug_id_sql";
  while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
    $has_we{'R' . $res->{'ROUTED_GEN_ID'}} = 1;
  }

  ## Now let's find the warnings
  $sql = "select distinct ROUTED_GEN_ID from fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK left join fdb..RLBLWGC0_GCNSEQNO_LINK on RRTGNGC0_RTD_GEN_GCNSEQNO_LNK.GCN_SEQNO = RLBLWGC0_GCNSEQNO_LINK.GCN_SEQNO $drug_id_sql";
  while (my $res = $self->{'db'}->select_rows($sql, @drug_ids)) {
    $has_we{'R' . $res->{'ROUTED_GEN_ID'}} = 1;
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
      rxn_ndc_rxcui.rxcui,
      (SELECT top 1 tty from fdb..rxn_map WHERE rxn_map.rxcui=rxn_ndc_rxcui.rxcui) as tty,

      RMINDC1_NDC_MEDID.NDC AS ndc,
      RMIID1_MED.MEDID,

      fdb_brand_name.long_brand_name as long_brand,
      RMIID1_MED.GCN_SEQNO AS multum,

      fdb_brand_name.brand_name as brand,
      fdb_brand_name.PC_ROUTED_GEN_ID as drug,

      fdb_allergy_name.med_name,
      fdb_brand_name.PC_MED_NAME_ID med_drug_id,

      fdb_allergy_name.allergy_name as alg_name,
      fdb_allergy_name.PC_HICL_SEQNO as alg_drug_id,

      fdb_brand_name.active,

      fdb_ndc_info.base_ndc,
      fdb_ndc_info.packaging,
      fdb_ndc_info.strength,
      RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_DESC AS dose_form,
      RROUTED3_ROUTE_DESC.GCRT_DESC AS route,

      fdb_brand_name.dea_schedule,
      fdb_brand_name.rx_otc,
      case
        when RNDC14_NDC_MSTR.GNI = 1 then 'G'
        when RNDC14_NDC_MSTR.GNI = 2 then 'N'
        else ''
      end as generic,
      days_obsolete,
      case
        when days_obsolete > 0 then 'Y'
        else 'N'
      end as obsolete,
      RETCNDC0_ETC_NDC.ETC_ID AS drugcat,
      RETCTBL0_ETC_ID.ETC_ULTIMATE_PARENT_ETC_ID AS druggroup

    FROM
      fdb..RMINDC1_NDC_MEDID
      LEFT JOIN fdb..RNDC14_NDC_MSTR ON RNDC14_NDC_MSTR.NDC = RMINDC1_NDC_MEDID.NDC
      LEFT JOIN fdb..RETCNDC0_ETC_NDC ON RETCNDC0_ETC_NDC.NDC = RMINDC1_NDC_MEDID.NDC
      LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID

			LEFT JOIN fdb..RETCTBL0_ETC_ID ON RETCTBL0_ETC_ID.ETC_ID = RETCNDC0_ETC_NDC.ETC_ID
      LEFT JOIN fdb..RGCNSEQ4_GCNSEQNO_MSTR ON RGCNSEQ4_GCNSEQNO_MSTR.GCN_SEQNO = RMIID1_MED.GCN_SEQNO

      LEFT JOIN fdb..RMIDFID1_ROUTED_DOSE_FORM_MED ON RMIDFID1_ROUTED_DOSE_FORM_MED.ROUTED_DOSAGE_FORM_MED_ID = RMIID1_MED.ROUTED_DOSAGE_FORM_MED_ID
      LEFT JOIN fdb..RMIDFD1_DOSE_FORM ON RMIDFD1_DOSE_FORM.MED_DOSAGE_FORM_ID = RMIDFID1_ROUTED_DOSE_FORM_MED.MED_DOSAGE_FORM_ID
      LEFT JOIN fdb..RROUTED3_ROUTE_DESC ON RGCNSEQ4_GCNSEQNO_MSTR.GCRT = RROUTED3_ROUTE_DESC.GCRT

      LEFT JOIN ibex..fdb_brand_name ON fdb_brand_name.MEDID = RMIID1_MED.MEDID
      LEFT JOIN ibex..fdb_allergy_name ON fdb_allergy_name.MEDID = RMIID1_MED.MEDID
      LEFT JOIN ibex..fdb_ndc_info ON fdb_ndc_info.ndc = RMINDC1_NDC_MEDID.NDC

			LEFT JOIN fdb..rxn_ndc_rxcui ON rxn_ndc_rxcui.ndc = RMINDC1_NDC_MEDID.NDC

    WHERE
      RMIID1_MED.MED_STATUS_CD IN (0,3)
      AND RETCNDC0_ETC_NDC.ETC_COMMON_USE_IND = 1
      AND ] . $where;

  my @denorm_list;
  while (my $res = $self->{'db'}->select_rows($sql, @_)) {
    $cached_meds{$res->{'ndc'}} = $res;
    push @denorm_list, $res;
  }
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
  if ($action eq 'new') {
    my @gets;
    while (my $res = $self->{'db'}->select_rows('
      SELECT ETC_ID AS id, ETC_NAME AS name FROM fdb..RETCTBL0_ETC_ID WHERE ETC_ULTIMATE_PARENT_ETC_ID=0
      AND ETC_ID NOT IN (SELECT id FROM ibex..idx WHERE site=? AND type=? AND misc=?)',
      $site, 'BC', 'M'
    ) ) {
      push @gets, $res;
    }
    return @gets;
  }
  elsif ($action eq 'add') {
    $self->{'db'}->execute( "
      INSERT INTO ibex..idx ( type, site, id, status, name, misc, misc2, misc3, misc4 )
        SELECT 'BC', $site, ETC_ID, 'I', ETC_NAME, 'M' , '', '', ''
        FROM fdb..RETCTBL0_ETC_ID WHERE ETC_ULTIMATE_PARENT_ETC_ID=0
        AND ETC_ID NOT IN (SELECT id FROM ibex..idx WHERE site=? AND type=? AND misc=?)",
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
      SELECT 'BC', $site, ETC_ID, 'A', ETC_NAME, 'M' , '', '', ''
      FROM fdb..RETCTBL0_ETC_ID WHERE ETC_ULTIMATE_PARENT_ETC_ID=0" );
}

sub vendor_name {
  return 'FDB';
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
    "SELECT $top rxl.*, md.DEA AS dea_schedule, case when md.HCFA_TYP = 2 then 'O' else 'R' end as rx_otc
     FROM $formulary_match rxl LEFT JOIN fdb..RNDC14_NDC_MSTR AS md ON md.ndc=rxl.ndc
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
