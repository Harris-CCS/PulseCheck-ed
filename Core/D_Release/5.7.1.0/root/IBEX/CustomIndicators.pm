use strict;

## Package: IBEX::CustomIndicators
##
## Purpose: Load the custom indicators for a site
##
## Methods: new
##          get_all_active_ci
##          get_all_ci
##          get_ci_by_code
##          get_ci_by_site
##          get_all_code_data
##          get_code_data
##          get_code_share_site
##          get_image
##          get_image_ids
##          get_ind_display
##          get_pat_display
##          get_template_data
##          _convert_image
##          _convert_template_data
##
## Tests:
package IBEX::CustomIndicators;

use JSON;

## Method: new
##
## Purpose: create a new IBEX::CustomIndicators object
##
## Parameters: 0 - an IBEX::DB object
##             1 - the current site
##
## Returns: an IBEX::CustomIndicators object
sub new {
  my $class = shift;
  my $db = shift;
  my $site = shift;

  my $self = bless {'db' => $db, 'site' => $site}, $class;

  return $self;
}

## Method: get_all_active_ci
##
## Purpose: get all of the active custom indicators for a site
##
## Parameters: None
##
## Returns: a hash ref with the the keys being the codes
##          and the values being all of the data for the row
sub get_all_active_ci {
  my $self = shift;

  my %custom_inds;
  while (my $res = $self->{'db'}->select_rows('select ci.id,ci.site,ci.code,ci.description,ci.template,ci.status,ci.patient_display,ci.indicator_display,ci.archive_pullthru,ci.modified_user,ci.modified_date,cci.position from custom_indicators ci '
                                            . 'join current_custom_indicators cci on ci.id=cci.custom_indicator_id where cci.site = ? and ci.status = ?',
                                              $self->{'site'}, 'A')) {
    $custom_inds{$res->{'code'}} = $res;
  }

  return \%custom_inds;
}


## Method: get_all_ci
##
## Purpose: get all of the current custom indicators for a site
##
## Parameters: None
##
## Returns: a hash ref with the the keys being the codes
##          and the values being all of the data for the row
sub get_all_ci {
  my $self = shift;

  my %custom_inds;
  while (my $res = $self->{'db'}->select_rows('select ci.id,ci.site,ci.code,ci.description,ci.template,ci.status,ci.patient_display,ci.indicator_display,ci.archive_pullthru,ci.modified_user,ci.modified_date from custom_indicators ci join current_custom_indicators cci on ci.id=cci.custom_indicator_id where cci.site = ?', $self->{'site'})) {
    $custom_inds{$res->{'code'}} = $res;
  }

  return \%custom_inds;
}

## Method: get_ci_by_code
##
## Purpose: get the custom indicators for a specific code
##
## Parameters: 0 - a code
##
## Returns: the data the custom indicator code points to
sub get_ci_by_code {
  my $self = shift;
  my $code = shift;

  my $cs_site = $self->get_code_share_site($code);
  return $self->{'db'}->select_row('select id,site,code,description,template,status,patient_display,indicator_display,archive_pullthru,modified_user,modified_date from custom_indicators where code = ? and site = ?', $code, $cs_site);
}

## Method: get_ci_by_site
##
## Purpose: get the custom indicators for a specific site
##
## Parameters: 0 - a site
##
## Returns: the data the custom indicator site points to
sub get_ci_by_site {
  my $self = shift;
  my $site = shift;

  my %custom_inds;
  while (my $res = $self->{'db'}->select_rows('select id,site,code,description,template,status,patient_display,indicator_display,archive_pullthru,modified_user,modified_date from custom_indicators where site = ? and status = ?', $site, 'A') ) {
    $custom_inds{$res->{'code'}} = $res;
  }

  return \%custom_inds;
}

## Method: get_all_code_data
##
## Purpose: get all custom indicators code data
##
## Parameters: none
##
## Returns: all code data for all custom indicators
sub get_all_code_data {
  my $self = shift;

  my %images;
  while (my $res = $self->{'db'}->select_rows('select id,name from custom_indicator_images') ) {
    $images{$res->{'id'}} = $res->{'name'};
  }
  
  my %custom_inds;
  while (my $res = $self->{'db'}->select_rows('select site,code,template from custom_indicators order by site,code') ) {
    my $template = _convert_template_data($res->{'template'});
    foreach my $row (@{$template}) {
      my $id = $row->{'image'};
      my $image = $images{$row->{'image'}};
      $custom_inds{$res->{'site'}}->{$res->{'code'}}->{$row->{'code'}} = {'id' => $id, 'image' => $image};
    }
  }

  return \%custom_inds;
}

