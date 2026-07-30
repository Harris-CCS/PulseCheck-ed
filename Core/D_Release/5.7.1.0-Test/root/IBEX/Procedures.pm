use strict;

## Package: IBEX::Procedures
##
## Purpose: Contain functionality related to patient procedures information
##
## Methods: new
##          get_all_fields
##          get_code
##          get_effective_times
##          get_procedures
##          get_status_code
##          _db
##          _get
##          _qualifier_lookup
##
## Tests:   IBEX_Procedures.t

package IBEX::Procedures;
use IBEX::CodeSystem;
use IBEX::Procedures::Element;

# Stores qualifiers by site (org.hcpcscs)
our %qualifier_cache = ();

use constant {
  # Data stored for each object is stored under this key
  DATA_KEY => '_data',

  # Input hash/object property key names
  DB_FIELD       => 'db',
  IBEX_NUM_FIELD => 'ibex',
  SITE_NUM_FIELD => 'site',

  # ibex..code_systems.id value for code systems supported by procedures
  CPT => 6,

  # Column values used in SQL statements
  ACTIVE_STATUS      => 'A',
  INACTIVE_STATUS    => 'I',
  QUALIFIER_IDX_TYPE => 'J',
  TRX_CHARGE_TYPE    => 'Q',
  TRX_CPT_SERVICE    => '220',
  TRX_SVC_SERVICE    => '210',
};

use constant {
  # Valid input hash keys
  INPUT_FIELDS => {
    DB_FIELD()       => 1,
    IBEX_NUM_FIELD() => 1,
    SITE_NUM_FIELD() => 1,
  },

  # Maps supported code system ids to lookup criteria
  CODE_SYSTEMS => {
    CPT() => [
      # trx.type='Q', service='220', CPT in 'alienkey', modifiers in 'cpt'.
      {
        # Trx table type and service values
        'trx_type' => TRX_CHARGE_TYPE,
        'trx_service' => TRX_CPT_SERVICE,

        # Table to use for codes
        'table' => 'cpt',

        # Columns to pull from trx
        'columns' => [
          "'completed' AS status_code",
          'substring(trx.alienkey,1,5) AS code',
          'substring(trx.cpt,6,9) AS qualifiers',
          'substring(trx.sysdate,1,8) AS low_effective_time',
          'NULL as high_effective_time',
          'cpt.name AS display_name',
        ],

        # WHERE clause criteria. "table." is prepended to left side,
        # joined by 'AND' later.
        'criteria' => [
          'code=substring(trx.alienkey,1,5)',
          "outbound_procedure='Y'",
        ],
      },
      {
        # trx.type='Q', service='210', CPT in 'cpt', modifiers in 'cpt'
        'trx_type' => TRX_CHARGE_TYPE,
        'trx_service' => TRX_SVC_SERVICE,
        'table' => 'cpt',
        'columns' => [
          "'completed' AS status_code",
          'substring(trx.cpt,1,5) AS code',
          'substring(trx.cpt,6,9) AS qualifiers',
          'substring(trx.sysdate,1,8) AS low_effective_time',
          'NULL as high_effective_time',
          'cpt.name AS display_name',
        ],
        'criteria' => [
          'code=substring(trx.cpt,1,5)',
          "outbound_procedure='Y'",
        ],
      },
    ],
  },
};

## Method:  new
##
## Purpose: Create a new IBEX::Procedures object
##
## Params:  0: Reference to a hash of input data with keys and values
##             described in INPUT_FIELDS()
##
## Returns: A new IBEX::Procedures object
sub new {
  my $class = shift;
  my $opt   = shift;

  my $self = bless {}, $class;

  foreach my $input_field (keys(%{$opt})) {
    if (exists INPUT_FIELDS->{$input_field}) {
      $self->{$input_field} = $opt->{$input_field};
    } elsif (!exists $self->{DATA_KEY()}->{$input_field}) {
      $self->{DATA_KEY()}->{$input_field} = $opt->{$input_field};
    }
  }

  return $self;
}

## Method:  get_all_fields
##
## Purpose: Returns all of the data fields for the object
##
## Params:  None
##
## Returns: Reference to a hash of object data
sub get_all_fields {
  my $self = shift;

  return $self->{DATA_KEY()};
}

## Method:  get_code
##
## Purpose: Get the code for a procedure
##
## Params:  None
##
## Returns: An IBEX::Procedures::Element object representing the code element
sub get_code {
  my $self = shift;

  return $self->_get('code');
}

## Method:  get_effective_times
##
## Purpose: Get the low and high effective times for a procedure
##
## Params:  None
##
## Returns: An array where position 0 contains the low time, and
##          position 1 contains the high time.
##          NOTE: Currently both times are the same.
sub get_effective_times {
  my $self = shift;

  return ($self->_get('low_effective_time'), $self->_get('high_effective_time'));
}

