use strict;

# Package: IBEX::DemographicsStandards::Actions
#
# Purpose: Retrieve Demographics actions
#
# Methods: new
#          get_demographics
#          get_demographics_descriptions
#          get_demographics_options
#          load_demographics
#          _idb
#          _org
#          _type
package IBEX::DemographicsStandards::Actions;

use IBEX::CodeShare;
use IBEX::DB;
use IBEX::Org;
use IBEX::Patient::Constants;

# Method:  new
# Purpose: create new object
# Params:  0: site number or org object
#          1: type
# Returns: self
sub new {
  my $class = shift;
  my $org = shift;
  my $type = shift;

  my $self = bless {}, $class;
  $self->_org($org);
  $self->_type($type);

  return $self;
}

# Method:  get_demographics
# Purpose: get demographics data
# Params:  none
# Returns: arrayref of hashrefs of demographics data
sub get_demographics {
  my $self = shift;

  if (!exists $self->{'data'}) {
    $self->load_demographics();
  }
  return $self->{'data'};
}

# Method:  get_demographics_descriptions
# Purpose: get demographics descriptions for display
# Params:  none
# Returns: hashref of code => description
sub get_demographics_descriptions {
  my $self = shift;

  my $cs = $self->_org()->code_share();
  my $site = $cs->get_cs_site(IBEX::Patient::Constants::DEMOGRAPHICS_MAP()->{$self->{'_type'}});
  my %desc;
  my $sql = 'SELECT * FROM demographics_standards WHERE site=? AND type=?';
  while (my $res = $self->_idb->select_rows($sql, $site, $self->{'_type'})) {
    $desc{$res->{'code'}} = $res->{'description'};
  }

  return \%desc;
}

# Method:  get_demographics_options
# Purpose: get demographics data for use by ::build_option_list()
# Params:  none
# Returns: arrayref of hashrefs of demographics data for a select dropdown
sub get_demographics_options {
  my $self = shift;

  my $demos = $self->get_demographics();
  my @opts;
  foreach my $item (@{$demos}) {
    push @opts, {'text' => $item->{'description'}, 'value' => $item->{'code'}};
  }

  return \@opts;
}

# Method:  load_demographics
# Purpose: preload demographics data
# Params:  none
# Returns: none
sub load_demographics {
  my $self = shift;

  my $data = [];
  my $cs   = $self->_org()->code_share();
  my $site = $cs->get_cs_site(IBEX::Patient::Constants::DEMOGRAPHICS_MAP()->{$self->{'_type'}});
  my $sql = 'SELECT * FROM demographics_standards WHERE site=? AND type=? ORDER BY description';
  while (my $action = $self->_idb->select_rows($sql, $site, $self->{'_type'})) {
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

# Method:  _type
# Purpose: set and get type
# Params:  0: type
# Returns: type
sub _type {
  my $self = shift;
  my $type = shift;

  if ($type) {
    my $found = 0;
    foreach my $code (keys %{IBEX::Patient::Constants::DEMOGRAPHICS_MAP()}) {
      next unless $code eq $type;
      $found = 1;
    }
    die "Invalid parameter for _type().\n" unless $found;
    $self->{'_type'} = $type;
  }
  return $self->{'_type'};
}
1;
