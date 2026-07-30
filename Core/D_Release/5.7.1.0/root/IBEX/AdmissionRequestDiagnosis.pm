use strict;

# Package: IBEX::AdmissionRequestDiagnosis
#
# Purpose: Class to get Admission Request diagnoses and matches the output from
#          IBEX::FinalDiagnosis
#
# Methods: new
#          db
#          get_diagnoses
#          org
#          pat
#          _get_admission_request_diagnosis_fields
#          _init
#
# Tests:   IBEX_AdmissionRequestDiagnosis.t

package IBEX::AdmissionRequestDiagnosis;
use IBEX::DB;
use IBEX::Org;
use IBEX::Patient;
use IBEX::FinalDiagnosis;
use Scalar::Util qw(blessed);

use constant {

  # admission_request_diagnosis.service
  ADDITIONAL_DIAGNOSIS => IBEX::FinalDiagnosis::ADDITIONAL_DIAGNOSIS,
  PRIMARY_DIAGNOSIS    => IBEX::FinalDiagnosis::PRIMARY_DIAGNOSIS,
  ADMITTING_DIAGNOSIS  => IBEX::FinalDiagnosis::ADMITTING_DIAGNOSIS,
  ADDITIONAL_PROFEE    => IBEX::FinalDiagnosis::ADDITIONAL_PROFEE,
  PRIMARY_PROFEE       => IBEX::FinalDiagnosis::PRIMARY_PROFEE,

  # admission_request_diagnosis.status
  ARCHIVED  => 'A',
  PENDING   => 'P',
  CANCELLED => 'C',

  # types
  PRIMARY    => IBEX::FinalDiagnosis::PRIMARY,
  ADDITIONAL => IBEX::FinalDiagnosis::ADDITIONAL,
  ADMITTING  => IBEX::FinalDiagnosis::ADMITTING,

  # bill_types
  FACILITY => IBEX::FinalDiagnosis::FACILITY,
  PROFEE   => IBEX::FinalDiagnosis::PROFEE,
  
};

use constant DIAGNOSIS_TYPES => {
  PRIMARY_DIAGNOSIS()    => PRIMARY(),
  ADDITIONAL_DIAGNOSIS() => ADDITIONAL(),
  ADMITTING_DIAGNOSIS()  => ADMITTING(),
};

use constant PROFEE_TYPES => {
  PRIMARY_PROFEE()    => PRIMARY(),
  ADDITIONAL_PROFEE() => ADDITIONAL(),
};

use constant TRIM_DIAGNOSIS_FIELDS => ['code','description', 'code_system'];

use constant ADMISSION_REQUEST_DIAGNOSIS_MAP => {
  'service'       => 'type',
  'alienkey'      => 'code',
  'name'          => 'description',
  'code_system'   => 'code_system',
  'add_timestamp' => 'dx_time',
};


# Method:  new
# Purpose: Constructor
# Params:  0: hash or hashref of parameters
#             db  - IBEX::DB object (optional)
#             org - site number, org hashref, or IBEX::Org object (required)
#             pat - ibex number, pat/hst hashref, or IBEX::Patient object (required)
# Returns: new FinalDiagnosis object
sub new {
  my $class = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  my $self = bless {}, $class;
  $self->_init( $params );
  return $self;
}

# Method:  db
# Purpose: set or get IBEX::DB object
# Params:  0: IBEX::DB object (optional)
# Returns: IBEX::DB object
sub db {
  my $self = shift;
  my $db = shift;

  if (!$self->{'db'}) {
    $self->{'db'} = IBEX::DB->allocate($db);
  }
  return $self->{'db'};
}