## Method:  get_procedures
##
## Purpose: Get the procedures for a patient
##
## Params:  None, but must be called by an IBEX::Procedures object that has
##          both patient site and patient ibex number set.
##
## Returns: A reference to a list of IBEX::Procedure objects, which contain
##          one or more IBEX::Procedure::Element objects available via get_*
##          methods in this module.
sub get_procedures {
  my $self = shift;

  unless(exists $self->{DATA_KEY()}->{'procedures'}) {
    my @procedures;

    if ($self->{IBEX_NUM_FIELD()} && $self->{SITE_NUM_FIELD()}) {
      my $qualifiers = $self->_qualifier_lookup();

      # Check for procedures done under each supported code system
      foreach my $code_system_id (keys (%{CODE_SYSTEMS()})) {

        # Load the code system information - if we can't find the information
        # in the database, continue on to the next code system
        my $code_system = IBEX::CodeSystem->new($code_system_id);
        my $oid = $code_system->get_oid();
        next unless $oid =~ /\S/;

        foreach my $lookup (@{CODE_SYSTEMS->{$code_system_id}}) {
          # Build the retrieval SQL and run it
          my $table = $lookup->{'table'};
          my $columns = join(', ', @{$lookup->{'columns'}});
          my $criteria = join(' AND ', map { "$table.$_" } @{$lookup->{'criteria'}});

          my $sql = "SELECT $columns FROM trx,$table
                     WHERE trx.ibex=? AND trx.site=? AND trx.type=? AND trx.service=? AND
                           trx.status<>? AND $criteria";
          while(my $res = $self->_db()->select_rows($sql, @{$self}{IBEX_NUM_FIELD(), SITE_NUM_FIELD()}, @{$lookup}{'trx_type','trx_service'}, INACTIVE_STATUS)) {
            my $code_data = {
              'display_name' => $res->{'display_name'},
              'oid'          => $oid,
              'code'         => $res->{'code'},
              'system_name'  => $code_system->get_name(),
              'qualifiers'   => [],
            };

            # Look up qualifiers. Check for full 4-chartacter qualifier as well
            # as both 2-character qualifiers (if present), and add qualifier
            # elements for each valid qualifier that is found
            if ($res->{'qualifiers'} =~ /\S/) {
              my @qualifier_lookups = ($res->{'qualifiers'});
              if (length($res->{'qualifiers'}) > 2) {
                push(@qualifier_lookups, unpack('A2A2', $res->{'qualifiers'}));
              }
              foreach my $q (@qualifier_lookups) {
                next unless exists $qualifiers->{$q};
                push(@{$code_data->{'qualifiers'}},
                  IBEX::Procedures::Element->new($qualifiers->{$q}));
              }
            }

            # Create and store this procedure
            push(@procedures, IBEX::Procedures->new({
              'code'                => IBEX::Procedures::Element->new($code_data),
              'status_code'         => $res->{'status_code'},
              'low_effective_time'  => $res->{'low_effective_time'},
              'high_effective_time' => $res->{'high_effective_time'},
            }));
          }
        }
      }
    }

    # Put procedures in alphabetical order by code long name
    @procedures = sort { lc $a->get_code()->get_display_name() cmp lc $b->get_code()->get_display_name() } @procedures;
    $self->{DATA_KEY()}->{'procedures'} = \@procedures;
  }

  return $self->{DATA_KEY()}->{'procedures'};
}

## Method:  get_status_code
##
## Purpose: Get the status code for a procedure
##
## Params:  None
##
## Returns: The status code value for the procedure
sub get_status_code {
  my $self = shift;

  return $self->_get('status_code');
}

## Method:  _db
##
## Purpose: Get the object's database handle
##
## Params:  None
##
## Returns: Allocated DB handle stored for the IBEX::Procedures object
sub _db {
  my $self = shift;

  unless($self->{DB_FIELD()}) {
    require IBEX::DB;
    $self->{DB_FIELD()} = IBEX::DB->allocate();
  }

  return $self->{DB_FIELD()};
}

## Method:  _get
##
## Purpose: Get a field value from the object
##
## Params:  0: The name of the field to retrieve
##
## Returns: The field value
sub _get {
  my $self = shift;
  my $field_name = shift;

  return $self->{DATA_KEY()}->{$field_name};
}

## Method:  _qualifier_lookup
##
## Purpose: Retrieve all valid qualifiers for a particular site.
##          NOTE: Data returned is based on org.hcpcscs for the patient's
##                site.
##
## Params:  None
##
## Returns: A reference to a hash of qualifier information for the site
sub _qualifier_lookup {
  my $self = shift;
  my $site = $self->{SITE_NUM_FIELD()};

  unless(exists $qualifier_cache{$site}) {
    require IBEX::Org;
    my $org = IBEX::Org->new($site);
    my $hcpcscs = $org->get_field('hcpcscs');

    $qualifier_cache{$site} = {};

    my $sql = 'SELECT id AS code,name AS display_name FROM idx WHERE type=? AND site=? AND status=?';
    while(my $res = $self->_db()->select_rows($sql, QUALIFIER_IDX_TYPE, $hcpcscs, ACTIVE_STATUS)) {
      $qualifier_cache{$site}->{$res->{'code'}} = $res;
    }
  }

  return $qualifier_cache{$site};
}

1;