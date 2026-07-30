use strict;

## Package: IBEX::Medication::Component
##
## Purpose: A medication component makes up the drug information for a IBEX::Medication
##          It is the details of the drug regarding an IBEX::Medication
##          An IBEX::Medication contains a collection of IBEX::Medication::Component objects
##          The lack of an IBEX:Medication::Component probably means that the IBEX::Medication is a free text med
##
## Methods: new
##          DESTROY
##          get_combo_name
##          get_cvx_code
##          get_dose_unit_description
##          get_entered_rate_unit_description
##          get_entered_unit_description
##          get_entered_unit_printed_description
##          get_full_name
##          get_name
##          get_parent_route
##          get_printed_name
##          get_route_description
##          load_from_group
##          load_from_patient
##          new_from_drug_id
##          new_from_packaging_id
##          update_medord_details
##          no_wlr
##          save
##          _drug_lookup
##          _get_field
##          _set_field
##          _set_ref_to_route
##          _unbind
##          AUTOLOAD
##
## Tests:
##
## Notes: Any *_description methods provide the expanded names of the items based on the 'idx' codesets
package IBEX::Medication::Component;

use parent 'IBEX::Medication::Common';

use DBI;
use IBEX::DrugDB;
use vars qw/$AUTOLOAD/;
use constant MED_DETAILS_FIELDS => (
  qw(brand_name active_name drug_route drug_form drug_form_id drug_strength drug_db_type active_id drug_id packaging_id drug_category_id entered_dose entered_unit service type procedure_code product_code rxcui)
);
use constant MULTUM_DRUG_DB  => 'M';
use constant FDB_DRUG_DB     => 'F';
use constant MEDISPAN_DRUG_DB => '2';
use constant DEFAULT_DRUG_DB => MULTUM_DRUG_DB;
use constant AUTO_SET        => qw(entered_dose entered_unit type product_code procedure_code brand_name);
use constant AUTO_GET => (
  AUTO_SET,
  qw(drug_strength drug_form drug_form_id drug_route active_name drug_id packaging_id active_id drug_category_id service type med_name cvx_code rxcui)
);

use constant {
  TYPE_ADDITIVE => 'A',
  TYPE_BASE => 'B',
  TYPE_DRUG => 'D',
};

use constant MED_DETAILS_FIELDS_SQL_TYPE => {
  'site' => DBI::SQL_TINYINT,
  'ibex' => DBI::SQL_CHAR,
  'type' => DBI::SQL_CHAR,
  'losecs' => DBI::SQL_INTEGER,
  'brand_name' => DBI::SQL_VARCHAR,
  'active_name' => DBI::SQL_VARCHAR,
  'drug_route' => DBI::SQL_VARCHAR,
  'drug_form' => DBI::SQL_VARCHAR,
  'drug_form_id' => DBI::SQL_VARCHAR,
  'drug_strength' => DBI::SQL_VARCHAR,
  'drug_db_type' => DBI::SQL_VARCHAR,
  'active_id' => DBI::SQL_VARCHAR,
  'drug_id' => DBI::SQL_VARCHAR,
  'packaging_id' => DBI::SQL_VARCHAR,
  'drug_category_id' => DBI::SQL_VARCHAR,
  'entered_dose' => DBI::SQL_VARCHAR,
  'entered_unit' => DBI::SQL_VARCHAR,
  'product_code' => DBI::SQL_INTEGER,
  'procedure_code' => DBI::SQL_INTEGER,
  'rxcui' => DBI::SQL_INTEGER,
};


