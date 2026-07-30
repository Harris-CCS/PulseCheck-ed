use strict;

# Package: IBEX::EMR::XML
#
# Purpose: Generate an XML view of allergy and medication entries
#
# Methods: new

package IBEX::AlgMed::XML;
use feature 'state';

use XML::Writer;
use Scalar::Util qw(blessed);

use IBEX::AlgMed;
use IBEX::DB;
use IBEX::DrugDB;
use IBEX::EMR::XML;
use IBEX::Escape;
use IBEX::Medication;

use constant {
  ESCAPE => IBEX::EMR::XML::ESCAPE(),

  # Database entry status flags
  DB_INACTIVE => IBEX::EMR::XML::DB_INACTIVE(),
  DB_ACTIVE   => IBEX::EMR::XML::DB_ACTIVE(),

};

use constant ACTION_VALUES => {
  # Allergy/Current medication PulseCheck options
  IBEX::AlgMed::ACTIVATE()   => 'ADD',
  IBEX::AlgMed::INACTIVATE() => 'REMOVE',
  IBEX::AlgMed::CONFIRMED()  => 'CONFIRMED',
  IBEX::AlgMed::REJECTED()   => 'REJECTED',
  'E'                        => 'EDITED',
};


# Default arguments
use constant DEFAULT_ARGUMENTS => { 'db' => undef, };

# Did not use constant IBEX::EMR::XML::DRS_FIELDS() because
# order of keys is diffirent than what is output in _make_allergies_and_meds.
# To match order in _make_allergies_and_meds, it was necessary to create the hash
# with the keys in the correct order.
use constant DRS_FIELDS => {
  'mln'    => 'medical_license',
  'npi'    => 'npi',
  'first'  => 'first',
  'hospid' => 'hospid',
  'num'    => 'num',
  'last'   => 'last',
  'init'   => 'init',
};

## Method:  new
## Purpose: Constructor for TransferTool::POE::Base that will
##          initialize the object
## Params:  none
## Returns: self
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;
}

