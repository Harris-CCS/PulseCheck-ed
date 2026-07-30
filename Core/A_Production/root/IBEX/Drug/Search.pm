use strict;

## Package: IBEX::Drug::Search
##
## Purpose:
##
## Methods: new
##          get_category_list
##          step1_bar_search
##          step2_bar
##
## Tests:
package IBEX::Drug::Search;

use IBEX::DB;
use IBEX::DrugDB;

require 'lib26.ibx';

## Method: new
##
## Purpose: create a new IBEX::Drug::Search object
##
## Parameters: a hash or hashref with the following parameters:
##               active_match: match on this active ingredient
##               alt_field:    an alternate field to search
##               brand:        the default value for the search box
##               cat:          The selected category, if applicable.
##               formulary:    a boolean indicating to search the formulary table
##               getcookie:    url input name for a cookie
##               hide_header:  don't show a <tr> with the search label
##               ibex:         The patient's ibex number.
##               inpat:        Y/N flag to search for inpatient drugs
##               limit:        maximum number of results returned
##               load_form:    a boolean indicating a form should be created for the search
##               mode:         The mode being used for this search (such as 'sr'.)
##               name:         The name and id of the input text search field
##               no_active_match: do not match on active ingredient
##               no_row_tags:  do not add <tr> tags
##               outpat:       Y/N flag to search for outpatient drugs
##               pcng:         a boolean to use IBEX::Autocomplete with pcng java api
##               pklistAdminOp Picklist admin page operation type: Find or Add
##               present_type: Presentation type (pass thru value for IBEX::Autocomplete)
##               present_keys: Presentation keys (pass thru value for IBEX::Autocomplete)
##               printout:     return the supersearch html from step1_bar_search
##               pyxis:        Y/N flag to search for pyxis machine drugs
##               restricted:   a boolean indicating we'll be doing restricted ordering (i.e. Order Knowledge)
##               search_goto:  For category searches, this is the page that the category
##                             select box's form should submit to.  For AJAX searches, this
##                             is page that generates and returns search results.  Do not
##                             include the 'ibex' portion of the page.  Example: 4s.
##               search_field: the field to search
##               search_site:  the site to use for the search
##               search_table: the table to search in
##               search_term_only: a boolean indicating only the search term should be passed to the Autocomplete object
##               select_action: The javascript function to run after selecting a search result
##               simple:       a boolean indicating the simple med name should be used
##               site:         the current site
##               stype:        The search type: allergies or currentmeds
##               submit_goto:  Used by AJAX search results.  This is the page that should
##                             be loaded when a result is selected. (such as 4s.)  Do not
##                             include the 'ibex' portion of the page.
##               template:     Reference to the HTML Template used for the display
##
## Returns: an IBEX::Drug::Search object
sub new {
  my $class = shift;
  my %args = ref $_[0] eq ref {} ? %{ $_[0] } : @_;

  my $self  = {};
  bless $self, $class;

  foreach ('template', 'ibex', 'mode', 'cat', 'submit_goto', 'search_goto', 'select_action',
           'brand', 'load_form', 'hide_header', 'formulary', 'inpat', 'outpat', 'pyxis', 'site',
           'active_match', 'no_active_match', 'no_row_tags', 'search_site', 'search_table',
           'search_field', 'alt_field', 'getcookie', 'pcng', 'printout', 'stype', 'limit', 'name',
           'pklistAdminOp', 'present_type', 'present_keys', 'simple', 'restricted', 'search_params',
           'extra_data', 'erx_search', 'search_term_only', ) {

    $self->{$_} = $args{$_} if exists $args{$_};
  }

  return $self;
}

## Method: get_category_list
##
## Purpose: get the the list of different categories for the step1 dropdown
##
## Parameters: 0 - an IBEX::DrugDB object
##
## Returns: an array ref of the categoreis
sub get_category_list {
  my $drugdb = shift;

  my $categories = $drugdb->get_categories({ 'formulary' => 'rx' });
  my @options;
  foreach my $category (@{$categories}) {
    if ($category->{'is_cat'}) {
      push @options, {}, { 'label' => uc $category->{'name'} };
    }
    else {
      push @options, { 'value' => $category->{'sub_cat'}, 'label' => $category->{'name'} };
    }
  }

  return \@options;
}

