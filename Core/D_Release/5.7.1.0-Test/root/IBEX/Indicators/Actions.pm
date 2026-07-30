use strict;

# Package: IBEX::Indicators::Actions
#
# Purpose: Custom Indicators action function library
#
# Methods: new
#          delete_data_items
#          get_active_sites
#          get_all_codes
#          get_current_indicators
#          get_custom_indicators
#          get_image_files
#          insert_data_items
#          load_custom_indicators
#          _get_custom_by
#          _idb
#          _org
package IBEX::Indicators::Actions;

use IBEX::DB;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::SitePreferences;

use JSON;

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

# Method: delete_data_items
# Purpose: delete all page types for a specific name
# Params: 0: name
#         1: site
# Returns: none
sub delete_data_items {
  my $self = shift;
  my $name = shift;
  my $site = shift;

  my $idb = $self->_idb();
  my $sql = 'DELETE FROM data_items WHERE SITE =? AND NAME = ?';
  $idb->execute($sql, $site, $name);

  return;
}

# Method:  get_active_sites
# Purpose: get active site data
# Returns: arrayref of hashrefs of site data
sub get_active_sites {
  my $self = shift;
  
  my $idb = $self->_idb();
  my @sites;
  
  my $sql = 'SELECT site, name FROM org WHERE status=?';
  while (my $action = $idb->select_rows($sql, 'A')) {
    push @sites, $action;
  }
  return \@sites;
}

# Method:  get_all_codes
# Purpose: get all code & description indicators data
# Returns: arrayref of hashrefs of indicators data
sub get_all_codes {
  my $self = shift;
  
  my $idb = $self->_idb();
  my @codes;
  
  my $sql = 'SELECT code,description FROM custom_indicators';
  while (my $results = $idb->select_rows($sql)) {
    push @codes, $results;
  }
  return \@codes;
}

# Method: get_current_indicators
# Purpose: retrieve up to the 20 custom indicators currently in use
# Params: 0: site
# Returns: none
sub get_current_indicators {
  my $self = shift;
  my $site = shift;
  my $idb = $self->_idb();
  my $sql = '
    select cci.site, ci.site [source_site], cci.custom_indicator_id, ci.code, ci.description, ci.status, o.name
    from   current_custom_indicators cci
           inner join custom_indicators ci on ci.id = cci.custom_indicator_id
           inner join org o on o.site=ci.site
    where  cci.site=?
    order  by position asc';
  my @indicators;
  while (my $data = $idb->select_rows($sql, $site)) {
    push @indicators, $data
  }
  return @indicators;
}

# Method:  get_custom_indicators
# Purpose: get indicators data
# Returns: arrayref of hashrefs of indicators data
sub get_custom_indicators {
  my $self = shift;

  my @indicators;
  foreach my $action (@{$self->_get_custom_by('order')}) {
    push @indicators, \%{$action};
  }
  
  return \@indicators;
}

# Method:  get_image_files
# Purpose: get all image files
# Params:  none
# Returns: arrayref of hashref image data
sub get_image_files {
  my $self = shift;

  my (@files, %ids, %names);
  while (my $data = $self->_idb()->select_rows('select * from custom_indicator_images')) {
    $ids{$data->{'id'}} = $data->{'name'};
  }
  opendir( my $DR, $self->{'_org'}->get_field('root') . 'root/images/custom_indicators' );
  while ( readdir($DR) ) {
    next if substr($_,0,1) eq '.';
    $names{$_} = 1;
  }
  closedir $DR;
  # sort by id for use in ibex7v.ibx
  foreach my $id ( sort {$a <=> $b} keys %ids ) {
    next unless $names{$ids{$id}};
    push @files, {'name'=>$ids{$id}, 'id'=>$id};
  }
  
  return \@files;
}

# Method: insert_data_items
# Purpose: insert all page types for a specific name
# Params: 0: name
#         1: site
# Returns: none
sub insert_data_items {
  my $self = shift;
  my $name = shift;
  my $site = shift;

  require IBEX::DataItems;
  my $idb = $self->_idb();
  my $sql = 'INSERT INTO data_items (site,type,name,value,modified_user) VALUES (?,?,?,?,?)';
  foreach my $type (@{IBEX::DataItems::CUSTOM_INDICATOR_PAGES()}) {
    $idb->execute($sql, $site, $type, $name, 'P', 0);
  }

  return;
}

# Method:  load_custom_indicators
# Purpose: preload custom indicators
# Params:  none
# Returns: none
sub load_custom_indicators {
  my $self = shift;
  
  my $by_code = {};
  my $by_order = [];
  my $idb = $self->_idb();
  my $cs = $self->_org()->code_share();
  my $site = $cs->get_cs_site($cs->CUSTOM_INDICATORS());

  my $sql = 'SELECT ci.*,o.name FROM custom_indicators ci JOIN org o ON ci.site=o.site AND o.status = ? ORDER BY description';
  while (my $action = $idb->select_rows($sql, 'A')) {
    my $template;
    if (my $json = $action->{'template'}) {
      if ($template = from_json($json)) {
        if (!$template->{'list'}) {
          $template = '';
        }
      }
    }
    $action->{'template'} = $template;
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
# Purpose: get custom indicators by requested sort order
# Params:  0: sort order (code, group, order)
# Returns: hashref(code, group) or arrayref(order)
sub _get_custom_by {
  my $self = shift;
  my $by = shift;
  
  if (!exists $self->{'custom'}) {
    $self->load_custom_indicators();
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