# Method:  generate_allergy_xml
# Purpose: Create an <allergy> element for a patient allergy
#
# Params:  0: alg.num or hashref containing IBEX.alg fields for that allergy
#          1: patient's site
#          2: trigger action (optional)
#          3: IBEX::Org
#
# Returns: XML String
sub generate_allergy_xml {
  my ( $self, $allergy, $site, $trigger_action, $org ) = @_;

  # Can either be a SCALAR containing the IBEX.alg.num for
  # the allergy or a HASHREF containing the fields from IBEX.alg
  if (( defined $allergy && ! ref($allergy)) && $allergy =~ /^\d+$/ ) {
    $allergy= $self->_get_alg_fields($allergy);
  }
  elsif ( ref($allergy) ne 'HASH' ) {
    die "Invalid call to create_allergy_xml.  \$allergy must be either a HASH ref or alg.num";
  }

  # Initialize XML::Writer all output will be
  # saved in the $xml variable
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml, DATA_MODE => 1);

  # Start <allergy> element
  my $attributes = {
    'multum_drug_id'     => $allergy->{ 'drug' } ? $allergy->{ 'drug' } : '',
    'multum_class_id'    => $allergy->{ 'class' },
    'multum_category_id' => $allergy->{ 'cat' },
    'id'                 => $allergy->{ 'num' },
    'is_inactive'        => ( $allergy->{ 'status' } eq IBEX::Medication::INACTIVE() ),
  };

  # Add trigger action (if defined)
  if ( defined $trigger_action ) {
    $attributes->{ 'action' } = ACTION_VALUES()->{ $trigger_action };
  }
  $writer->startTag( 'allergy', %{ $attributes } );

  # Add name and entry_timestamp_element
  $writer->dataElement( 'name',            $allergy->{ 'name' } );
  $writer->dataElement( 'entry_timestamp', $allergy->{ 'dateadd' } );
  $self->_user_element( $writer, 'entry_user', $allergy->{ 'usr' } );

  # If allergy is no longer active, add inactive_timestamp and inactive_user
  if ( $allergy->{ 'status' } eq DB_INACTIVE ) {
    $writer->dataElement( 'inactive_timestamp', $allergy->{ 'datechg' } );
    $self->_user_element( $writer, 'inactive_user', $allergy->{ 'usrchg' } );
  }
  $writer->dataElement( 'comment', $allergy->{ 'cmt' } );

  # Add coded elements reaction, severity and source
  IBEX::AlgMed::resolve_codes( $allergy, $site, $self->db() );
  foreach ( 'reaction', 'severity', 'source' ) {
    $writer->dataElement(
      $_,
      IBEX::Escape::html_unescape( $allergy->{ $_ . '_text' } ),
      code => $allergy->{ $_ }
    );
  }

  # If allergy is no longer active, add inactivation_reason.
  # NOT: Cannot add to first status check above because of order of elements has
  # remain the same to keep backward's compatiblity.
  if ( $allergy->{ 'status' } eq DB_INACTIVE ) {
    $writer->dataElement( 'inactivation_reason',
      $allergy->{ 'inactivation_reason' } );
  }

  # Add additional elements
  $writer->dataElement( 'previous_visit_number', $allergy->{ 'previous_visit_num' } );
  $writer->dataElement( 'rxcui', $allergy->{ 'rxcui' } );
  $writer->dataElement( 'rxcui_description', $self->_rxcui_description_lookup($allergy, $org) ),
  $writer->dataElement( $self->{'main_drug_code_mnemonic'}, $allergy->{ 'ndc' } );
  $writer->dataElement( 'alg_drug_id',     $allergy->{ 'alg_drug_id' } );
  $writer->dataElement( 'entered_name',    $allergy->{ 'entered_name' } );
  $writer->dataElement( 'entered_drug_id', $allergy->{ 'entered_drug_id' } );
  $writer->dataElement( 'vendor',          $allergy->{ 'vendor' } );
  $writer->dataElement( 'vendor_oid',      $allergy->{ 'vendor_oid' } );
  $writer->dataElement( 'actionstatus',    $allergy->{ 'actionstatus' } );
  $writer->dataElement( 'actionstatus_description', IBEX::AlgMed::get_status_description( $allergy->{ 'actionstatus' } ) );
  $writer->dataElement( 'alt_name',    $allergy->{ 'alt_name' } );
  $writer->dataElement( 'mnemonic',    IBEX::AlgMed::get_allergy_mnemonic($allergy, $site, $self->db()));
  $writer->dataElement( 'med_name',    $allergy->{ 'med_name' } );
  $writer->dataElement( 'med_drug_id', $allergy->{ 'med_drug_id' } );
  $writer->dataElement( 'provider',    $allergy->{ 'provider' } );

  # Add additional parent and entered elements
  foreach (
    'parent_name',  'parent_id',           'parent_vendor',
    'parent_rxcui', 'entered_parent_name', 'entered_parent_id'
      )
  {
    $writer->dataElement( $_, $allergy->{ $_ } );
  }
  $writer->dataElement( 'parent_mnemonic', IBEX::AlgMed::get_allergy_parent_mnemonic($allergy, $site, $self->db()));

  # Close tag
  $writer->endTag('allergy');

  # Return XML
  return $xml;

}

