use strict;

# Package: IBEX::Dashboards
#
# Purpose: Dashboard configuration querying and manipulation
#
# Methods: new
#          get_config_file
#          get_config_option
#          get_dashboard_config
#          get_dashboard_copies
#          get_dashboard_files
#          get_dashboard_height
#          get_dashboard_max
#          get_dashboard_width
#          get_dashboards_path
#          get_dashboards_per_tab
#          get_date_range
#          get_errors
#          get_tab_config
#          get_tab_names
#          save_base_config
#          set_tab_names
#          _add_error
#          _max_tab_num
#          _read_dashboards_dir
#
# Tests: IBEX_Dashboards.t

package IBEX::Dashboards;

use IBEX::Time;
use XML::Simple;

use constant {
  # Object attribute names and other values used within this package
  CONFIG_FILE_KEY     => 'config_file',
  CONFIG_FILE_NAME    => 'dashboards.xml',
  CONFIG_KEY          => '_config',
  DASHBOARDS_KEY      => '_dashboards',
  DASHBOARDS_PATH_KEY => 'dashboards_path',
  ERROR_KEY           => '_errors',
  MONTH_KEY           => 'M',
  QUARTER_KEY         => 'Q',
  SITE_KEY            => 'site',
  WEEK_KEY            => 'W',

  # Default values to use when configuration options are not present in
  # the configuration XML file
  DEFAULT_DASHBOARD_HEIGHT   => 300,
  DEFAULT_DASHBOARD_WIDTH    => 400,
  DEFAULT_DASHBOARDS_PER_TAB => 4,
  DEFAULT_MAX_DASHBOARDS     => 24,

  # Elements listed here are stored as part of the XML (rep32 stores them in
  # the XML) but are not part of the configuration and need to remain in the
  # XML after changes are made by the user
  NON_CONFIG_ELEMENTS => {
    'date_range'        => 1,
    'dispo_type_filter' => 1,
    'sql'               => 1,
  },
};

use constant {
  # Valid options for time-based filtering of dashboards
  DATE_RANGE_OPTIONS => [
    {'value' => '7',           'text' => 'Last 7 Days'},
    {'value' => WEEK_KEY(),    'text' => 'Last Week'},
    {'value' => '30',          'text' => 'Last 30 Days'},
    {'value' => MONTH_KEY(),   'text' => 'Last Month'},
    {'value' => '90',          'text' => 'Last 90 Days'},
    {'value' => QUARTER_KEY(), 'text' => 'Last Quarter'},
  ],

  # If an invalid date range is used, fail over to this date range
  DEFAULT_DATE_RANGE => 30,
};

# Method:  new
#
# Purpose: Create a new IBEX::Dashboards object
#
# Params:  0: Input hash reference with at least the following keys:
#             - 'root' : org.root value
#             - 'site' : org.site value for current site
#
# Returns: New IBEX::Dashboards object whether or not constructor succeeded.
#          get_errors() should be checked after constructor call to see if
#          errors were encountered.
sub new {
  my $class = shift;
  my $inputs = shift;

  my $self = bless {ERROR_KEY() => []}, $class;

  if (!-d $inputs->{'root'}) {
    $self->_add_error("\$ROOT not provided to " .  __PACKAGE__ . " constructor");
  }
  if (!exists $inputs->{SITE_KEY()}) {
    $self->_add_error("Site number not provided to " . __PACKAGE__ . " constructor");
  } else {
    $self->{SITE_KEY()} = $inputs->{SITE_KEY()};
  }

  # Dashboard configuration XML is always stored under site 1.
  $self->{CONFIG_FILE_KEY()} = join('\\', $inputs->{'root'}, 'inc', '1', CONFIG_FILE_NAME);

  # Dashboards themselves are stored in specific sites.
  $self->{DASHBOARDS_PATH_KEY()} = join('\\', $inputs->{'root'}, 'inc', $inputs->{SITE_KEY()}, 'dashboards', '');

  if (!-e $self->{CONFIG_FILE_KEY()}) {
    $self->_add_error("Dashboard configuration XML is missing. Please contact ED PulseCheck support for help.");
  } else {
    eval {
      $self->{CONFIG_KEY()} = XMLin($self->{CONFIG_FILE_KEY()},
        'ForceArray' => 1,
        'KeyAttr'    => ['chart'],
        'ValueAttr'  => ['name'],
      );
    };
    if ($@) {
      $self->_add_error("Dashboard configuration XML is invalid. Please contact ED PulseCheck support for help.");
      require IBEX::Utils;
      IBEX::Utils::dtfl($self->{CONFIG_FILE_KEY()}, "Error loading dashboard configuration XML: $@", $inputs->{'root'}, $self->{SITE_KEY()});
    }
  }

  return $self;
}

