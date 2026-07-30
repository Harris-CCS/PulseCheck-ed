use strict;

## Package: IBEX::Tabs
##
## Purpose: Tab bar creation and retrieval functionality
##
## Methods: new
##          active
##          check_requirements
##          get_tab_bar
##          get_tab_bar_html
##          ibex
##          set_header_content
##          type
##          _generate_tab
##          _generate_tab_bar
##          _init
##          _load_requirements
##          _mp
##
## Tests:   IBEX_Tabs.t

package IBEX::Tabs;
use IBEX::Permission;
use IBEX::OrgOptions;
use IBEX::RenderObject;
use IBEX::RenderObject::Element;

############################################################################### 
# Adding new tab bars requires additions/changes with 4 sets of constants
# First, update the tab link id grouping - counting up from last entry with a
# constant for each new tab.
# Next, add a new constant for the new tab bar order, like ALL_MED_PRO_TABS.
# Lastly, the REQUIREMENTS and TAB_DATA constants also need to be updated with
# the appropriate data.
###############################################################################

# Tab link ids
use constant { ALLERGIES              => 0,
               MEDICATIONS            => 1,
               PROBLEM_LIST           => 2,
               RECONCILIATION         => 3,
               EXTERNAL_CLINICAL_DATA => 4,
};

# Tab array ref for ordering of allergies, medications, problem list, etc.
# For naming purposes, use the first three letters of the first three tabs
use constant ALL_MED_PRO_TABS => [
                               ALLERGIES(),
                               MEDICATIONS(),
                               PROBLEM_LIST(),
                               RECONCILIATION(),
                               EXTERNAL_CLINICAL_DATA(),
];

# Tab org related labels
use constant { ORG_FIELD => 'org_field',
               ORG_OPT   => 'org_opt',
};

# Tab permission related methods
use constant { IS_AT_LEAST_READ => 'is_at_least_read',
               IS_EXCLUDE       => 'is_exclude',
               IS_READ          => 'is_read',
               IS_WRITE         => 'is_write',
};

# Tab requirements for determining whether permissions are granted 
use constant REQUIREMENTS => {
               ALLERGIES()              => {
                 IS_AT_LEAST_READ()     => {IBEX::Permission::ALLERGIES(),},
                                           },
               MEDICATIONS()            => {
                 IS_AT_LEAST_READ()     => {IBEX::Permission::CHANGE_PATIENT(),},
                 ORG_FIELD()            => {'gotmeds' => 'Y',},
                                           },
               PROBLEM_LIST()           => {
                 IS_AT_LEAST_READ()     => {IBEX::Permission::PROBLEM_LIST(),},
                 ORG_OPT()              => {IBEX::OrgOptions::PROBLEM_LIST() => IBEX::OrgOptions::YES(),},
                                           },
               RECONCILIATION()         => {
                 IS_AT_LEAST_READ()     => {IBEX::Permission::MED_RECONCILIATION(),},
                 ORG_FIELD()            => {'gotmeds' => 'Y',},
                                           },
               EXTERNAL_CLINICAL_DATA() => {
                 IS_AT_LEAST_READ()     => {IBEX::Permission::ORDERS(),},
                 ORG_FIELD()            => {'gothie' => 'Y',},
                                           },
};

# Tab href constants
use constant { IBEX        => '$$IBEX$$',
               IBEX_REGEXP => '\$\$IBEX\$\$',
};

# Tab type data
use constant TAB_DATA => {
               ALLERGIES()              => {'href'    => 'ibex1s.ibx?aorm=a&p=' . IBEX(),
                                            'display' => 'Allergies',
                                           },
               MEDICATIONS()            => {'href'    => 'ibex1s.ibx?aorm=m&p=' . IBEX(),
                                            'display' => 'Medications',
                                           },
               PROBLEM_LIST()           => {'href'    => 'ibex7e.ibx?p=' . IBEX(),
                                            'display' => 'Problem List',
                                           },
               RECONCILIATION()         => {'href'    => 'ibex1s.ibx?aorm=r&p=' . IBEX(),
                                            'display' => 'Reconciliation',
                                           },
               EXTERNAL_CLINICAL_DATA() => {'href'    => 'ibex7u.ibx?p=' . IBEX(),
                                            'display' => 'External Clinical Data',
                                           },
};

