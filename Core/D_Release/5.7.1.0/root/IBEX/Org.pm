use strict;

# Package: IBEX::Org
#
# Purpose: Object to retrieve ORG row settings
#
# Methods: new
#          get_all_fields
#          get_field
#          get_org_option (deprecated)
#          get_print_setting (deprecated)
#          get_setting
#          org_options
#          print_settings
#          site
#          settings
#          preferences
#          _idb
#          _init
#
# Tests:   t/IBEX_Org.t

package IBEX::Org;

use IBEX::DB;
use IBEX::AUTH;
use IBEX::CodeShare;
use IBEX::OrgOptions;
use IBEX::Settings::Site;
use IBEX::SitePreferences;
use IBEX::Print_settings;

use constant {
    MAIL_OFF => 'N',
};

# Method:  new
# Purpose: Create an org object
# Params:  0: hashref of table row or site number (optional)
#              defaults to $IBEX::AUTH::USER_SITE or an empty object
#          1: hashref of setting info (optional)
# Returns: self
sub new {
    my $class = shift;
    my $data = ref $_[0] eq ref {} ? shift : '';
    my $site = shift || $IBEX::AUTH::USER_SITE;

    my $self = bless {}, $class;
    $self->site($site) if $site;
    $self->_init($data);
    return $self;
}

sub code_share {
  my $self = shift;

  if (!exists $self->{'_params'}->{'code_share'}) {
    $self->{'_params'}->{'code_share'} = IBEX::CodeShare->new($self->_idb(), $self->site());
  }
  return $self->{'_params'}->{'code_share'};
}

# Method:  get_all_fields
# Purpose: Return a hashref of all fields
# Params:  none
# Returns: org hashref
sub get_all_fields {
    my $self = shift;
    return $self->{'_field'};
}

# Method:  get_field
# Purpose: Retrieve the field requested
# Params:  0: field name to retrieve
# Returns: field requested
sub get_field {
    my $self = shift;
    my $field = shift;
    return $self->{'_field'}->{$field};
}

# Method:  get_setting
# Purpose: Retrieve the setting requested
# Params:  0: field name to retrieve
# Returns: field requested
sub get_setting {
  my $self = shift;
  my $setting = shift;

  return $self->settings()->get($setting);
}

# Method:  get_org_option
# Purpose: Retrieve org option (deprecated, use $org->org_options->get_option())
# Params:  0: index of option
# Returns: option requested
sub get_org_option {
    my $self = shift;
    my $index = shift;
    
    return if $index !~ /^\d+$/;
    return $self->org_options->get_option($index);
}

# Method:  get_print_setting
# Purpose: Retrieve print setting (deprecated, use $org->print_settings->get_print_setting())
# Params:  0: index of option
# Returns: option requested
sub get_print_setting {
    my $self = shift;
    my $index = shift;

    return if $index !~ /^\d+$/;
    return $self->print_settings->get_print_setting($index);
}

# Method:  org_options
# Purpose: Retrieve an OrgOptions object based on org->opts
# Params:  0: flag to get IBEX::OrgOptions::Admin
# Returns: OrgOptions object
sub org_options {
  my $self = shift;
  my $get_admin = shift;

  my $org_options = $self->{'_params'}->{'org_options'};
  if (!$org_options) {
    $org_options = IBEX::OrgOptions->new($self->get_field('opts'));
    $self->{'_params'}->{'org_options'} = $org_options;
  }
  if ($get_admin && !$org_options->isa('IBEX::OrgOptions::Admin')) {
    require IBEX::OrgOptions::Admin;
    $org_options = IBEX::OrgOptions::Admin->new($org_options);
    $self->{'_params'}->{'org_options'} = $org_options;
  }
  return $org_options;
}

# Method:  print_settings
# Purpose: Retrieve a Print_settings object based on org->prtset
# Params:  none
# Returns: Print_settings object
sub print_settings {
    my $self = shift;

    if (!ref $self->{'_params'}->{'IBEX::Print_settings'}) {
        $self->{'_params'}->{'IBEX::Print_settings'} = IBEX::Print_settings->new($self->get_field('prtset'));
    }
    return $self->{'_params'}->{'IBEX::Print_settings'};
}

# Method:  site
# Purpose: Set and get the site number
# Params:  0: site number (optional)
# Returns: site number
sub site {
    my $self = shift;
    my $site = shift;

    if ($site =~ /^\d+$/) {
        $self->{'site'} = $site;
    }
    return $self->{'site'};
}

# Method:  preferences
# Purpose: get IBEX::SitePreferences object
# Params:  none
# Returns: IBEX::SitePreferences object
sub preferences {
  my $self = shift;

  if (!exists $self->{'_params'}->{'preferences'}) {
    $self->{'_params'}->{'preferences'} = IBEX::SitePreferences->new($self->_idb(),$self->site());
  }
  return $self->{'_params'}->{'preferences'};
}

# Method:  settings
# Purpose: get IBEX::Settings::Site object
# Params:  none
# Returns: IBEX::Settings::Site object
sub settings {
  my $self = shift;

  if (!exists $self->{'_params'}->{'settings'}) {
    $self->{'_params'}->{'settings'} = IBEX::Settings::Site->new({
      'site' => $self->site(),
      'db' => $self->_idb(),
    });
  }
  return $self->{'_params'}->{'settings'};
}

# Method:  _idb
# Purpose: get IBEX::DB object
# Params:  none
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;

  if (!exists $self->{'_idb'}) {
    $self->{'_idb'} = IBEX::DB->allocate();
  }
  return $self->{'_idb'};
}


# Method:  _init
# Purpose: Set the fields given or retrieve from the DB
# Params:  0: hashref of org row (optional)
# Returns: none
sub _init {
    my $self = shift;
    my $data = shift;

    if ($data || $self->site) {
        if ( ref $data ne ref {} || ($IBEX::AUTH::USER && !exists $data->{'gotmail'}) ) {
            $data = $self->_idb()->select_row('SELECT * FROM org WHERE site=?', $self->site);
            die "Site is invalid or missing.\n" if !$data->{'site'};
        }
        
        if (exists $data->{'site'}) {
        		$self->site($data->{'site'});
        }
        else {
        		$data->{'site'} = $self->site;
        }
        $self->{'_field'} = $data;
    }
    return;
}

1;