# Method:  get_config_file
#
# Purpose: Retrieve the full path to the base configuration XML file
#
# Params:  None
#
# Returns: Full path to the base configuration XML file
sub get_config_file {
  my $self = shift;

  return $self->{CONFIG_FILE_KEY()};
}

# Method:  get_config_option
#
# Purpose: Get the value for a particular base config option
#
# Params:  0+: XML tree path to desired node
#              (eg, to get to $root->{'dashboards'}->{'area'}->{'option'},
#               do get_config_option('dashboards', 'area', 'option))
#
# Returns: Configuration option value
sub get_config_option {
  my $self = shift;
  my $node = shift;

  my $cur_node = $self->{CONFIG_KEY()}->{$node};
  foreach(@_) {
    $cur_node = $cur_node->[0]->{$_};
  }

  if (ref $cur_node eq ref [] && @{$cur_node} == 1) {
    return $cur_node->[0];
  } else {
    return $cur_node;
  }
}

# Method:  get_dashboard_config
#
# Purpose: Retrieve a hash reference representing the configuration XML for
#          the provided dashboard.
#
# Params:  0: Path to dashboard XML file. Attempts to use provided file, then
#             prepends dashboards path to file if first attempt fails. If
#             second attempt fails, an empty configuration is returned.
#          1: Alternate format flag. If provided, sets some additional parsing
#             options for XML::Simple that affect the structure of the
#             resulting hash.
#
# Returns: Configuration XML for dashboard
sub get_dashboard_config {
  my $self = shift;
  my $file = shift;
  my $use_alt_format = shift;

  my $config = {};

  # May need to prepend path to provided file
  my $usefile = (-f $file) ? $file :
    (-f $self->{DASHBOARDS_PATH_KEY()} . $file) ? $self->{DASHBOARDS_PATH_KEY()} . $file :
    undef;

  if ($usefile) {
    eval {
      if ($use_alt_format) {
        $config = XMLin($usefile,
          'ForceArray' => [keys %{NON_CONFIG_ELEMENTS()}],
          'GroupTags'  => {'columns' => 'column'},
        );
      } else {
        $config = XMLin($usefile);
      }
    };
  }

  return $config;
}

# Method:  get_dashboard_copies
#
# Purpose: Retrieve a reference to a hash of copied dashboard information
#
# Params:  None
#
# Returns: Reference to a hash of dashboard copies, where the keys are
#          dashboard files, and the values are hash references where the
#          keys are the numbers used by the copies
sub get_dashboard_copies {
  my $self = shift;

  $self->_read_dashboards_dir();

  return $self->{DASHBOARDS_KEY()}->{'copies'};
}

# Method:  get_dashboard_files
#
# Purpose: Retrieve a reference to an array of dashboards present in the
#          filesystem.
#
# Params:  0: Optional flag to include inactive dashboards in the results
#
# Returns: A reference to an array of dashboard files
sub get_dashboard_files {
  my $self = shift;
  my $include_inactive = shift;

  $self->_read_dashboards_dir();

  return ($include_inactive) ?
    [@{$self->{DASHBOARDS_KEY()}->{'active'}},
     @{$self->{DASHBOARDS_KEY()}->{'inactive'}}] : $self->{DASHBOARDS_KEY()}->{'active'};
}

# Method:  get_dashboard_height
#
# Purpose: Retrieve the configured height for dashboards
#
# Params:  None
#
# Returns: The height (in pixels) to use for dashboards.
sub get_dashboard_height {
  my $self = shift;

  my $height = $self->get_tab_config('dashboard_height');
  $height =~ tr/0-9//dc;
  $height = DEFAULT_DASHBOARD_HEIGHT unless $height;

  return $height;
}

# Method:  get_dashboard_max
#
# Purpose: Retrieve the configured maximum number of dashboards allowed
#
# Params:  None
#
# Returns: The maximum number of dashboards that can be stored in the system
sub get_dashboard_max {
  my $self = shift;

  return $self->get_tab_config('max_dashboards') ||
         DEFAULT_MAX_DASHBOARDS;
}

