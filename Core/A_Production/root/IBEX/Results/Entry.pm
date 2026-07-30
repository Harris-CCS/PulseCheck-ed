use strict;

## Package: IBEX::Results::Entry
##
## Purpose: An object-oriented representation of results data stored in the
##          database.
##
## Methods: new
##          get_all_fields
##          get_alternate_code
##          get_alternate_code_system_name
##          get_alternate_description
##          get_alternate_text
##          get_code
##          get_code_system_name
##          get_components
##          get_department
##          get_field
##          get_line_range
##          get_link
##          get_loinc_code
##          get_loinc_count
##          get_name
##          get_notes
##          get_observation_date
##          get_order_number
##          get_ordering_provider
##          get_ordering_provider_first_name
##          get_ordering_provider_last_name
##          get_organization_city
##          get_organization_name
##          get_organization_street
##          get_organization_state
##          get_organization_zip
##          get_range
##          get_result
##          get_source
##          get_specimen_date
##          get_status
##          get_status_description
##          get_test_date
##          get_text
##          get_units
##          is_component
##          is_result_in_range
##          make_component
##          set_components
##          _get
##          _get_date_field
##
## Tests:   IBEX_Results_Entry.t

package IBEX::Results::Entry;

use base 'IBEX::Results';
use IBEX::Time;

use constant {

  # Data stored for each object is stored under this key
  DATA_KEY => '_data',
};

## Method:  new
##
## Purpose: Create a new IBEX::Results::Entry object
##
## Params:  0: Reference to a hash of input data pulled from the results
##             table.
##          1: Reference to a hash of setup options with the following keys:
##             'component' - Boolean value. If true, makes the new object
##                           a component. Can also be done by calling
##                           make_component() later on.
##
## Returns: A new IBEX::Results::Entry object
sub new {
  my $class = shift;
  my $data  = shift;
  my $opt   = shift;

  # Making a copy of input data so it can be manipulated internally without
  # affecting calling programs
  my %fields;
  if (ref $data eq ref {}) {
    %fields = %{$data};
  }
  $fields{'notes'} = [] unless ref $fields{'notes'} eq ref [];

  my $self = bless {DATA_KEY() => \%fields}, $class;

  $self->make_component() if $opt->{'component'};

  return $self;
}

## Method:  add_notes
##
## Purpose: Add notes to a result
##
## Params:  0: Notes text scalar
##
## Returns: None
sub add_notes {
  my ($self, $notes) = @_;

  push(@{$self->{DATA_KEY()}->{'notes'}}, $notes);
}

## Method:  get_all_fields
##
## Purpose: Retrieve all data fields for the object
##
## Params:  None
##
## Returns: Reference to a hash of data fields and their values
sub get_all_fields {
  my $self = shift;

  # TODO: Return array references as joined strings?
  return $self->{DATA_KEY()};
}

## Method:  get_alternate_code
##
## Purpose: Retrieve the alternate code value for a particular result
##
## Params:  None
##
## Returns: Alternate code scalar
sub get_alternate_code {
  my $self = shift;

  return $self->_get('alternate_code');
}

## Method:  get_alternate_code_system_name
##
## Purpose: Retrieve the alternate code system name value for a particular
##          result
##
## Params:  None
##
## Returns: Alternate code system name scalar
sub get_alternate_code_system_name {
  my $self = shift;

  return $self->_get('alternate_code_system_name');
}

## Method:  get_alternate_description
##
## Purpose: Retrieve the alternate description value for a particular result
##
## Params:  None
##
## Returns: Alternate description scalar
sub get_alternate_description {
  my $self = shift;

  return $self->_get('alternate_description');
}

## Method:  get_alternate_text
##
## Purpose: Retrieve the alternate text value for a particular result
##
## Params:  None
##
## Returns: Alternate text scalar
sub get_alternate_text {
  my $self = shift;

  return $self->_get('alternate_text');
}