## Method: new
##
## Purpose: create a new IBEX::Medication::Component object
##
## Parameters: 0 - an IBEX::DB object
##             1 -
##
## Returns:
sub new {
  my ( $class, $db, $db_type, $org_site ) = @_;
  die __PACKAGE__ . ' needs database handle' unless $db;
  my ($org, $site);

  if (ref $org_site) {
    if (ref $org_site eq 'IBEX::Org') {
      $org = $org_site;
      $site = $org->site;
    }
    else {
      $site = $org_site->{'site'};
    }
  }
  elsif ($org_site) {
    $site = $org_site;
  }
  else {
    $site = $IBEX::AUTH::USER_SITE;
  }

  unless ($org) {
    require IBEX::Org;
    $org = IBEX::Org->new($org_site);
  }

  my $self = bless {
    'db'           => $db,
    'drug_db_type' => $db_type || DEFAULT_DRUG_DB,
    'drug_db'      => IBEX::DrugDB->new($org, $db),
    'org'          => $org,
    'site'         => $site,
  }, $class;

  $self->_init($db, $site);
  return $self;
}

## Method: DESTROY
##
## Purpose: Handle destroying an object, but not wiping away cached info
##
## Parameters: None
##
## Returns: None
sub DESTROY {
  my $self = shift;
  $self->_object_destroy();
}

sub new_from_data {
  my ( $class, $db, $drug_db, $data ) = @_;
  die __PACKAGE__ . ' needs database handle' unless $db;

  ## deref so we don't change the original
  my %modifiable_data = %{$data};
  $modifiable_data{'db'} = $db;
  $modifiable_data{'drug_db'} = $drug_db;
  $modifiable_data{'drug_db_type'} = $drug_db->get_basic_info('code');

  my $self = bless \%modifiable_data, $class;

  $self->_init($db, $data->{'site'});
  return $self;
}

## Method: get_combo_name
##
## Purpose: get the name of the drug in the form for when it is a combo drug
##
## Parameters: None
##
## Returns: string name and other fields for combo display of drug
sub get_combo_name {
  my $self = shift;
  return $self->get_name() . ' [' . $self->get_dose_unit_description() . ']';
}

## Method: get_cvx_code
##
## Purpose: get the CVX code (used for immunizations) for the component
##
## Parameters: None
##
## Returns: string for the cvx code, if it exists for the component
sub get_cvx_code {
  my $self = shift;
  my $cvx;
  if ($self->{'drug_db'}->{'vendor'} eq MEDISPAN_DRUG_DB()) {
    my @ndcs = $self->{'drug_db'}->get_alternate_ndcs();
    my $sql = 'select top 1 cvx_code from cvx_link where ndc in(' . join(',', ('?' x @ndcs)) . ')';
    $cvx = $self->{'db'}->select_row($sql, @ndcs)->{'cvx_code'};
  }
  else {
    $cvx = $self->{'cvx_code'};
  }

  return $cvx;
}

## Method: get_dose_unit_description
##
## Purpose: Get the display for the dose units
##
## Parameters: None
##
## Returns: If printing, gets the printed unit description
##          Gets the regular description otherwise
sub get_dose_unit_description {
  my $self      = shift;
  my $dose_unit = $self->get_entered_dose();
  $dose_unit = '*' if $dose_unit !~ /\S/;
  if ( $dose_unit =~ /\S/ && $self->get_entered_unit() ) {
    $dose_unit .= ' ' . ($self->{'printed_unit'} ? $self->get_entered_unit_printed_description() : $self->get_entered_unit_description());
  }
  return $dose_unit;
}

## Method: get_entered_rate_unit_description
##
## Purpose: Get the unit for the drug
##
## Parameters: None
##
## Returns: The text for the unit
sub get_entered_rate_unit_description {
  my $self = shift;
  return $self->_get_description('BE', $self->get_rate_unit());
}

## Method: get_entered_unit_description
##
## Purpose: Get the unit for the drug
##
## Parameters: None
##
## Returns: The text for the unit
sub get_entered_unit_description {
  my $self = shift;
  return $self->_get_description('BE', $self->get_entered_unit());
}

## Method: get_entered_unit_printed_description
##
## Purpose: Get the display of the unit for a printout
##
## Parameters: None
##
## Returns: The text of the unit
sub get_entered_unit_printed_description {
  my $self = shift;
  $self->_get_printed_description( 'BE', $self->get_entered_unit() );
}

