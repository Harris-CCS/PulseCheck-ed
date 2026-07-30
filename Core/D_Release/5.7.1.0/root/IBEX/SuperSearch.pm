use strict;

## Package: IBEX::SuperSearch
##
## Purpose: Create an <input> tag with an onfocus that creates a javascript
##          SuperSearch object (from super_search.js)
##
## Methods: new
##          get_display
##          _get_js
##          _map_param
##
## Tests: IBEX_SuperSearch.t
package IBEX::SuperSearch;

use IBEX::Escape;
use IBEX::RenderObject::Element;
use JSON;

## parameter types
use constant {
  SCALAR  => 'scalar',
  HASH    => 'hash',
  BOOLEAN => 'bool',
  ARRAY   => 'array',
};

## what the ref of parameters should match
use constant REF_TYPES => {
  SCALAR()  => '',
  HASH()    => ref {},
  BOOLEAN() => '',
  ARRAY()    => ref [],
};

## List of perl parameters to javascript parameters, and what type they should be
## cache_results - true
##               - boolean indicating the results should be cached
## display_additional - {}
##                    - object of additional fields and styles to display beneath the label
##                      (key is field, value is object appropriate for jQuery.css())
## hidden - {}
##        - hash of {DOM id: result key} used for updating hidden <input> tags
## indicator_id - null
##              - id of element used to indicate an ajax search is happening
## min_length - 0
##            - minimum number of characters the field should have before searching
## params_function - null
##                 - function to get the parameters to append to searchUrl
## results_class - null
##               - CSS class to apply to the results
## results_only - false
##              - blank out the input if a user types something not in the results
## search_list - null
##             - array with values to be searched
## search_url - null
##            - url used for an ajax search
## select_result - updateHidden(event, ui)
##               - function to run when a result option is selected
## severe_field - null
##              - key of an additional field in the returning object
##                to be displayed in the results
use constant {
  MAPPED_PARAMS => {
    'cache_results'       => { 'map' => 'cacheResults',       'type' => BOOLEAN() },
    'display_additional'  => { 'map' => 'displayAdditional',  'type' => HASH() },
    'hidden'              => { 'map' => 'hidden',             'type' => HASH() },
    'indicator_id'        => { 'map' => 'indicatorId',        'type' => SCALAR() },
    'min_length'          => { 'map' => 'minLength',          'type' => SCALAR() },
    'params_function'     => { 'map' => 'paramsFunction',     'type' => SCALAR() },
    'results_class'       => { 'map' => 'resultsClass',       'type' => SCALAR() },
    'results_only'        => { 'map' => 'resultsOnly',        'type' => BOOLEAN() },
    'search_list'         => { 'map' => 'searchList',         'type' => ARRAY() },
    'search_param'        => { 'map' => 'searchParam',        'type' => SCALAR() },
    'search_url'          => { 'map' => 'searchUrl',          'type' => SCALAR() },
    'severe_field'        => { 'map' => 'severeField',        'type' => SCALAR() },
    'label_field'         => { 'map' => 'labelField',         'type' => SCALAR() },
    'value_field'         => { 'map' => 'valueField',         'type' => SCALAR() },
  },

  # Additional attributes that can be specified to add to the <input> element
  INPUT_ATTRIBUTES => ['class', 'display', 'maxlength', 'onchange', 'onkeyup', 'placeholder', 'size', 'value', 'style'],
};

## Method: new
##
## Purpose: Create a new IBEX::SuperSearch object
##
## Parameters: 0 - hash of parameters needed for building the input/SuperSearch object
##                 id - the id of the <input>; "_input" is appended to the name if this is not supplied
##                 name (required) - the name of the <input>
##                 maxlength - the maxlength of the <input>
##                 size - the size of the <input>
##                 value - the value of the <input>
##
##                 Other parameters available are present in INPUT_ATTRIBUTES
##
##                 See MAPPED_PARAMS for the parameters that are needed for the javascript object
##
## Returns: An IBEX::SuperSearch object
sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {'_params' => {}}, $class;

  if (my $name = $params->{'name'}) {
    $self->{'name'} = $name;
  }
  else {
    die 'name is required';
  }

  ## create an id if we don't have one
  $self->{'id'} = exists $params->{'id'} ? $params->{'id'} : $self->{'name'} . '_input';

  foreach my $input_attr (@{INPUT_ATTRIBUTES()}, 'select_result') {
    if (exists $params->{$input_attr}) {
      $self->{$input_attr} = $params->{$input_attr};
    }
  }
  if ($self->{'placeholder'} && $self->{'value'} !~ /\S/) {
    $self->{'value'} = $self->{'placeholder'};
    $self->{'class'} .= ' ' if $self->{'class'} =~ /\S/;
    $self->{'class'} .= 'placeholder_text';
  }

  foreach my $param (keys %{$params}) {
    $self->_map_param($param, $params->{$param});
  }

  return $self;
}

## Method: get_display
##
## Purpose: Get the html display of the <input>
##
## Parameters: None
##
## Returns: An html string of the <input> tag created
sub get_display {
  my $self = shift;
  my $get_render_object = shift;

  my %attribs = map { $_ => $self->{$_} } @{INPUT_ATTRIBUTES()};
  $attribs{'autocomplete'} = 'off';
  $attribs{'id'}      = $self->{'id'};
  $attribs{'name'}    = $self->{'name'};
  $attribs{'onfocus'} = IBEX::Escape::js_html_escape($self->_get_js());

  my $input = IBEX::RenderObject::Element->new('input', \%attribs);

  return $get_render_object ? $input : $input->get_html();
}

## Method: _convert_to_bool
##
## Purpose: Convert the parameter to a javascript boolean
##
## Parameters: 0 - the parameter value that needs to be converted
##
## Returns: A JSON constant representation of the boolean
sub _convert_to_bool {
  shift if ref $_[0] eq __PACKAGE__;
  my $param_val = shift;

  return $param_val ? JSON::true() : JSON::false();
}

## Method: _get_js
##
## Purpose: Get the javascript for the onfocus of the <input>
##
## Parameters: None
##
## Returns: A javascript string used for the <input>'s onfocus
sub _get_js {
  my $self = shift;

  my $json = new JSON;
  my $js = q[if (!jQuery(this).data("SuperSearch")){] .
          qq[new SuperSearch("$self->{'id'}",] . $json->encode($self->{'_params'}) . ($self->{'select_result'} ? ', ' . $self->{'select_result'} : '') . ')}';

  return $js;
}

## Method: _map_param
##
## Purpose: Map the perl parameters to javascript parameters
##
## Parameters: 0 - the name of the perl parameter (must exist in MAPPED_PARAMS)
##             1 - the value of the perl parameter (ref must match REF_TYPES)
##
## Returns: None, the mapped value is stored in $self->{'_params'}
sub _map_param {
  my $self = shift;
  my $param = shift;
  my $param_val = shift;

  if (exists MAPPED_PARAMS()->{$param}) {
    my $correct_param_type = MAPPED_PARAMS()->{$param}->{'type'};

    ## Just like in an interview, check the references
    if (ref $param_val ne REF_TYPES()->{$correct_param_type}) {
      my $type = ref $param_val;
      die qq["$type" is an invalid parameter type for $param (needs "] . REF_TYPES()->{$correct_param_type} .q[")];
    }

    if ($correct_param_type eq BOOLEAN()) {
      $param_val = _convert_to_bool($param_val);
    }
    $self->{'_params'}->{MAPPED_PARAMS()->{$param}->{'map'}} = $param_val;
  }
  return;
}

1;
