use strict;

# Package: IBEX::Indication::Actions
#
# Purpose: Retrieve Medication Indication actions
#
# Methods: new
#          get_cat_info
#          get_medication_indications
#          get_medication_indication_descriptions
#          get_medication_indication_list
#          get_medication_indication_options
#          load_medication_indications
#          _get_custom_by
#          _idb
#          _org
package IBEX::Indication::Actions;

use IBEX::CodeShare;
use IBEX::DB;
use IBEX::DrugDB;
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

# Method:  get_cat_info
# Purpose: get the drug category data
# Params:  none
# Returns: arrayref of hashrefs
sub get_cat_info {
  my $self = shift;

  my $cat = IBEX::DrugDB->new($self->_org(), $self->_idb())->get_categories();

  return $cat;
}

# Method:  get_medication_indications
# Purpose: get medication indication data
# Params:  none
# Returns: arrayref of hashrefs of indications data
sub get_medication_indications {
  my $self = shift;

  my @indications;
  foreach my $action (@{$self->_get_custom_by('order')}) {
    push @indications, \%{$action};
  }

  return \@indications;
}

# Method:  get_medication_indication_descriptions
# Purpose: get medication indication descriptions for printing
# Params:  none
# Returns: hashref of code => description
sub get_medication_indication_descriptions {
  my $self = shift;

  my $idb = $self->_idb();
  my $cs = $self->_org()->code_share();
  my $site = $cs->get_cs_site(IBEX::CodeShare::MED_INDICATION());
  my %inds;
  my $sql = 'SELECT * FROM medication_indication WHERE site=? AND status=?';

  while (my $res = $idb->select_rows($sql, $site, 'A')) {
    $inds{$res->{'code'}} = $res->{'description'};
  }

  return \%inds;
}

my %med_list;
# Method:  get_medication_indication_list
# Purpose: get medication indication list data
# Params:  site (optional - defaults to code share site)
# Returns: hashref of sub cats and ids
sub get_medication_indication_list {
  my $self = shift;
  my $site = shift;

  if (%med_list) {
    return \%med_list;
  }

  my $idb = $self->_idb();
  unless ( $site ) {
    my $cs = $self->_org()->code_share();
    $site = $cs->get_cs_site(IBEX::CodeShare::MED_INDICATION());
  }

  my $sql = 'SELECT sub_cat, id FROM medication_indication_list WHERE site=?';
  while (my $res = $idb->select_rows($sql, $site)) {
    $med_list{$res->{'sub_cat'}} = $res->{'id'};
  }

  return \%med_list;
}

# Method:  get_medication_indication_options
# Purpose: get medication indication data for use by IBEX::AlgMed::build_option_list()
# Params:  none
# Returns: arrayref of hashrefs of indications data for a select dropdown
sub get_medication_indication_options {
  my $self = shift;

  my $indications = $self->get_medication_indications();
  my @opts;
  foreach my $item (@{$indications}) {
    push @opts, {'text' => $item->{'description'}, 'value' => $item->{'code'}};
  }

  return \@opts;
}



# Method:  load_medication_indication
# Purpose: preload medication indication data
# Params:  none
# Returns: none
sub load_medication_indications {
  my $self = shift;

  my $by_code = {};
  my $by_order = [];
  my $idb = $self->_idb();
  my $cs = $self->_org()->code_share();
  my $site = $cs->get_cs_site(IBEX::CodeShare::MED_INDICATION());

  my $sql = 'SELECT * FROM medication_indication WHERE site=? AND status=? ORDER BY position';
  while (my $action = $idb->select_rows($sql, $site, 'A')) {
    $by_code->{$action->{'code'}} = $action;
    push @{$by_order}, $action;
  }
  $self->{'custom'} = {
    'by_code'  => $by_code,
    'by_order' => $by_order,
  };
  return;
}

# Method:  _get_custom_by
# Purpose: get custom actions by requested sort order
# Params:  0: sort order (code, order)
# Returns: hashref(code) or arrayref(order)
sub _get_custom_by {
  my $self = shift;
  my $by = shift;

  if (!exists $self->{'custom'}) {
    $self->load_medication_indications();
  }
  return $self->{'custom'}->{'by_'.$by};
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