## Method:  get_code
##
## Purpose: Retrieve the code value for a particular result
##
## Params:  None
##
## Returns: Code scalar
sub get_code {
  my $self = shift;

  return $self->_get('code');
}

## Method:  get_code
##
## Purpose: Retrieve the code system name value for a particular result
##
## Params:  None
##
## Returns: Code system name scalar
sub get_code_system_name {
  my $self = shift;

  return $self->_get('code_system_name');
}

## Method:  get_components
##
## Purpose: Retrieve the components for a particular result
##
## Params:  None
##
## Returns: Reference to a list of components
sub get_components {
  my $self = shift;

  return $self->_get('components') || [];
}

## Method:  get_department
##
## Purpose: Retrieve the department value for a particular result
##
## Params:  None
##
## Returns: Department scalar
sub get_department {
  my $self = shift;

  return $self->_get('department');
}

## Method:  get_flag
##
## Purpose: Retrieve the flag value for a particular result
##
## Params:  None
##
## Returns: Flag scalar
sub get_flag {
  my $self = shift;

  return $self->_get('flag');
}


## Method:  get_field
##
## Purpose: Retrieve any stored field. Note that this does not necessarily
##          run through an appropriate field type get routine, so it is best
##          to use the provided get_* method if available.
##
## Params:  Field name
##
## Returns: Field value
sub get_field {
  my ($self, $field) = @_;

  return $self->_get($field);
}

## Method:  get_line_range
##
## Purpose: Retrieve the range of result file line numbers covered by an
##          individual result or component
##
## Params:  None
##
## Returns: A 2-element array, with the first line number in the first
##          position, and the last line number in the second position
sub get_line_range {
  my $self = shift;

  if ($self->is_component()) {
    return ($self->_get('first_line_num'), $self->_get('last_line_num'));
  } else {
    my $last_line_num = $self->_get('last_line_num');
    my @components = @{$self->get_components()};
    if (@components) {
      $last_line_num = $components[-1]->_get('last_line_num');
    }
    return ($self->_get('first_line_num'), $last_line_num);
  }
}

## Method:  get_link
##
## Purpose: Retrieve the link for a particular result or component
##
## Params:  None
##
## Returns: The result or component link
sub get_link {
  my $self = shift;

  return $self->_get('link');
}

## Method:  get_loinc_code
##
## Purpose: Retrieve the LOINC code for a particular result or component
##
## Params:  None
##
## Returns: The result or component LOINC code
sub get_loinc_code {
  my $self = shift;

  my @search_fields = (
    {'system' => 'alternate_code_system_name',       'code' => 'alternate_code'},
    {'system' => 'tests_alternate_code_system_name', 'code' => 'tests_alternate_code'},
    {'system' => 'tests_code_system_name',           'code' => 'tests_code'},
  );

  foreach(@search_fields) {
    my $system_val = $self->_get($_->{'system'});
    my $code_val = $self->_get($_->{'code'});
    if ($code_val =~ /\S/ && (exists IBEX::Results::LOINC_IDENTIFIERS()->{$system_val})) {
      return $code_val;
    }
  }
}

## Method:  get_loinc_count
##
## Purpose: Retrieve the count of LOINC codes across a result and all of its
##          components, or just a single component
##
## Params:  None
##
## Returns: The LOINC code count
sub get_loinc_count {
  my $self = shift;

  # TODO: Currently returns 1 if a LOINC code is found at the result or sub-
  # component level. Not sure yet if we need the actual count, or if we only
  # want to count sub-components, or uniques, or something else.
  if ($self->get_loinc_code() =~ /\S/) {
    return 1;
  }

  foreach my $component (@{$self->get_components()}) {
    if ($component->get_loinc_code() =~ /\S/) {
      return 1;
    }
  }

  return 0;
}

## Method:  get_name
##
## Purpose: Retrieve the name for a particular result or component
##
## Params:  None
##
## Returns: The result or component name
sub get_name {
  my $self = shift;

  return $self->_get('name');
}