## Method: step1_bar_search
##
## Purpose: prepare to do a search based on category by setting parameters on the object's template
##
## Parameters: None
##
## Returns: None
sub step1_bar_search {
  my $self = shift;

  my $tmpl = $self->{'template'};
  $tmpl->param(
    'show_search' => 1,
    'submit_goto' => $self->{'submit_goto'},
    'ibex'        => $self->{'ibex'},
    'mode'        => $self->{'mode'},
    'no_row_tags' => $self->{'no_row_tags'},
    'getcookie'   => $self->{'getcookie'},
  );

  if ($self->{'hide_header'}) {
    $tmpl->param('hide_header' => 1);
  } else {
    $tmpl->param('search_label' => 'Search');
  }

  my $f_val = ( $self->{'mode'} || 'rx' );

  my $searcher_html;
  if ($self->{'pcng'}) {
  	my $api_path    = '/pcng/api/drugs';
  	my $name        = $self->{'name'} || 'rxsearch';
    my $search_term = $self->{'search_field'} ? $self->{'search_field'} : 'name';
    my @filters;

    if ($self->{'stype'}) {
      # if for a picklist, use the getApiPath function
      $api_path = 'getApiPath';
    }
    else {
      # check for formulary filters
      foreach my $filter ('inpat', 'outpat', 'pyxis') {
        if ($self->{$filter} eq 'Y') {
          push @filters, $filter;
        }
      }
      # if a formulary or filter defined
      if ($self->{'formulary'} || @filters) {
        @filters = ('inpat', 'outpat', 'pyxis') unless @filters;
        $api_path .= '/formulary';
      }
    }

    my %remote_params = (
      'filter'       => \@filters,
      'exact'        => $self->{'formulary'} ? 'true' : 'false',
      'pickListType' => $self->{'stype'} eq 'allergies' ? 'A' : 'M',
      'resultLimit'  => $self->{'limit'} || 100,
      'op'           => $self->{'pklistAdminOp'},
      'simple'       => $self->{'simple'} ? 'true' : 'false',
      'restricted'   => $self->{'restricted'} ? 'true' : 'false',
      'erxSearch'    => $self->{'erx_search'} && $self->{'has_erx'} ? 'true' : 'false',
    );

    foreach my $search_param (keys %{$self->{'search_params'} || {}}) {
      $remote_params{$search_param} = $self->{'search_params'}->{$search_param};
    }

    require IBEX::Autocomplete;
    my $searcher = IBEX::Autocomplete->new(
      'name'          => $name,
      'api_path'      => $api_path,
      'width'         => '300',
      'select_action' =>  ($self->{'select_action'} || 'selectDrug'),
      'delay'         => '300',
      'min_length'    => '1',
      'value'         => $self->{'brand'},
      'search_term'   => $search_term,
      'remote_params' => \%remote_params,
      'presentation_type' => $self->{'present_type'} ? $self->{'present_type'} : 'autocomplete.default-template',
      'presentation_keys' => $self->{'present_keys'} ? $self->{'present_keys'} : [{'template' => 'text', 'item' => 'value'}],
      'extra_data'    => $self->{'extra_data'},
      'search_term_only' => $self->{'search_term_only'},
    );
    $searcher_html = $searcher->render();
  }
  else {
    # Configuration hash for generating AJAX search box and associated
    # form elements.
    #
    # See documentation in IBEX::HTML::TEMPLATE for more information on how this works.
    require IBEX::HTML::TEMPLATE;
    my $searcher_tmpl = IBEX::HTML::TEMPLATE::create('lib26_load_search.tmpl');
    $searcher_tmpl->param(
      IBEX::AJAX::load_auto_search_template(
        'maxlength'                => 255,
        'search_box'               => 'rxsearch',
        'search_box_width'         => '284px',
        'search_box_value'         => $self->{'brand'},
        'search_indicator_span'    => 'hourglass',
        'search_indicator_content' => 'rmi/images/hourglass_ani.gif',
        'query_url'                => 'ibex' . $self->{'search_goto'} . '.ibx?p=' . $self->{'ibex'} . "&f=$f_val&ajax=1&rxsearch=",
        'function'                 => 'load_func',
        'hidden_field'             => 'dummy',
      )
    );
    $searcher_html = $searcher_tmpl->output();
  }
  $tmpl->param('searcher' => $searcher_html);

  return $searcher_html if $self->{'printout'};
}

## Method: step2_bar
##
## Purpose: Prints out the step 2 search stuff.  In the case of a category selection,
##          the "Brand" select box is loaded.  In the case of an AJAX search, the
##          results are retrieved and sent back for display.
##
## Parameters: 0 - Whether or not this was a prescription search
##             1 - Whether or not this was a search submitted through the AJAX super searcher.
##             2 - Address of Meta data
##
## Returns: the brand based off the category selections
sub step2_bar {
  my $self = shift;
  my ($RXSEARCH, $AJAX, $LIMIT, $BRAND, $META) = @_;

  my $drugdb = IBEX::DrugDB->new();
  my $search_results = [];
  if ( $self->{'submit_goto'} eq '4v' ) {
    $search_results = $drugdb->get_brands_by_search_name($RXSEARCH);
  }
  return IBEX::AJAX::build_json_list( $search_results ) if $AJAX;

  # There will be only one item in the array when the $AJAX operation is complete
  my $field = ( $self->{'search_field'} || 'brand' );
  return $search_results->[0]->{$field};

}

1;
