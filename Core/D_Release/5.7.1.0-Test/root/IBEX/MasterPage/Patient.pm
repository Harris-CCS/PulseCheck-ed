use strict;

# Package: IBEX::MasterPage::Patient
#
# Purpose: MasterPage object to draw patient page headers
#
# Methods: execute_js
#          get_patient_bar
#          ibex
#          loader_js
#          pat
#          user_toolbar
#
# Methods that can die:
#          pat
#
# Test: IBEX_MasterPage_Patient.t

package IBEX::MasterPage::Patient;

use IBEX::Escape;
use IBEX::Patient;
use IBEX::MasterPage::Constants qw(:all);

use base 'IBEX::MasterPage::User';

# Method:  execute_js
# Purpose: Set and get javascript code to execute
# Params:  0+: An array of javascript code
# Returns: list of js functions
# Note:    This routine makes sure to include setting of the 
#          currentPatient javascript hash
sub execute_js {
  my $self = shift;
  my @js_to_execute = @_;

  my @total_js = $self->SUPER::execute_js(@js_to_execute);

  if (my $pat = $self->pat()) {
    my @current_patient_data;
    while (my ($k, $v) = each %{$self->current_patient()}) {
      push @current_patient_data, "'$k':'" . IBEX::Escape::js_escape($pat->get_field($v)) . "'";
    }
    
    push @total_js, 'currentPatient = {' . join(',', @current_patient_data) . q[};];
  }

  return @total_js;
}

# Method:  get_patient_bar
# Purpose: Create a RenderObjectElement for the patient bar
# Params:  none
# Returns: RenderObjectElement
sub get_patient_bar {
  my $self = shift;

  my $header_bar = $self->pat->get_header_bar($self->patbar_params);
  return $self->SUPER::get_patient_bar($header_bar);
}

# Method:  ibex
# Purpose: Set and get ibex number
# Params:  0: ibex number (optional)
#          1: Flag to not update drs.ibex
# Returns: ibex number
sub ibex {
  my ($self, $ibex, $no_update) = @_;

  if ($ibex) {
    $self->drs->set_fields('ibex'=>$ibex) unless $no_update;
    $self->{'ibex'} = $ibex;
  }
  return $self->{'ibex'};
}

# Method:  loader_js
# Purpose: Get javascript to run at onload
# Params:  none
# Returns: javascript string
sub loader_js {
  my $self = shift;
    
  return $self->SUPER::loader_js() . ";window.status='" . IBEX::Escape::js_escape($self->pat()->get_name()) . "';";
}

# Method:  pat
# Purpose: Set and get IBEX::Patient object
# Params:  0: pat hashref, ibex number, or IBEX::Patient object (optional)
#          1: Flag to not update drs.ibex
# Returns: IBEX::Patient object
sub pat {
  my ($self, $pat, $no_update) = @_;

  if ($pat || !$self->{'pat'}) {
    if (!$pat) {
      $pat = IBEX::Patient->new($self->ibex);
    }
    elsif (!ref $pat || ref $pat eq ref {}) {
      $pat = IBEX::Patient->new('ibex' => $pat);
    }
    die "Invalid parameter for pat().\n" if ref $pat ne 'IBEX::Patient';
    die "Patient does not exist on current site.\n" . $pat->get_field('site') . '|' . $self->site if $pat->get_field('site') != $self->site;
    $self->{'pat'} = $pat;
    $self->ibex($pat->get_field('ibex'), $no_update);
  }
  return $self->{'pat'};
}

# Method:  user_toolbar
# Purpose: Get patient specific html for user toolbar
# Params:  none
# Returns: user toolbar html
sub user_toolbar {
  my $self = shift;

  my $tb_html = $self->SUPER::user_toolbar();

  # replace links' css classnames
  $tb_html =~ s/toolbar_nonpat/toolbar/g;

  my $ibex = $self->ibex;
  $tb_html =~ s/\$\$IBEX\$\$/$ibex/g;

  foreach my $col ('medrec','acctnum','person','ssn','dob') {
    my $value = IBEX::Escape::js_escape($self->pat->get_field($col));
    my $field = uc $col;
    $tb_html =~ s/\$\$PAT\.$field\$\$/$value/g;
  }
  return $tb_html;
}

1;