## Method:  get_notes
##
## Purpose: Retrieve the notes for a particular result or component
##
## Params:  None
##
## Returns: The result or component note lines, joined together with newlines
sub get_notes {
  my $self = shift;

  return join("\n", @{$self->_get('notes')});
}

## Method:  get_observation_date
##
## Purpose: Retrieve the observation date for a particular result or component
##
## Params:  0: Optional boolean flag to return date in human-readable form
##
## Returns: The observation date scalar (possibly formatted)
sub get_observation_date {
  my $self = shift;

  return $self->_get_date_field('observation_date', @_);
}

## Method:  get_order_number
##
## Purpose: Retrieve the order number for a particular result
##
## Params:  None
##
## Returns: The result or component order number
sub get_order_number {
  my $self = shift;

  return $self->_get('order_number');
}

## Method:  get_ordering_provider
##
## Purpose: Retrieve the ordering provider name for a particular result
##
## Params:  None
##
## Returns: The ordering provider's name in the format "last name, first name"
sub get_ordering_provider {
  my $self = shift;

  my $last_name = $self->get_ordering_provider_last_name();
  my $first_name = $self->get_ordering_provider_first_name();

  if ($last_name =~ /\S/ || $first_name =~ /\S/) {
    return $last_name . ', ' . $first_name;
  } else {
    return '';
  }
}

## Method:  get_ordering_provider_first_name
##
## Purpose: Retrieve the ordering provider first name for a particular result
##
## Params:  None
##
## Returns: The ordering provider's first name
sub get_ordering_provider_first_name {
  my $self = shift;

  return $self->_get('ordering_provider_fname');
}

## Method:  get_ordering_provider_last_name
##
## Purpose: Retrieve the ordering provider last name for a particular result
##
## Params:  None
##
## Returns: The ordering provider's last name
sub get_ordering_provider_last_name {
  my $self = shift;

  return $self->_get('ordering_provider_lname');
}

## Method:  get_organization_city
##
## Purpose: Retrieve the organization city value for a particular result
##
## Params:  None
##
## Returns: The organization city value scalar
sub get_organization_city {
  my $self = shift;

  return $self->_get('organization_city');
}

## Method:  get_organization_name
##
## Purpose: Retrieve the organization name value for a particular result
##
## Params:  None
##
## Returns: The organization name value scalar
sub get_organization_name {
  my $self = shift;

  return $self->_get('organization_name');
}

## Method:  get_organization_street
##
## Purpose: Retrieve the organization street values for a particular result
##
## Params:  None
##
## Returns: The organization street values array (street 1, street 2)
sub get_organization_street {
  my $self = shift;

  return ($self->_get('organization_street1'), $self->_get('organization_street2'));
}

## Method:  get_organization_state
##
## Purpose: Retrieve the organization state value for a particular result
##
## Params:  None
##
## Returns: The organization state value scalar
sub get_organization_state {
  my $self = shift;

  return $self->_get('organization_state');
}

## Method:  get_organization_zip
##
## Purpose: Retrieve the organization zip code value for a particular result
##
## Params:  None
##
## Returns: The organization zip code value scalar
sub get_organization_zip {
  my $self = shift;

  return $self->_get('organization_zip');
}

## Method:  get_range
##
## Purpose: Retrieve the range for a particular result or component
##
## Params:  None
##
## Returns: The range scalar for a particular result or component
sub get_range {
  my $self = shift;

  return $self->_get('range');;
}

## Method:  get_result
##
## Purpose: Retrieve the result of a particular component
##
## Params:  None
##
## Returns: The component result scalar
sub get_result {
  my $self = shift;

  return $self->_get('result');
};

## Method:  get_source
##
## Purpose: Retrieve the source of a particular result or component
##
## Params:  None
##
## Returns: The result or component source
sub get_source {
  my $self = shift;

  return $self->_get('source');
};