# Parameters used in new method
use constant PARAMS => [
  'active',
  'ibex',
  'type',
];

#
# Method:  new
#
# Purpose: Create an IBEX::Tab object
#
# Params:  0: input hash reference with following keys:
#             'mp' => masterpage object
#             'active' => active page id
#             'ibex' => patient ibex
#             'type' => tab bar type
#
# Returns: self
#
sub new {
  my $class  = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  my $self = bless {}, $class;

  foreach my $param (@{PARAMS()}) {
    if ($params->{$param}) {
      $self->$param($params->{$param});
    }
  }

  $self->{'reqs'}   = {};
  $self->_init($params->{'mp'});
  $self->_load_requirements();

  return $self;
}

#
# Method:  active
#
# Purpose: Get/Set the active tab id
#
# Params:  None  
#
# Returns: active tab id
#
sub active {
  my $self = shift;
  my $active = shift;

  if ( $active ) {
    $self->{'active'} = $active;
  }

  return $self->{'active'};
}

#
# Method:  check_requirements
#
# Purpose: Validate a specific tab id against the necessary user
#          permissions and site options (both types: got<opt> and opts.<opt>,
#          where applicable) to determine if access should be granted.
#
# Params:  0: tab id to check
#
# Returns: 1 for tab available or '' for tab not available
#
sub check_requirements {
  my $self = shift;
  my $id_to_check = shift;

  unless (ref $self->{'reqs'} eq ref {}) {
    $self->_load_requirements();
  }

  ## if there is a requirement, check if we met it, otherwise return true
  ## (no requirement needed)
  return exists $self->{'reqs'}->{$id_to_check}
                ? $self->{'reqs'}->{$id_to_check}
                : 1;
}

#
# Method:  get_tab_bar
#
# Purpose: Retrieve the render object element(s) for the tab bar
#
# Params:  None  
#
# Returns: render object element(s) representing the tab bar
#
sub get_tab_bar {
  my $self = shift;

  return $self->_generate_tab_bar();
}

#
# Method:  get_tab_bar_html
#
# Purpose: Retrieve the html for the tab bar
#          Used in cases where masterpage not fully implemented
#
# Params:  None  
#
# Returns: html representing the tab bar
#
sub get_tab_bar_html {
  my $self = shift;

  if ( !$self->_mp->header_content() ) {
    $self->set_header_content();
  }

  my @header_content = $self->_mp->header_content();
  
  return $header_content[0]->get_html();
}

#
# Method:  ibex
#
# Purpose: Get/Set the patient ibex for the tab bar
#
# Params:  None  
#
# Returns: Patient ibex for the tab bar
#
sub ibex {
  my $self = shift;
  my $ibex = shift;

  if ( $ibex ) {
    $self->{'ibex'} = $ibex;
  }

  return $self->{'ibex'};
}

#
# Method:  set_header_content
#
# Purpose: set the header content in the masterpage object
#
# Params:  none
#
# Returns: none
#
sub set_header_content {
  my $self = shift;

  $self->_mp->header_content( $self->get_tab_bar() );

  return;
}

#
# Method:  type
#
# Purpose: Get/Set the tab bar type
#
# Params:  None  
#
# Returns: array ref (tab bar type)
#
sub type {
  my $self = shift;
  my $type = shift;

  if ( $type ) {
    $self->{'type'} = $type;
  }

  return $self->{'type'};
}