## Method: get_full_name
##
## Purpose: Get the full name for the component (including route and strength)
##
## Parameters: None
##
## Returns: The complete name of the drug
sub get_full_name {
  my $self = shift;

  # The only code that would normally call for a component full name is for a combo-medication component
  # The coponents of Combo medications are displayed in a unique fashion
  return $self->get_name() . ' [' . $self->get_dose_unit_description() . ']' if $self->{'is_combo'};

  my $strength  = $self->{'show_drug_strength'} ? $self->get_drug_strength() : '';
  my $drug_form = $self->{'show_drug_form'}     ? $self->{'drug_form'}     : '';
  my $route = $self->get_route_description();
  my $name  = $self->get_name();
  if (($strength and $self->{'show_drug_strength'}) or ($drug_form and $self->{'show_drug_form'})) {
    $name .= ' :'  ;

    $name .= ' ' . $strength  if $self->{'show_drug_strength'} and $strength;
    $name .= ' ' . $drug_form if $self->{'show_drug_form'}     and $drug_form;
  }
  $name .= ' : ' . $route if $route;
  return $name;
}

## Method: get_name
##
## Purpose: get the drug name portion of the name
##
## Parameters: None
##
## Returns: string name of drug
sub get_name {
  my $self = shift;
  if ($self->{'brand_name'} eq $self->{'active_name'} || $self->{'active_name'} !~ /\S/) {
    return $self->{'brand_name'};
  }
  else {
    return $self->{'brand_name'} . ' (' . $self->{'active_name'} . ')';
  }
}

## Method: get_parent_route
##
## Purpose: get the route of the component as read from the parent that this IBEX::Medication::Component has been added to
##          (reference to scalar in the IBEX::Medication obj)
##
## Parameters: None
##
## Returns: string route of parent for component
sub get_parent_route {
  my $self = shift;
  my $ref  = $self->{'parent_route'};
  if (ref $ref) {
    return ${$ref};
  }
  return;
}

## Method: get_printed_name
##
## Purpose: get the full name of the component using the pharmacy base values
##          the full name is actually made up of various fields
##
## Parameters: None
##
## Returns: the component's full name, usable for a printout
sub get_printed_name {
  my $self = shift;
  $self->{'printed_unit'} = 1;
  return $self->get_full_name();
}

## Method: get_route_description
##
## Purpose: Get the description for the component's route
##
## Parameters: None
##
## Returns: The route
sub get_route_description {
  my $self = shift;
  return $self->_get_description( 'AC', $self->get_drug_route() );
}

## Method: load_from_group
##
## Purpose: Reconstitute a IBEX::Medication::Component object from the database
##
## Parameters: 0 - database handle (will be converted to IBEX::DB)
##             1 - selector from the 'grp' table of a component of a medication
##
## Returns: IBEX::Medication::Component object or throws exception if can not load
##
## Notes: there is usually no need to call this directly, the method in IBEX::Medication will call it for you
sub load_from_group {
  my ( $class, $db, $group_id, $site, $type ) = @_;
  my $self = $class->new($db, undef, $site);
  if ( !$group_id || !$site ) {
    die "Bad parms for " . __PACKAGE__ . "->load_from_group";
  }

  my $med = $self->{'db'}->select_row_sp('pc_meds_load_group', {'group_id' => $group_id});
  $self->_drug_lookup(undef, $med->{'code'}, 1);

  $self->set_type($med->{'type'});

  if ($med->{'product_code'}) {
    $self->set_product_code($med->{'product_code'});
    $self->set_procedure_code($med->{'procedure_code'});
  }

  if ($type eq 'X' || $type eq 'V') {
    $self->{'entered_dose'} = ( $med->{'dose'} !~ /\S/ ) ? '*' : $med->{'dose'};
    $self->{'entered_unit'} = $med->{'unit'};
  }
  $self->{'brand_name'} = (split ' : ', $med->{'name'})[0];
	$self->{'component_code'} = $med->{'code'};

  return $self;
}