# Method:  get_dashboard_width
#
# Purpose: Retrieve the configured width for dashboards
#
# Params:  None
#
# Returns: The width (in pixels) to use for dashboards.
sub get_dashboard_width {
  my $self = shift;

  my $width = $self->get_tab_config('dashboard_width');
  $width =~ tr/0-9//dc;
  $width = DEFAULT_DASHBOARD_WIDTH unless $width;

  return $width;
}

# Method:  get_dashboards_path
#
# Purpose: Retrieve the full path to the location of dashboards in the
#          filesystem
#
# Params:  None
#
# Returns: Full path to the location of dashboards in the filesystem
sub get_dashboards_path {
  my $self = shift;

  return $self->{DASHBOARDS_PATH_KEY()};
}

# Method:  get_dashboards_per_tab
#
# Purpose: Retrieve the configured number of dashboards per tab
#
# Params:  None
#
# Returns: The maximum number of dashboards that can be displayed on 1 tab
sub get_dashboards_per_tab {
  my $self = shift;

  return $self->get_tab_config('dashboards_per_tab') ||
         DEFAULT_DASHBOARDS_PER_TAB;
}


# Method:  get_date_range
#
# Purpose: Retrieve the configured number of dashboards per tab
#
# Params:  None
#
# Returns: The maximum number of dashboards that can be displayed on 1 tab
sub get_date_range {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  my $date_range_specifier = shift;
  my $thru_date            = shift;

  unless (grep { $_->{'value'} eq $date_range_specifier } @{DATE_RANGE_OPTIONS()}) {
    $date_range_specifier = DEFAULT_DATE_RANGE;
  }
  $thru_date = IBEX::Time::timestamp() unless $thru_date;
  
  if ($date_range_specifier eq WEEK_KEY) {
    return IBEX::Time::last_week_range($thru_date);
  } elsif ($date_range_specifier eq MONTH_KEY) {
    return IBEX::Time::last_month_range($thru_date);
  } elsif ($date_range_specifier eq QUARTER_KEY) {
    return IBEX::Time::last_quarter_range($thru_date);
  } else {
    return (IBEX::Time::subtract_days($date_range_specifier, $thru_date), $thru_date);
  }
}

# Method:  get_errors
#
# Purpose: Retrieve the list of errors encountered by the object
#
# Params:  None
#
# Returns: An array of error messages
sub get_errors {
  my $self = shift;

  return @{$self->{ERROR_KEY()}};
}

# Method:  get_tab_config
#
# Purpose: Retrieve a particular tab setting
#
# Params:  0+: Optional tab child node names
#
# Returns: Tab-related configuration option from base configuration XML
sub get_tab_config {
  my $self = shift;
  my $config_option = shift;

  return $self->get_config_option('tabs', $config_option);
}

# Method:  get_tab_names
#
# Purpose: Retrieve the dashboard tab names for the current site
#
# Params:  None
#
# Returns: A reference to a list of tab names for the current site. This
#          routine will always reference a list with a size equal to the
#          maximum number of dashboard tabs available for the site.
sub get_tab_names {
  my $self = shift;

  # Tab names may or may not be defined. Store the defined ones here. A
  # tab name is defined if it has a name and its site is either the current
  # site or the site was not specified (which means it applies to all sites)
  my %defined_names;
  my $tab_config = $self->get_tab_config('tab');
  if (ref $tab_config eq ref []) {
    foreach (@{$self->get_tab_config('tab')}) {
      if (($_->{SITE_KEY()} == $self->{SITE_KEY()} || $_->{SITE_KEY()} !~ /^\d+$/) && ($_->{'name'} =~ /\S/)) {
        $defined_names{$_->{'num'}} = $_->{'name'};
      }
    }
  }

  # Go through the number of possible tabs and add the names to the return list
  my @tab_names;
  my $max_tab = $self->_max_tab_num();
  foreach my $tab_num (1 .. $max_tab) {
    my $tab_name = '';
    if ($defined_names{$tab_num} =~ /\S/) {
      $tab_name = $defined_names{$tab_num};
    } else {
      $tab_name = $self->get_tab_config('dashboard_tab_name_prefix') . $tab_num;
    }
    push(@tab_names, $tab_name);
  }

  return \@tab_names;
}