#
# Method:  _generate_tab
#
# Purpose: Generate a tab for the tab bar
#
# Params:  0: tab id
#
# Returns: IBEX::RenderObject::Element
#
sub _generate_tab {
  my $self   = shift;
  my $tab_id = shift;

  my $tab = IBEX::RenderObject::Element->new( 'td', { 'class' => 'normal' } );
  return $tab unless (defined $tab_id);

  my $text  = TAB_DATA()->{$tab_id}->{'display'};
  my $class = 'title_info';
  my $link  = TAB_DATA()->{$tab_id}->{'href'} if ( $self->active() != $tab_id );
  if ( $link ) {
    my $IBEX = $self->ibex();
    $link =~ s/${\(IBEX_REGEXP())}/$IBEX/;
    $text = IBEX::RenderObject::Element->new(
      'a', {
        'class'     => 'ibexlist',
        'href'      => $link,
        'innerHTML' => TAB_DATA()->{$tab_id}->{'display'},
      }
    );
    $class .= ' normal';
  }

  $tab->set_attribs( {
      'class'    => $class,
      'width'    =>  int(100 / @{$self->type()}) . '%',
      'children' => [$text],
    }
  );

  return $tab;
}

#
# Method:  _generate_tab_bar
#
# Purpose: Create the tab bar
#
# Params:  none
#
# Returns: IBEX::RenderObject::Element
#
sub _generate_tab_bar {
  my $self         = shift;

  my $tab_bar      = IBEX::RenderObject::Element->new( 'table', { 'width' => '100%' } );
  my $tab_bar_body = $tab_bar->append_child('tbody');
  my $links_row    = $tab_bar_body->append_child( 'tr', { 'class' => 'grid_header' } );

  foreach my $tab_id ( @{$self->type()} )
  {
    next if ( !$self->check_requirements($tab_id) );
    $links_row->append_child( $self->_generate_tab( $tab_id ) );
  }

  return $tab_bar;
}

#
# Method:  _init
#
# Purpose: initialize the IBEX::Tabs object
#
# Params:  0: masterpage object
#
# Returns: None
#
sub _init {
 my $self = shift;
 my $mp   = shift;

 if (!UNIVERSAL::isa($mp, 'IBEX::MasterPage')) {
  $mp = $IBEX::AUTH::MasterPage;
 }
 $self->{'mp'}       = $self->_mp($mp);
 $self->{'perms'}    = $mp->drs->permissions();
 $self->{'org'}      = $mp->org();
 $self->{'org_opts'} = $mp->org->org_options();

 return;
}

#
# Method:  _load_requirements
#
# Purpose: Set the reqs attribute
#
# Params:  None
#
# Returns: None
#
sub _load_requirements {
  my $self = shift;

  my $perms = $self->{'perms'};
  my $org   = $self->{'org'};
  my $opts  = $self->{'org_opts'};

  TAB: foreach my $tab ( keys %{REQUIREMENTS()} ) {
    foreach my $reqs ( keys %{REQUIREMENTS()->{$tab}} ) {
      if ( $reqs eq ORG_FIELD() || $reqs eq ORG_OPT() ) {
        foreach my $field ( keys %{REQUIREMENTS()->{$tab}->{$reqs}} ) {
          next if ( ( $reqs eq ORG_FIELD() && $org->get_field($field) eq REQUIREMENTS()->{$tab}->{$reqs}->{$field} )
                 || ( $reqs eq ORG_OPT() && $opts->get_option($field) eq REQUIREMENTS()->{$tab}->{$reqs}->{$field} ) );
          $self->{'reqs'}->{$tab} = 0; 
          next TAB;
        }
      }
      else {
        foreach my $field ( keys %{REQUIREMENTS()->{$tab}->{$reqs}} ) {
          next if ( $perms->$reqs($field) );
          $self->{'reqs'}->{$tab} = 0; 
          next TAB;
        }
      }
    }
    $self->{'reqs'}->{$tab} = 1; 
  }

  return;
}

#
# Method:  _mp
#
# Purpose: set/get the masterpage object
#
# Params:  0: (optional) masterpage object
#
# Returns: masterpage object
#
sub _mp {
  my $self = shift;
  my $mp = shift;

  if ( $mp ) {
    $self->{'mp'} = $mp;
  }

  return $self->{'mp'};
}

1;