## Method: load_from_patient
##
## Purpose: reconstitute a IBEX::Medication::Component object from the database
##
## Parameters: 0 - database handle (will be converted to IBEX::DB)
##             1 - med_details.id
##             2 - site number
##
## Returns: IBEX::Medication::Component object or throws exception if can not load
##
## Notes: there is usually no need to call this directly, the methods in IBEX::Medication will call it for you
sub load_from_patient {
  my ( $class, $db, $id, $site ) = @_;
  my $self = $class->new($db, undef, $site);

  if ( !$id ) {
    die( "Bad parms for " . __PACKAGE__ . "->load_from_patient" );
  }
  my $order = $self->{'db'}->select_row_sp('pc_meds_get_details', {'id' => $id});
  if ( !$order->{'id'} ) {
    if ( $self->{'db'}->error() ) {
      die( $self->{'db'}->error() );
    }
    else {
      die "Medication component $id does not exist";
    }
  }
  foreach my $ao ( keys( %{ $order } ) ) {
    $self->{ $ao } = $order->{ $ao };
  }
  return $self;
}

## Method: new_from_drug_id
##
## Purpose: create a new IBEX::Medication::Component object from a drug_id (with multum, that equals multum number)
##
## Parameters: 0 - database handle (will be converted to IBEX::DB)
##             1 - optional database type (MULTUM_DRUG_DB or FDB_DRUG_DB). This will use the default database id if left blank.
##             2 - drug_id (multum number with multum; gcn number with fdb)
##             3 - optional drug brand name to use to create drug component. This is needed because the drug identifier is not specific enough to look up the intended drug name
##
## Returns: IBEX::Medication::Component object or throws exception if can not load
sub new_from_drug_id {
  my ( $class, $db, $db_type, $drug_id, $drug_brand, $site ) = @_;
  my $self = $class->new($db, $db_type, $site);
  $self->_drug_lookup( $drug_id, undef );
  if ($drug_brand) {
    $self->_set_field('brand_name', $drug_brand);
  }
  return $self;
}

## Method: new_from_packaging_id
##
## Purpose: create a new IBEX::Medication::Component object from a packaging id (ndc code in multum)
##
## Parameters: 0 - database handle (will be converted to IBEX::DB)
##             1 - optional database type (MULTUM_DRUG_DB or FDB_DRUG_DB). This will use the default database id if left blank.
##             2 - packaging id (ndc code with multum and fdb)
##             3 - an IBEX::Org object
##
## Returns: IBEX::Medication::Component object or throws exception if can not load
sub new_from_packaging_id {
  my ( $class, $db, $db_type, $packaging_id, $org ) = @_;
  my $self = $class->new($db, $db_type, $org);
  my $clone = $self->_cached_ndc($packaging_id);
  if ( $clone ) {
    $self->{ $_ } = $clone->{ $_ } foreach keys %{ $clone };
  }
  else {
    $self->_drug_lookup(undef, $packaging_id);
  }
  return $self;
}

# Method:  update_medord_details
# Purpose: Used with new medication orders from save method and external callers to create entry in medord_details table
#
# Params: 0 losecs
# Returns: boolean
#
sub update_medord_details {
  my ( $self, $site, $ibex, $losecs, $order_number, $user_number, $drug_name ) = @_;

  # create medord_details entry
  my $medord_details_sql = "INSERT INTO medord_details (site, ibex, losecs, unit, status, alienkey, name ) VALUES ( ?,?,?,?,?,?,? )";
  my $result = $self->{'db'}->execute( $medord_details_sql, $self->{'site'}, $ibex, $losecs, $order_number, 'A', $user_number, $drug_name );

  return ( $result ? 1 : 0 );
}