# Method:  generate_medication_xml
# Purpose: Create an <medication> element for a patient medication
#
# Params:  0: alg.num or hashref containing IBEX.alg fields for that medication
#          1: patient's site
#          2: trigger action (optional)
#          3: IBEX::Org
#
# Returns: XML String
sub generate_medication_xml {
  my ( $self, $medication, $site, $trigger_action, $org ) = @_;

  # Can either be a SCALAR containing the IBEX.alg.num for
  # the medication or a HASHREF containing the fields from IBEX.alg
  if (( defined $medication && ! ref($medication)) && $medication =~ /^\d+$/ ) {
    $medication= $self->_get_alg_fields($medication);
  }
  elsif ( ref($medication) ne 'HASH' ) {
    die
        "Invalid call to create_allergy_xml. \$medication must be either a HASH ref or alg.num";
  }

  # Initialize XML::Writer all output will be
  # saved in the $xml variable
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml, DATA_MODE => 1 );

  # Start <medication> element
  my $attributes = {
    'multum_drug_id',
    $medication->{ 'drug' } ? $medication->{ 'drug' } : '',
    'id',
    $medication->{ 'num' },
    'is_inactive',
    ( $medication->{ 'status' } eq IBEX::Medication::INACTIVE() ),
  };

  # Add trigger action (if defined)
  if ( defined $trigger_action ) {
    $attributes->{ 'action' } = ACTION_VALUES()->{ $trigger_action };
  }
  $writer->startTag( 'medication', %{ $attributes } );

  # Add name and entry_timestamp_element
  $writer->dataElement( 'name',            $medication->{ 'name' } );
  $writer->dataElement( 'entry_timestamp', $medication->{ 'dateadd' } );
  $self->_user_element( $writer, 'entry_user', $medication->{ 'usr' } );

 # If medication is no longer active, add inactive_timestamp and inactive_user
  if ( $medication->{ 'status' } eq IBEX::Medication::INACTIVE() ) {
    $writer->dataElement( 'inactive_timestamp', $medication->{ 'datechg' } );
    $self->_user_element( $writer, 'inactive_user',
      $medication->{ 'usrchg' } );
  }

  # Resolve coding/descriptions
  IBEX::AlgMed::resolve_codes( $medication, $site, $self->db() );

  # Add additional elements
  $writer->dataElement( 'is_multidrug_component', $medication->{ 'multi' } );
  $writer->dataElement( 'comment',                $medication->{ 'cmt' } );
  $writer->dataElement( 'dose',                   $medication->{ 'dose' } );
  $writer->dataElement( 'unit',                   $medication->{ 'unit' } );
  $writer->dataElement( 'route',                  $medication->{ 'route' } );
  $writer->dataElement( 'schedule',               $medication->{ 'sched' } );
  $writer->dataElement( 'last_taken',             $medication->{ 'taken' } );
  $writer->dataElement( 'reconciliation_status', $medication->{ 'recstat' } );
  $writer->dataElement( 'reconciliation_note', $medication->{ 'recnotes' } );
  $writer->dataElement( 'rxcui',               $medication->{ 'rxcui' } );
  $writer->dataElement( 'rxcui_description', $self->_rxcui_description_lookup($medication, $org) );
  $writer->dataElement( $self->{'main_drug_code_mnemonic'}, $medication->{ 'ndc' } );
  $writer->dataElement( 'entered_name', $medication->{ 'entered_name' } );
  $writer->dataElement( 'entered_drug_id', $medication->{ 'entered_drug_id' } );
  $writer->dataElement( 'vendor',       $medication->{ 'vendor' } );
  $writer->dataElement( 'vendor_oid',   $medication->{ 'vendor_oid' } );
  $writer->dataElement( 'doseform',     $self->_get_dose_form($medication, $org) );
  $writer->dataElement( 'actionstatus', $medication->{ 'actionstatus' } );
  $writer->dataElement( 'actionstatus_description', IBEX::AlgMed::get_status_description( $medication->{ 'actionstatus' } ) );
  $writer->dataElement( 'alt_name', $medication->{ 'alt_name' } );
  $writer->dataElement( 'mnemonic', IBEX::AlgMed::get_medication_mnemonic($medication->{'ndc'}, $site, $self->db()) );
  $writer->dataElement( 'med_name',          $medication->{ 'med_name' } );
  $writer->dataElement( 'med_drug_id',       $medication->{ 'med_drug_id' } );
  $writer->dataElement( 'provider',          $medication->{ 'provider' } );
  $writer->dataElement( 'unit_description',  $medication->{ 'unit_text' } );
  $writer->dataElement( 'route_description', $medication->{ 'route_text' } );
  $writer->dataElement( 'schedule_description',
    $medication->{ 'sched_text' } );
  $writer->dataElement( 'form_id', $medication->{ 'form_id' } );

  # Close tag
  $writer->endTag('medication');

  # Return XML
  return $xml;

}