# Method:  save_base_config
#
# Purpose: Save the modified base configuration XML
#
# Params:  None
#
# Returns: 1 on success, 0 on failure. Failure will add errors to object that
#          can be retrieved by the calling program.
sub save_base_config {
  my $self = shift;

  eval {
    my $xml = XMLout($self->{CONFIG_KEY()},
      'KeepRoot'      => 1,
      'RootName'      => 'dashboard_config',
      'SuppressEmpty' => 1,
    );

    require 'lib34.ibx';
    open my $xml_file, '>', $self->{CONFIG_FILE_KEY()};
    IBEX::CHART::file_lock(\*$xml_file, 1);
    print $xml_file $xml;
    close $xml_file;
  };

  if ($@) {
    $self->_add_error($@);
    return 0;
  } else {
    return 1;
  }
}

# Method:  set_tab_names
#
# Purpose: Set the tab names for a particular site
#
# Params:  0: Reference to an array containing hash references of tab
#             information. Each hash reference should have the following
#             keys:
#             - 'num'  : Tab number (starts at 1)
#             - 'site' : Site number that tab applies to (or empty if tab
#                        should apply to all sites)
#             - 'name' : Tab name
#
# Returns: A scalar representing the number of tab names added/changed
sub set_tab_names {
  my $self = shift;
  my $tab_data = shift;

  my $max_tab = $self->_max_tab_num();
  my $changed;

  foreach my $tab (@{$tab_data}) {
    next if $tab->{'num'} > $max_tab;
    my $matched_tab = (grep { $_->{SITE_KEY()} == $tab->{SITE_KEY()} && $_->{'num'} == $tab->{'num'} } @{$self->{CONFIG_KEY()}->{'tabs'}->[0]->{'tab'}})[0];
    if ($matched_tab) {
      next if ($matched_tab->{'name'} eq $tab->{'name'});
      $matched_tab->{'name'} = $tab->{'name'};
    } else {
      push(@{$self->{CONFIG_KEY()}->{'tabs'}->[0]->{'tab'}}, $tab);
    }
    $changed++;
  }

  return $changed;
}

# Method:  _add_error
#
# Purpose: Add an error to the list of errors stored for the object
#
# Params:  0: Error message
#
# Returns: None
sub _add_error {
  my ($self, $error_message) = @_;

  push(@{$self->{ERROR_KEY()}}, $error_message);

  return;
}

# Method:  _max_tab_num
#
# Purpose: Retrieve the maximum number of tabs allowed, based on configuration
#          of maximum number of dashboards and the number of dashboards per tab
#
# Params:  None
#
# Returns: Scalar maximum number of tabs
sub _max_tab_num {
  my $self = shift;

  my $max_dashboards = $self->get_dashboard_max();
  my $dashboards_per_tab = $self->get_dashboards_per_tab();

  return int(($max_dashboards/$dashboards_per_tab) + .5);
}

# Method:  _read_dashboards_dir
#
# Purpose: Read the dashboards directory for the current site, storing the
#          active, inactive, and copied dashboards for later use.
#
#          Note that the directory is only read once per object.
#
# Params:  None
#
# Returns: None. Sets the following internal attributes that are used by other
#          routines:
#          - DASHBOARDS_KEY->'active'
#          - DASHBOARDS_KEY->'inactive'
#          - DASHBOARDS_KEY->'copies'
sub _read_dashboards_dir {
  my $self = shift;

  unless($self->{DASHBOARDS_KEY()}) {
    my ($dashboards_path, @active_dashboards, @inactive_dashboards, %dashboard_copies);

    opendir($dashboards_path, $self->{DASHBOARDS_PATH_KEY()});
    foreach (readdir($dashboards_path)) {
      if (/\.xml$/) {
        push(@active_dashboards, $_);
      } elsif (/\.xml\.inactive$/) {
        push(@inactive_dashboards, $_);
      } else {
        next;
      }

      my $dashboard_key = $_;
      $dashboard_key =~ s/(?:~\d+)?\.xml(?:\.inactive)?$//;
      my $num = '001';
      if (/~(\d+)\./) {
        $num = $1;
      }
      $dashboard_copies{$dashboard_key}->{$num} = 1;
    }

    $self->{DASHBOARDS_KEY()} = {
      'active'   => \@active_dashboards,
      'inactive' => \@inactive_dashboards,
      'copies'   => \%dashboard_copies,
    };

    close $dashboards_path;
  }

  return;
}

1;