## Method: no_wlr
##
## Purpose: Set/clear the no_wlr flag for a component. When set, the save() routine
##          call for a component will not call IBEX::Utils::wlr, but will still
##          generate a DTFL entry.
##
## Parameters: 0 - $no_wlr_flag (boolean)
##
## Returns: None
sub no_wlr {
  my $self = shift;
  my $no_wlr_flag = shift;

  $self->{'no_wlr'} = $no_wlr_flag;

  return;
}

## Method: save
##
## Purpose: Save a IBEX::Medication::Component in the database
##
## Parameters: 0 - $IBEX
##             1 - $SITE
##             2 - losecs from IBEX::Medication record that this component belongs to
##
## Returns: id of new or updated row (med_details.id) on success, false otherwise
##
## Notes: There is usually not a reason to call this directly. IBEX::Medication will call it when appropriate.
sub save {
  my $self = shift;
  my ( $ibex, $site, $losecs ) = @_;
  $self->{'ibex'}   = $self->{'ibex'}   || $ibex;
  $self->{'site'}   = $self->{'site'}   || $site;
  $self->{'losecs'} = $self->{'losecs'} || $losecs;
  if ( !$self->{'ibex'} || !$self->{'site'} ) {
    die( "No patient for " . __PACKAGE__ . '::save' );
  }
  my ($ret, $sql, $error, @add_fields);
  $self->{'packaging_id'} ||= $self->{'ndc'};
  $self->{'brand_name'} ||= $self->{'med_name'};
  $self->{'drug_id'} ||= $self->{'multum'};

  if ( $self->{'id'} ) {
    #update existing row
    $sql = 'UPDATE med_details SET ' . join ( ', ', map { $_.'=?'} MED_DETAILS_FIELDS ) . ' WHERE id=?';
    if ($self->{'db'}->execute($sql, map { $self->{$_} } MED_DETAILS_FIELDS, $self->{'id'})) {
      $ret = $self->{'id'};
    }
    $error = $self->{'db'}->error();
  }
  else {
    #insert new row
    @add_fields = ( 'ibex', 'site', 'losecs' );
    my @sql_params = map { {'name' => $_, 'value' => $self->{$_}, 'type' => MED_DETAILS_FIELDS_SQL_TYPE->{$_}} } grep { $self->{$_} =~ /\S/ } @add_fields, MED_DETAILS_FIELDS;
    $ret = $self->{'id'} = $self->{'db'}->select_row_sp('pc_meds_order_details', \@sql_params)->{'med_details_id'};

    $error = $self->{'db'}->error();
  }
  if ( $error ) {
    require IBEX::Utils;
    undef $self->{'id'};
    $sql .= "\n (" . join(', ', map { "$_ = '$self->{$_}'" } grep { $self->{$_} =~ /\S/ } @add_fields, MED_DETAILS_FIELDS) . ')';
    IBEX::Utils::dtfl( $sql, $error, IBEX::Utils::get_root(), $self->{'site'} );
    IBEX::Utils::wlr( 'F' ) if ($ENV{'REQUEST_METHOD'} && !$self->{'no_wlr'});
    return;
  }
  return $ret;
}

sub set_drug_info {
  my $self = shift;
  my $drug_info = shift;

  my $packaging_id = $drug_info->{'ndc'} || $drug_info->{'packaging_id'};

  my %ndc;
  # load the information for this drug and create a cache entry for this drug that can be cloned if requested again.
  foreach my $afld ( keys( %{ $drug_info } ) ) {
    $self->{ IBEX::Medication::Common::MULTUM_OBJ_MAP()->{ $afld } || $afld } = $drug_info->{ $afld };
    $ndc{ IBEX::Medication::Common::MULTUM_OBJ_MAP()->{ $afld }    || $afld } = $drug_info->{ $afld }
  }
  if ($packaging_id) {
    $self->_cached_ndc($packaging_id, \%ndc);
  }
  return \%ndc;
}