## Method:  get_specimen_date
##
## Purpose: Retrieve the specimen date for a particular result or component
##
## Params:  0: Optional boolean flag to return date in human-readable form
##
## Returns: The specimen date scalar (possibly formatted)
sub get_specimen_date {
  my $self = shift;

  return $self->_get_date_field('specimen_date', @_);
}

sub get_status {
  my $self = shift;

  return $self->_get('status');
}

sub get_status_description {
  my $self = shift;

  return $self->_get('status_description');
}

## Method:  get_test_date
##
## Purpose: Retrieve the test date for a particular result or component
##
## Params:  0: Optional boolean flag to return date in human-readable form
##
## Returns: The test date scalar (possibly formatted)
sub get_test_date {
  my $self = shift;

  return $self->_get_date_field('date', @_);
}

## Method:  get_text
##
## Purpose: Retrieve the text for an individual result
##
## Params:  0: Optional line feed replacement string. If provided and
##             the text is from a radiology result, the line feed character
##             defined by the message will be replaced by the provided
##             string before the formatted text is returned.
##
## Returns: A scalar containing the lines of text for a result.
sub get_text {
  my ($self, $line_feed_replacement) = @_;

  if ($self->get_source() eq IBEX::Results::RADIOLOGY_SOURCE_ID()) {
    my $str = join("", @{$self->_get('text') || []});
    if (defined $line_feed_replacement && defined $self->_get('line_feed')) {
      my $lf = $self->_get('line_feed');
      $str =~ s/\Q$lf/$line_feed_replacement/g;
    }
    return $str;
  } else {
    return $self->_get('text');
  }
}

## Method:  get_units
##
## Purpose: Retrieve the units for a particular result or component
##
## Params:  None
##
## Returns: The result or component units
sub get_units {
  my $self = shift;

  return $self->_get('units');
}

## Method:  is_component
##
## Purpose: Boolean return for whether an object is a component
##
## Params:  None
##
## Returns: Boolean flag for whether an object is a component
sub is_component {
  my $self = shift;

  return $self->{'component'};
}

## Method:  is_result_in_range
##
## Purpose: Determine if a particular result is within its acceptable
##          range
##
## Params:  None
##
## Returns: Boolean flag for whether the result is in range
##
## TODO: Figure out how this will work, or if we'd even need it.
sub is_result_in_range {
  my $self = shift;

  return;
}

## Method:  make_component
##
## Purpose: Flag an IBEX::Results::Entry object as a component
##
## Params:  None
##
## Returns: None
sub make_component {
  my $self = shift;

  $self->{'component'} = 1;

  return;
}

## Method:  set_components
##
## Purpose: Set the list of components for a particular result
##
## Params:  0: Reference to a list of IBEX::Result::Entry objects that are
##             components
##
## Returns: None
sub set_components {
  my $self = shift;
  my $new_components = shift;

  unless($self->is_component()) {
    $_->make_component() foreach @{$new_components};
    $self->{DATA_KEY()}->{'components'} = $new_components;
  }

  return;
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

  # If this is a component and the request field does not exist, prepend
  # the component column prefix (tests_) to it and try that.
  if ($self->is_component() && !exists $self->{DATA_KEY()}->{$field_name}) {
    $field_name = 'tests_' . $field_name;
  }

  return $self->{DATA_KEY()}->{$field_name};
}

## Method:  _get_date_field
##
## Purpose: Retrieve a date field value from the object
##
## Params:  0: The name of the field to retrieve
##          1: Optional human readable boolean flag. If set, the field value
##             is run through IBEX::Time::date2str before being returned
##
## Returns: The date field value
sub _get_date_field {
  my $self = shift;

  my ($field, $human_readable) = @_;

  my $date = $self->_get($field);
  $date = IBEX::Time::date2str($date) if $human_readable;

  return $date;
}

1;