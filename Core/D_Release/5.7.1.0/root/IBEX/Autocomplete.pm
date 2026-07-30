use strict;

## Package: IBEX::Autocomplete
##
## Purpose: Convert an <input> tag to use the JQuery UI automplete widget
##          This class handles the various types of autocomplete functionalities in PulseCheck
##              But specific presentation templates/styles are found in autocomplete.js and autocomplete.css respectively
##
##
## Methods: new
##          _init
##          render
##          _validate_attributes
##
##
## Tests:  None Yet
package IBEX::Autocomplete;

use JSON;


use constant {
  REQUIRED    => 'R',
  OPTIONAL    => 'O',
  CONDITIONAL => 'C', # Variables that should be included depending on other variables and their values
  EXCLUDE     => 'X', # Variables that are internal to this object and should not be outputted to javascript
};


use constant INPUT_DATA => {
      'name'              => { 'type' => REQUIRED() },
      'data_location'     => { 'type' => OPTIONAL(),    'default' => 'remote'},
      'local_data'        => { 'type' => CONDITIONAL(), 'dependency' => { 'field' => 'data_location',
                                                                          'value' => 'local',
                                                                          'match' => 1 } },
      'search_key'        => { 'type' => CONDITIONAL(), 'dependency' => { 'field' => 'data_location',
                                                                          'value' => 'local',
                                                                          'match' => 1 } },
      'api_path'          => { 'type' => CONDITIONAL(), 'dependency' => { 'field' => 'data_location',
                                                                          'value' => 'remote',
                                                                          'match' => 1 } },
      'presentation_type' => { 'type' => OPTIONAL(),    'default' => 'autocomplete.default-template'},
      'presentation_keys' => { 'type' => CONDITIONAL(), 'dependency' => { 'field' => 'data_location',
                                                                          'value' => 'remote',
                                                                          'match' => 1 } },
      'value_key'         => { 'type' => OPTIONAL(),    'default' => 'value' },
      'value'             => { 'type' => OPTIONAL(),    'default' => ''      },
      'input_restriction' => { 'type' => OPTIONAL(),    'default' => '0'},
      'select_action'     => { 'type' => OPTIONAL() },
      'change_action'     => { 'type' => OPTIONAL() },
      'auto_render'       => { 'type' => OPTIONAL(),    'default' => '1'},
      'remote_params'     => { 'type' => OPTIONAL() },
      'max_length'        => { 'type' => OPTIONAL() },
      'min_length'        => { 'type' => OPTIONAL(),    'default' => '2' },
      'width'             => { 'type' => EXCLUDE(),     'default' => '200'},
      'delay'             => { 'type' => OPTIONAL(),    'default' => '100'},
      'search_term'       => { 'type' => OPTIONAL(),    'default' => 'name'},
      'results_div'       => { 'type' => OPTIONAL(),    'default' => 'supersearch'},
      'auto_print'        => { 'type' => EXCLUDE(),     'default' => '0'},
      'use_cache'         => { 'type' => OPTIONAL(),    'default' => '1'},
      'cache_limit'       => { 'type' => OPTIONAL(),    'default' => '5'},
      'extra_data'        => { 'type' => OPTIONAL() },
      'dropdown'          => { 'type' => OPTIONAL() },
      'extra_class'       => { 'type' => OPTIONAL() },
      'multiple'          => { 'type' => OPTIONAL() },
      'search_term_only'  => { 'type' => OPTIONAL() },
};


# Instantiate the Autocomplete Object. If autorender is set to TRUE, this constructor
#     will call render();
# All parameters have to be strings to be outputted as JSON properly!
# ** Note ** Only fields with * are absolutely required, the rest are optional or conditionally required
#  ARGUMENTS:
#             *name:   Name of autocomplete field, this value will go in the name and id attributes
#     data_location:   Used to determine if autocomplete uses ajax or pulls in from local variable
#                             Valid Input -- [remote, local]
#        local_data:   Name of javascript variable that contains an array of local data in JSON format
#        search_key:   Name of key to use on local_data object for searching and comparing
#          api_path:   If data_location = remote, provide the api url
# presentation_type:   Presentation type = JS function callback name, [Function can be custom or an autocomplete namespaced function]
# input_restriction:   Allow freetext, or restrict to dropdown values
#                             Valid Input -- [1, 0] -- where 1 == no freetext, 0 == allow freetext
#     select_action:   Run a function on the select event
#       auto_render:   Convert the input box into Autocomplete on $(document).ready or wait until onfocus
#                             Valid Input -- [1, 0]
#     remote_params:   Optional parameters to send when sending api call -> [Must be a hashref if including]
# presentation_keys:   Map/Normalize the presentation keys to the presentation JS function if using a presentation function
#                             [Must be a hashref]
#                             Some keys:   text         (represents actual label value),
#                                          description  (represents description in dropdown),
#                                          important    (represents text right aligned on label value line i.e. High Risk)
#        max_length:   Max length of the input field
#        min_length:   Minimum number of charactesr before autocomplete runs
#             width:   Width of input box
#             delay:   Delay in milliseconds before firing autocomplete when typing, lower # means faster response but more ajax calls
#       search_term:   Name of api search key term
#       results_div:   Name of div class that autocomplete results are appended to
#        auto_print:   Run the Render() function on init or wait for explicit call to render
#         use_cache:   Cache search results locally for remote data calls
#       cache_limit:   Save the last X [default 5] search terms into cache and clear out cache if limit is hit
#             value:   The default value of the input box when page is loaded [default: empty]
#        extra_data:   A hash ref of additional data that is needed
#          dropdown:   Treat the autocomplete as a dropdown
#                             Valid Input -- [1, 0]
#       extra_class:   Extra class to apply to the input
#  search_term_only:   Only send the search term, without a ? in the url
sub new {
  my ($class, %args) = @_;

  my $self = {};

  for my $attribute (keys %{INPUT_DATA()}) {
    if (exists $args{$attribute}) {
      $self->{$attribute} = $args{$attribute};
    }
    elsif (exists INPUT_DATA()->{$attribute}->{'default'}) {
      $self->{$attribute} = INPUT_DATA()->{$attribute}->{'default'};
    }
  }

  bless $self, $class;

  $self->_init();

  return $self;
}