## Method: _drug_lookup
##
## Purpose: internal lookup of drug information regarding the current drug
##
## Parameters: 0 - The drug id
##             1 - packaging id
##             2 - flag indicating not to get equivalents
##
## Returns:
sub _drug_lookup {
  my $self = shift;
  my ( $drug_id, $packaging_id, $no_equivalent ) = @_;
  my $res;
  my $db = $self->{'db'};

  if ($packaging_id) {
    my $medication = IBEX::Medication->new($db, undef, $self->{'org'});

    $res = $medication->get_drug_info_from_ndc($packaging_id);

    if (!$res->{'ndc'} && !$no_equivalent) {
      # If the drug existed at one time, get the multum ID and see if any equivalents are available
      my $equiv = $self->{'drug_db'}->get_drug_info_by_formulation_id($drug_id)->[0] || {};
      $equiv->{'equivalent'} = 1 if $equiv->{'ndc'};
      $res = $equiv;
    }
  }
  elsif ($drug_id) {
    # Attempt to select a drug based on the 'multum' ID. This will grab the first returned name
    require IBEX::Medication;
    $res = $self->{'drug_db'}->get_drug_info_by_formulation_id($drug_id)->[0];
  }

  return $self->set_drug_info($res);
}

## Method: _get_field
##
## Purpose: Get a specific field
##
## Parameters: 0 - the field whose value is wanted
##
## Returns: The value of the field
##
## Notes: see AUTO_GET above
sub _get_field {
  my $self = shift;
  my $field = shift;
  return $self->{ $field };
}

## Method: _set_field
##
## Purpose: Update a specific field to a new value
##
## Parameters: 0 - the field to UPDATE
##             1 - new value for the field
##
## Returns: $self if the update was successful, undef otherwise
##
## Notes: see AUTO_SET above
sub _set_field {
  my $self = shift;
  my ( $field, $val ) = @_;
  my $good = 1;
  if ( $self->{'id'} ) {
    my $id = $self->{'id'};
    $good = $self->{'db'}->execute("UPDATE med_details SET $field = ? WHERE id = ?", $val, $id);
  }
  if ($good) {
    $self->{ $field } = $val;
    return $self;
  }
  return;
}

## Method: _set_ref_to_route
##
## Purpose: Set the reference to the parent drug's route
##
## Parameters: a reference to the parent drug's route
##
## Returns: None
##
## Notes: see get_parent_route
sub _set_ref_to_route {
  my $self = shift;
  my $ref_route = shift;
  $self->{'parent_route'} = $ref_route;
  return;
}

## Method: _unbind
##
## Purpose: clear out identifying info so cached data can still be used
##
## Parameters: None
##
## Returns: None
sub _unbind {
  my $self = shift;
  foreach my $field (qw(ibex site losecs id)) {
    undef $self->{$field};
  }
  return;
}

## Method: AUTOLOAD
##
## Purpose: auto-generated get/set methods. See AUTO_GET AUTO_SET
##
## Parameters: Varies
##
## Returns: Varies
sub AUTOLOAD {
  my $function = $AUTOLOAD;
  my $pkg      = __PACKAGE__;
  $function =~ s/^$pkg\:\://o;
  if ( $function =~ /^set_(.+)/ ) {
    my $field = $1;
    if ( grep { $field eq $_ } AUTO_SET ) {
      my $self = shift;
      return $self->_set_field( $field, $_[0] );
    }
    else {
      die "$field is not an auto-set field";
    }
  }
  elsif ( $function =~ /^get_(.+)/ ) {
    my $field = $1;
    if ( grep { $field eq $_ } AUTO_GET ) {
      my $self = shift;
      return $self->_get_field( $field, $_[0] );
    }
    else {
      die "$field is not an auto-get field";
    }
  }
  else {
    die $AUTOLOAD . ' is not a known subroutine';
  }
}

1;