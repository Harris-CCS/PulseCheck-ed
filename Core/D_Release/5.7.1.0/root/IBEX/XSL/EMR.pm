use strict;

## Package: IBEX::XSL::EMR
##
## Purpose:
##
## Methods: new
##          render_xsl
##          _layout_template
##          _set_variables
##
## Tests:
package IBEX::XSL::EMR;

use IBEX::OrgOptions;
use IBEX::RenderObject::Element;
use IBEX::Time;

use base 'IBEX::XSL';

use constant TEMPLATES => ['data_display',
                           'footer',
                           'header',
                           'layout',
                           'med_admin_summary',
                           'page_header',
                           'patient_data'
                          ];

## Method: new
##
## Purpose: create a new IBEX::XSL::EMR object
##
## Parameters: 0 - an IBEX::Drs object or hash reference with user information
##
## Returns: a new IBEX::XSL::EMR object
sub new {
  my $class = shift;
  my $user = shift;

  unless (ref $user eq 'IBEX::Drs') {
    require IBEX::Drs;
    $user = IBEX::Drs->new($user);
  }

  my $self = $class->SUPER::new();
  $self->_set_attrib('user', $user);

  return $self;
}

## Method: render_xsl
##
## Purpose: render the master XSL file for the object
##
## Parameters: 0 - the print output view (p, p1, i1, i2, etc.)
##
## Returns: result of rendering the file
sub render_xsl {
  my $self = shift;
  my $output_view = shift;

  ## before we render the output, we'll need to add the proper templates as imports
  my $template_dir = $self->org->get_field('root') . 'fop/stylesheets/emr/';
  $self->add_includes(map { $template_dir . $_ . '.xsl' } @{TEMPLATES()});

  ## we need to set the variables for the current chart view we're doing
  $self->_set_variables($output_view);

  return $self->SUPER::render_xsl();
}

## Method: _layout_template
##
## Purpose: sets up the layout template the master template will call
##
## Parameters: none
##
## Returns: an IBEX::RenderObject::Element of the layout template
sub _layout_template {
  my $self = shift;

  my $tmpl = IBEX::RenderObject::Element->new('xsl:template', {'match' => 'ibex_medical_charts'});

  $tmpl->append_child('xsl:call-template', {'name' => 'layout'});

  return $tmpl;
}

## Method: _set_variables
##
## Purpose: set the variables needed by the templates
##
## Parameters: 0 - the print output view (p, p1, i1, i2, etc.)
##
## Returns: None
sub _set_variables {
  my $self = shift;
  
  ## if an output isn't passed in, do the primary print
  my $output_view = shift || 'p';

  my @vars = ({## start off setting the sequence for the view we're using
               'sort_val' => 'chart/entry/entry_id/@' . $output_view . 'seq',

               ## TODO: IBEX::Print_settings needs a way to give it a view (p, p1, p2, etc.)
               ##       and have constants (like how the data is grouped) allow easy access
               ##       for settings.  Once that happens, this can change to use it.
               ## Group by user or regular sort from Chart View
               'group_data_by' => $self->org->get_print_setting() ? 'entry/@num' : 'entry/user/@num',

               ## Patient data on top or bottom from Admin->Sites
               'patient_data_mode' => $self->org->get_org_option(IBEX::OrgOptions::PS_HEADER_LOC()) eq IBEX::OrgOptions::TOP_RIGHT() ?
                                      "'top'" :
                                      "'bottom'",

               ## Current time
               'user_time' => IBEX::Time::timestamp(),

               ## user who did the print
               'user_id'   => "'" . $self->_get_attrib('user')->{'init'} . "'",

              }
             );


  $self->add_variables(@vars);

  return;
}

1;