# Initialize the Autocomplete Object
# ARGUMENTS  - None
sub _init {
  my ($self) = @_;

  # If the data is local, make the delay 0 for instant response time since no ajax calls are needed
  if ($self->{'data_location'} eq 'local') {
    $self->{'delay'} = '0';
    $self->{'min_length'} = '0';
  }

  # Validate the input supplied to object to ensure autocomplete works as expected
  for my $attribute (keys %{INPUT_DATA()}) {
    $self->_validate_attribute( $attribute );
  }

  # Render function prints output instead of returning the output as a string if auto_print
  if ($self->{'auto_print'}) {
    $self->render( 1 );
  }
  return;
}

# -------------------------------------------------------------------------------
# Public Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------


# Render the autocomplete field with its data, return the
#   string representation OR output it directly
# ARGUMENTS  - output [1, 0]
sub render {
  my ($self, $output) = @_;

  my $extra_class = $self->{'extra_class'};
  if ($self->{'dropdown'} || $self->{'data_location'} eq 'local') {
    $extra_class .= ' local_data_dropdown';
  }

  # Value could have a single quote, we can not html escape because it will not render
  #   Wrap it around double quotes
  my $field = "<script>require(['lib/autocomplete']);</script>"
              . "<input type='text' class='autocomplete_field $extra_class'"
              . " value=\"$self->{'value'}\" maxLength='$self->{'max_length'}'"
              . " style='width:$self->{'width'}px;'"
              . " id='$self->{'name'}' name='$self->{'name'}'";

  my $json_data = {};

  my %input_data = %{INPUT_DATA()};

  # No need to put value in the json options b/c its available in the DOM
  #   This also removes conditions where value contains single quotes and breaks out of
  #   the html attribute string
  delete $input_data{'value'};

  for my $attribute (keys %input_data) {
    unless (defined $self->{ $attribute }) {
      next;
    }

    $json_data->{$attribute} = $self->{$attribute};
  }

  my $json = JSON->new();
  $json_data = $json->encode($json_data);
  $json_data =~ s/'/&#39;/g;

  $field .= " data-options='$json_data' />";

  my $results_div = $self->{'results_div'};

  $field .= "<div id='$self->{'name'}_$results_div' class='$results_div'></div>";

  if ($output) {
    print $field;
  }

  return $field;
}


# -------------------------------------------------------------------------------
# Private Functions -------------------------------------------------------------
# -------------------------------------------------------------------------------

# Validate input to make sure required fields are set
#   and conditionally required fields are set on their conditions
# ARGUMENTS  - Name of attribute
sub _validate_attribute {
  my ($self, $attribute) = @_;

  unless (defined $attribute && exists INPUT_DATA()->{$attribute}) {
    die "Need to pass in valid attribute to validate";
  }

  my $settings = INPUT_DATA()->{ $attribute };

  # The setting is optional. No need to check.
  return 1 if $settings->{ 'type' } eq OPTIONAL();
  # Internal only variable, skip the outputting of it
  return 1 if $settings->{ 'type' } eq EXCLUDE();

  # The attribute is required
  if ($settings->{ 'type' } eq REQUIRED) {
    if (exists $self->{ $attribute }) {
      return 1;
    }
    die "Need to pass in $attribute";
  }
  # Conditionally required, check if the conditions are met
  elsif ($settings->{ 'type' } eq CONDITIONAL) {
    my $dependency = $settings->{'dependency'};

    if (exists $self->{ $dependency->{'field'} }) {
      if ($dependency->{'match'}) {
        # Match the value
        if ($self->{$dependency->{'field'}} eq $dependency->{ 'value' } && !exists $self->{$attribute}) {
          die "Need $attribute because $dependency->{'field'} is set and equals $dependency->{ 'value' }";
        }
      }
      else {
        # Does not match value
        if ($self->{$dependency->{'field'}} ne $dependency->{ 'value' } && !exists $self->{$attribute}) {
           die "Need $attribute because $dependency->{'field'} is set and does not equal $dependency->{ 'value' }";
        }
      }
    }
    else {
      return 1; # No need to check since dependency is not defined
    }
  }

  return 1;
}

#
#    # Example of calling this object
#    #  An input field named <complaint> will be created using api_path (for remote data) and showing data in the list_with_important style presentation
#    new IBEX::Autocomplete (
#                'name'     =>  'complaint',
#                'api_path' => '/pcng/api/complaints' ,
#                'remote_params'   =>  { 'includeIcd' => 'true', 'resultLimit' => 200},
#                'presentation_keys' => {'text' => 'value', 'important' => 'meta'},
#                'presentation_type' => 'autocomplete.presentation_list_with_important'
#      );
#


1;