# Method:  generate_xml
# Purpose: Create either an <allergy> or  <medication> element
#          for a patient drug
# Params:  0: alg.num or hashref containing IBEX.alg fields for that drug
#          1: patient's site
#
# Returns: XML String
sub generate_xml {
  my ( $self, $drug, $site, $trigger_action ) = @_;

  # Can either be a SCALAR containing the IBEX.alg.num for
  # the drug or a HASHREF containing the fields from IBEX.alg
  if (( defined $drug && ! ref($drug)) && $drug =~ /^\d+$/ ) {
    $drug = $self->_get_alg_fields($drug);
  }
  elsif ( ref($drug) ne 'HASH' ) {
    die
        "Invalid call to create_allergy_xml.  \$drug must be either a HASH ref or alg.num";
  }

  if ( $drug->{ type } eq IBEX::AlgMed::ALLERGIES() ) {
    return $self->generate_allergy_xml( $drug, $site, $trigger_action );
  }
  else {
    return $self->generate_medication_xml( $drug, $site, $trigger_action );
  }
}

## Method: db
## Purpose: IBEX::DB database handle to perform SQL queries
##
## Params:  IBEX::DB
## Returns: IBEX::DB
sub db {
  my ( $self, $db ) = @_;

  if ( defined $db ) {
    if ( blessed($db) ne 'IBEX::DB' ) {
      die ERROR_DB_NOT_IBEX_DB();
    }
    $self->{ 'db' } = $db;
  }

  return $self->{ 'db' };
}

sub _drug_db {
  my $self = shift;
  my $org = shift;
  unless (exists $self->{'_drug_dbs'}->{$org->{'site'}}) {
    $self->{'_drug_dbs'}->{$org->{'site'}} = IBEX::DrugDB->new($org, $self->db);
  }

  return $self->{'_drug_dbs'}->{$org->{'site'}};
}

# Method:  _get_alg_fields
# Purpose: Retrieve the fields from IBEX.alg table for
#          an Allergy/Medication
# Params:  num
# Returns: hashref
sub _get_alg_fields {
  my ( $self, $num ) = @_;

  my $sql = 'SELECT * FROM alg WHERE num = ?';
  my $alg = $self->db->select_row( $sql, $num );
  unless ( $num == $alg->{ num } ) {
    die sprintf( "Invalid IBEX.alg num (%s)", $num );
  }
  return $alg;
}

# Method:  _get_dose_form
# Purpose: Retrieve the actual dose form code for the medication, not the weird colon-delimited string
# Params:  0: Reference to a hash of alg/med information
#          1: an IBEX::Org object
# Returns: hashref
sub _get_dose_form {
  my $self = shift;
  my $medication = shift;
  my $org = shift;

  if ($medication->{'dose_form_code'} =~ /\S/) {
    return $medication->{'dose_form_code'};
  }

  my $drugdb = $self->_drug_db($org);

  if ($medication->{'ndc'} =~ /\S/) {
    my $info = $drugdb->get_drug_info_by_ndc([$medication->{'ndc'}]);
    return $info->[0] ? $info->[0]->{'dose_form_id'} : undef;
  }

  return;
}

# Method:  _init
# Purpose: Initializes object with default values
#          which are defined in DEFAULT_ARGUMENTS constant.
#
# Params:  string
# Returns: none
sub _init {
  my $self = shift;
  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  foreach my $property ( keys %{ $self->DEFAULT_ARGUMENTS() } ) {
    if ( defined $args_ref->{ $property } ) {
      $self->$property( $args_ref->{ $property } );
    }
    else {
      $self->$property( $self->DEFAULT_ARGUMENTS()->{ $property } );
    }
  }

  # If db is not set, create database handle
  unless ( defined $self->db() ) {
    $self->db( IBEX::DB->create() );
  }
  $self->{'_drug_dbs'} = {};

	my $drugdb = IBEX::DrugDB->new($args_ref->{'site'});
  ( $self->{'main_drug_code_mnemonic'}, $self->{'main_drug_code_tag'} ) = lc $drugdb->main_drug_code_mnemonic();
  $self->{'main_drug_code_mnemonic'} = $self->{'main_drug_code_tag'} if $self->{'main_drug_code_tag'};

  return;
}