# Method:  get_diagnoses
# Purpose: Builds diagnoses for the patient.
# Params:  0: parameters for expanding/including extra data
#             (optional, defaults to all expanded and all included except cancelled
#             and which statuses to include (pending and archived by default)
#             keys: type, code, user, profee, archived, pending, cancelled
# Returns: arrayref of hashrefs (in order: primary, additional)
sub get_diagnoses {
  my $self = shift;
  my $expand = ref $_[0] eq ref {} ? shift :
               @_                  ? {@_} :
               {
                 'type'      => 1,
                 'code'      => 1,
                 'user'      => 1,
                 'profee'    => 1,
                 'archived'  => 1,
                 'pending'   => 1,
                 'cancelled' => 0,
               };           
  
  # Builds list of fields including field type_sort
  # which will order all primary diagnoses first
  my @fields = ('type_sort = CASE service WHEN '. PRIMARY_DIAGNOSIS() .' THEN 1 ELSE 2 END',
                @{$self->_get_admission_request_diagnosis_fields() } );
  my @sorts = ('type_sort','name');
  
  # Gets diagnoses service codes (200, 201 ..) which are stored in the trx table
  my @services = (keys %{DIAGNOSIS_TYPES()});

  # Include Profee diagnosis
  if ($expand->{'profee'}) {
    push @fields, 'bill_sort = LEFT(service,1)';
    push @services, keys %{PROFEE_TYPES()};
    unshift @sorts, 'bill_sort';
  }
  
  # Include diagnosis status
  my @statuses;
  if ( $expand->{'archived'} ) {
    push @statuses, ARCHIVED();
  }
  if ( $expand->{'pending'} ) {
    push @statuses, PENDING();
  }
  if ( $expand->{'cancelled'} ) {
    push @statuses, CANCELLED();
  }
  
  # Create sql statement.
  my @params = ($self->pat->ibex(), $self->org->site(), @services);
  my $sql = 'SELECT '.join(', ', @fields).' 
             FROM admission_request_diagnosis
             WHERE ibex=?
             AND site=?
             AND service IN ('.join(',', (('?') x @services)).')';
  
  # Add diagnosis status if defined           
  if (@statuses) {
    $sql .= ' AND status IN ('.join(',', (('?') x @statuses)).')';
    push(@params, @statuses);
  }
  
  # Add order by
  $sql .= ' ORDER BY ' . join(',', @sorts); 
  
  # Process results.  Keep track of results in found hash and
  # only return unique diagnosis (different diagonsis code)
  my $found = {};
  my @diagnoses; 
  while ( my $diagnosis = $self->db->select_rows($sql, @params) ) {
    
    # Skip duplicate diagnosis
    next if $found->{$diagnosis->{'code_system'}}->{$diagnosis->{'code'}}->{$diagnosis->{'description'}}++;
    
    # Add diagosis and remove sort fields
    delete $diagnosis->{'type_sort'};
    delete $diagnosis->{'bill_sort'};
    push @diagnoses, $diagnosis;

    # Include type (Admitting, Primary ...)
    if ($expand->{'type'}) {
      my $type = $diagnosis->{'type'};
      my $bill_type;
      if (exists DIAGNOSIS_TYPES()->{$type}) {
        $diagnosis->{'type'} = DIAGNOSIS_TYPES()->{$type};
        $bill_type = FACILITY();
      }
      elsif (exists PROFEE_TYPES()->{$type}) {
        $diagnosis->{'type'} = PROFEE_TYPES()->{$type};
        $bill_type = PROFEE();
      }
      
      # If profee diagnosis are included
      # add billing type (Facility or Professional)
      if ($expand->{'profee'}) {
        $diagnosis->{'bill_type'} = $bill_type;
      }
    }
  }
  
  # Included additional diagnois information (code, description, and system)
  # If code is not standard code (no results from search), prepend code to
  # description
  if ($expand->{'code'}) {
    require IBEX::CodeSystem::Searcher;
    my $searcher = IBEX::CodeSystem::Searcher->new();
    foreach my $diagnosis (@diagnoses) {
      my $code_info = {};
      my $code_system = $searcher->find_by_diagnosis($diagnosis);
      if ($code_system->get_display()) {
        $code_info = {
          'code'     => $diagnosis->{'code'},
          'type'     => $code_system->get_display(),
          'type_oid' => $code_system->get_oid(),
        };
      }
      elsif ($diagnosis->{'code'}) {
        $diagnosis->{'description'} = $diagnosis->{'code'}.' '.$diagnosis->{'description'};
      }
      $diagnosis->{'code'} = $code_info;
      delete $diagnosis->{'code_system'};
    }
  }

  return \@diagnoses;
}

# Method:  org
# Purpose: set or get IBEX::Org object
# Params:  0: site number, org hashref, or IBEX::Org object (optional)
# Returns: IBEX::Org object
sub org {
  my $self = shift;
  my $org = shift;

  # If setter is called
  if ( $org ) {
    
    # If $org is IBEX::Org save directly to $self->{ 'org' }
    if ( blessed( $org ) && $org->isa( 'IBEX::Org'  ) ) {
      $self->{ 'org' } = $org;
    } else {
      $self->{ 'org' } = IBEX::Org->new( $org );
    }
    
  }
  
  return $self->{'org'};
}

# Method:  pat
# Purpose: set or get IBEX::Patient object
# Params:  0: ibex number, pat/hst hashref, or IBEX::Patient object (optional)
# Returns: IBEX::Patient object
sub pat {
  my $self = shift;
  my $pat = shift;

  # If setter is called
  if ($pat) {
    
    # If $pat is IBEX::Patient save directly to $self->{ 'pat' }
    if ( blessed( $pat ) && $pat->isa( 'IBEX::Patient'  ) ) {
      $self->{'pat'} = $pat;
    } else {
      $self->{'pat'} = IBEX::Patient->new( { 'ibex' => $pat } );
    }
    
  }
  
  return $self->{'pat'};
}

# Method:  _get_admission_request_diagnosis_fields
# Purpose: Build admission_request_diagnosis fields based on ADMISSION_REQUEST_DIAGNOSIS_MAP
# Params:  none
# Returns: arrayref of sql fields
sub _get_admission_request_diagnosis_fields {
  my $self = shift;

  my @fields;
  while (my ($trx_field, $diagnosis_field) = each %{ADMISSION_REQUEST_DIAGNOSIS_MAP()}) {
    my $field = $trx_field;
    if (grep {$diagnosis_field eq $_} @{TRIM_DIAGNOSIS_FIELDS()}) {
      $field = 'ltrim(rtrim('.$trx_field.'))';
    }
    push @fields, "$field AS '$diagnosis_field'";
  }
  return \@fields;
  
}

# Method:  _init
# Purpose: set input parameters
# Params:  0: hashref of input parameters
# Returns: none
sub _init {
  my $self = shift;
  my $params = shift;

  # Populate class properties if defined
  # in current parameters hash
  foreach my $property ('db', 'org', 'pat') {
    if (exists $params->{ $property } ) {
      $self->$property( $params->{ $property } );
    }
  }
  
}







1;