## Method: get_code_data
##
## Purpose: get the custom indicators code data for a specific type, code, and site
##
## Parameters: 0 - a type
##             1 - a code
##             2 - a site
##
## Returns: the data the custom indicator type & code & site points to
sub get_code_data {
  my $self = shift;
  my $type = shift;
  my $code = shift;
  my $cs_site = shift;

  my $template = $self->get_template_data($type, $cs_site);
  foreach my $row (@{$template}) {
    next if $row->{'code'} ne $code;
    $row->{'id'} = $row->{'image'};
    $row->{'image'} = _convert_image($row->{'image'},$self->{'db'});
    return $row;
  }

  return {};
}

## Method: get_code_share_site
##
## Purpose: gets the code share site for custom_indicator table lookups
##
## Parameters: 0 - code
##
## Returns: site
sub get_code_share_site {
  my $self = shift;
  my $code = shift;

  my $sql = 'SELECT ci.site FROM current_custom_indicators cci, custom_indicators ci WHERE cci.custom_indicator_id = ci.id '
          . 'AND cci.site=? AND ci.id IN (SELECT c.id FROM custom_indicators c WHERE c.code=?)';
  my $cs_site = $self->{'db'}->select_row($sql, $self->{'site'}, $code)->{'site'};
  return $cs_site || $self->{'site'};
}

## Method: get_image
##
## Purpose: gets the custom indicator image based off an id
##
## Parameters: 0 - id
##
## Returns: image file name
sub get_image {
  my $self = shift;
  my $id = shift;

  return _convert_image($id, $self->{'db'});
}

## Method: get_image_ids 
##
## Purpose: gets all of the custom indicator image ids
##
## Parameters: none
##
## Returns: hashref of image ids
sub get_image_ids  {
  my $self = shift;

  my %ids;
  while (my $res = $self->{'db'}->select_rows('select id from custom_indicator_images') ) {
    $ids{$res->{'id'}} = 1;
  }

  return \%ids;
}

## Method: get_ind_display
##
## Purpose: get the active indicator display customer indicators
##
## Parameters: none
##
## Returns: hashref of active indicator display custom indicators
sub get_ind_display {
  my $self = shift;

  my $ci_vals = $self->get_all_active_ci();
  my %ind_display;
  foreach my $type (keys %{$ci_vals}) {
    next if $ci_vals->{$type}->{'indicator_display'} ne 'Y';
    $ind_display{$type} = 1;
  }

  return \%ind_display;
}

## Method: get_pat_display
##
## Purpose: get the active patient display customer indicators
##
## Parameters: none
##
## Returns: hashref of active patient display custom indicators
sub get_pat_display {
  my $self = shift;

  my $ci_vals = $self->get_all_active_ci();
  my %pat_display;
  foreach my $type (keys %{$ci_vals}) {
    next if $ci_vals->{$type}->{'patient_display'} ne 'Y';
    $pat_display{$type} = 1;
  }

  return \%pat_display;
}

## Method: get_template_data
##
## Purpose: get the custom indicators template for a specific code
##
## Parameters: 0 - a code
##
## Returns: the template data the custom indicator code points to
sub get_template_data {
  my $self = shift;
  my $code = shift;
  my $share_site = shift;

  my $cs_site = $share_site || $self->get_code_share_site($code);
  my $template = $self->{'db'}->select_row('select template from custom_indicators where code = ? and site = ?', $code, $cs_site)->{'template'};
  return _convert_template_data($template);
}

## Method: _convert_image
##
## Purpose: changes the image id value to the image name value
##
## Parameters: 0 - image id
##             1 - db handle
##
## Returns: image name
sub _convert_image {
  my $image_num = shift;
  my $db        = shift;

  my $name = $db->select_row('select name from custom_indicator_images where id = ?', $image_num)->{'name'};
  return $name;
}

## Method: _convert_template_data
##
## Purpose: changes the JSON formatted sub code data to a perl array ref of data
##
## Parameters: 0 - JSON formatted sub code data
##
## Returns: array ref of sub code data
sub _convert_template_data {
  my $template = shift;

  my $hash = from_json($template);
  my $results = $hash->{'list'};

  return $results;
}

1;