# Method:  _staff_lookup
#
# Purpose: If necessary, look up the caregiver information for a given drs.num.
#          Uses caching, so if the value has been previously retrieved, it is
#          returned from the cache.
#
# Params:  0: drs.num value
#
# Returns: Caregiver information hash ref
sub _staff_lookup {
  my ( $self, $drsnum ) = @_;

  # Allow the return of all blank values if an undefined drs.num
  # value is passed in.
  return { map { $_, '' } values %{ DRS_FIELDS() } } unless defined $drsnum;

  # Initalize staff values.
  unless ( exists $self->{'staff'} ) {
    $self->{'staff'} = {
      0  => IBEX::EMR::XML::DEFAULT_STAFF,
      '' => IBEX::EMR::XML::DEFAULT_STAFF,
    };
  }

  unless ( exists $self->{'staff'}->{ $drsnum } ) {
    $self->{'staff'}->{ $drsnum } = $self->db()->select_row(
      'SELECT '
          . join( ',',
        map { "$_ as " . DRS_FIELDS()->{ $_ } } keys %{ DRS_FIELDS() } )
          . " FROM drs WHERE num=?",
      $drsnum
    );

    unless ( $self->{'staff'}->{ $drsnum }->{ 'num' } ) {
      $self->{'staff'}->{ $drsnum } =
          { map { $_ eq 'num' ? ( $_, 0 ) : ( $_, '' ) }
            values %{ DRS_FIELDS() } };
    }
  }

  return $self->{'staff'}->{ $drsnum };
}

# Method:  _rxcui_description_lookup
#
# Purpose: Look up description for a provided RxCUI & drug ID combo
#
# Params:  0: Reference to a hash of alg/med information
#          1: an IBEX::Org object
#
# Returns: String for RxCUI description
sub _rxcui_description_lookup {
  my $self = shift;
  my $info = shift;
  my $org = shift;

  my $rxcui = $info->{'rxcui'};
  my $drug_id = $info->{'form_id'} || $info->{'alg_drug_id'};

  return unless $rxcui && $drug_id;

  unless (exists $self->{'rxcui_description'}) {
    $self->{'rxcui_description'} = {};
  }

  unless (exists $self->{'rxcui_description'}->{$drug_id}) {
    my $drugdb  = $self->_drug_db($org);

    my $description = $drugdb->get_rx_norm_description($rxcui, $drug_id);
    if ($description) {
      $description =~ s/\s+$//;
      $self->{'rxcui_description'}->{$drug_id} = $description;
    }
  }

  return $self->{'rxcui_description'}->{$drug_id};
}

# Method:  _user_element
# Purpose: Create a user element that will contain the "Last Name, First Name"
#          as it's value.  In addition, it will have the following attributes
#            Attribute Name       Value
#            medical_license      $info->{'mln'}
#            npi                  $info->{'npi'}
#            first                $info->{'first'}
#            hospid               $info->{'hospid'}
#            num                  $info->{'num'}
#            last                 $info->{'last'}
#            init                 $info->{'init'}
#
# Params:  0: XML::Writer
#          1: element name
#          2: usr (drs.num)
#
# Returns: None
sub _user_element {
  my ( $self, $writer, $element, $usr ) = @_;

  my $info = $self->_staff_lookup($usr);
  $writer->dataElement(
    $element,
    sprintf( '%s, %s', $info->{ last }, $info->{ first } ),
    %{ $info }
  );

}

1;
