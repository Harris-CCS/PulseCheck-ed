use strict;

# Package: IBEX::DurationOverride::Actions
#
# Purpose: Retrieve Duration Override actions
#
# Methods: new
#          get_duration_overrides
#          get_duration_override_descriptions
#          get_duration_override_options
#          load_duration_overrides
#          _idb
#          _org
package IBEX::DurationOverride::Actions;

use IBEX::CodeShare;
use IBEX::DB;
use IBEX::Org;

# Method:  new
# Purpose: create new object
# Params:  0: site number or org object
# Returns: self
sub new {
  my $class = shift;
  my $org = shift;

  my $self = bless {}, $class;
  $self->_org($org);

  return $self;
}

# Method:  get_duration_overrides
# Purpose: get duration override data
# Params:  none
# Returns: arrayref of hashrefs of duration override data
sub get_duration_overrides {
  my $self = shift;

  if (!exists $self->{'data'}) {
    $self->load_duration_overrides();
  }
  return $self->{'data'};
}

# Method:  get_duration_override_descriptions
# Purpose: get duration override descriptions for display
# Params:  none
# Returns: hashref of code => description
sub get_duration_override_descriptions {
  my $self = shift;

  my $cs = $self->_org()->code_share();
  my $site = $cs->get_cs_site(IBEX::CodeShare::DURATION_OVERRIDE());
  my %ovrs;
  my $sql = 'SELECT * FROM duration_override WHERE site=? AND status=?';

  while (my $res = $self->_idb->select_rows($sql, $site, 'A')) {
    $ovrs{$res->{'code'}} = $res->{'description'};
  }

  return \%ovrs;
}

# Method:  get_duration_override_options
# Purpose: get duration override data for use by IBEX::AlgMed::build_option_list()
# Params:  none
# Returns: arrayref of hashrefs of override data for a select dropdown
sub get_duration_override_options {
  my $self = shift;

  my $overrides = $self->get_duration_overrides();
  my @opts;
  foreach my $item (@{$overrides}) {
    push @opts, {'text' => $item->{'description'}, 'value' => $item->{'code'}};
  }

  return \@opts;
}

# Method:  load_duration_override
# Purpose: preload duration override data
# Params:  none
# Returns: none
sub load_duration_overrides {
  my $self = shift;

  my $data = [];
  my $cs   = $self->_org()->code_share();
  my $site = $cs->get_cs_site(IBEX::CodeShare::DURATION_OVERRIDE());

  my $sql = 'SELECT * FROM duration_override WHERE site=? AND status=? ORDER BY position';
  while (my $action = $self->_idb->select_rows($sql, $site, 'A')) {
    push @{$data}, $action;
  }
  $self->{'data'} = $data;

  return;
}

# Method:  _idb
# Purpose: get IBEX::DB
# Params:  none
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;

  if (!exists $self->{'_idb'}) {
    $self->{'_idb'} = IBEX::DB->allocate();
  }
  return $self->{'_idb'};
}

# Method:  _org
# Purpose: set and get org
# Params:  0: site number or org object
# Returns: org object
sub _org {
  my $self = shift;
  my $org = shift;

  if ($org) {
    if (!ref $org || ref $org eq ref {}) {
      $org = IBEX::Org->new($org);
    }
    die "Invalid parameter for org().\n" if ref $org ne 'IBEX::Org';
    $self->{'_org'} = $org;
  }
  return $self->{'_org'};
}

1;
