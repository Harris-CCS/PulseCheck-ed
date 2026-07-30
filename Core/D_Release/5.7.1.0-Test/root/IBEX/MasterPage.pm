use strict;

# Package: IBEX::MasterPage
#
# Purpose: MasterPage parent object for default parameter methods and "expander" methods
#
# Overview: - A MasterPage object will begin with minimal packages loaded and limited functionality.
#               This will try to isolate fatal errors and decrease load times.
#               The object will "extend" itself based on the need of the page.
#               The extending will happen based on the EXTEND constant.
#           - IBEX::MasterPage::Constants contains constants shared across all IBEX::MasterPage::* classes;
#           - IBEX::MasterPage is the parent class for the following IBEX::MasterPage::* classes:
#                 Base => Site => User => Patient
#               Each class inherits from the previous class.
#           - IBEX::MasterPage::Expander is the parent class for the following IBEX::MasterPage::* classes:
#                 CCOW
#               These classes will dynamically inherit from the current object's class.
#
# Methods: new
#          AUTOLOAD
#          DESTROY
#          body_class
#          body_content
#          body_top
#          bottom
#          calendar
#          called
#          ccow
#          doctype
#          editchecks
#          execute_js
#          file_loader
#          focus
#          header_content
#          javascript
#          keep_focus
#          namespace
#          no_cache
#          no_fixed_header
#          no_html_header
#          no_pulsecheck_header
#          no_header_iframe
#          no_resize
#          no_toolbar
#          onload
#          onload_functions
#          onselectstart
#          page_in_list
#          patbar_params
#          refresh
#          renew
#          screen_name
#          scroll
#          set_all_params
#          style_num
#          stylesheets
#          templates
#          unload
#          unload_functions
#          use_ccow
#          _contract
#          _extend
#          _get_param
#          _init
#          _set_default
#          _set_inputs
#          _set_param
#
# Methods that can die:
#          AUTOLOAD (function does not exist)
#          _extend  (include package does not compile)
#
# Test: IBEX_MasterPage.t

package IBEX::MasterPage;

use IBEX::die_handler;
use IBEX::MasterPage::Constants qw(:all);
use JSON;

use vars qw($AUTOLOAD);

# Mapping to find the class to extend
use constant EXTEND => {
    'idb'  => 'IBEX::MasterPage::Base',
    'page' => 'IBEX::MasterPage::Base',
    'site' => 'IBEX::MasterPage::Site',
    'org'  => 'IBEX::MasterPage::Site',
    'user' => 'IBEX::MasterPage::User',
    'drs'  => 'IBEX::MasterPage::User',
    'ibex' => 'IBEX::MasterPage::Patient',
    'pat'  => 'IBEX::MasterPage::Patient',
    'ccow' => 'IBEX::MasterPage::CCOW',
};

# Method:  new
# Purpose: Create a new MasterPage object
# Params:  0: input hash or hashref (keys from above INPUTS constant)
# Returns: self
sub new {
    my $class = shift;
    my $inputs = (ref $_[0] eq ref {}) ? shift : {@_};

    my $self = bless {}, $class;

    $self->_contract();
    $self->_init();
    $self->_set_inputs($inputs);

    return $self;
}

# Method:  AUTOLOAD
# Purpose: Call _extend if parameters are input
# Params:  forwarded to called method
# Returns: returned from called method
sub AUTOLOAD {
  my $self = shift;
  my @params = @_;

  if (!$params[0] || (ref $params[0] eq ref {} && !keys %{$params[0]})) {
    return;
  }

  my $method = $AUTOLOAD;
  $method =~ s/.*:://;

  if (!$self->_extend($method)) {
    die 'Object method "'.$AUTOLOAD.'" does not exist.'."\n";
  }
  return $self->$method(@params);
}

# Method:  DESTROY
# Purpose: Destructor is needed because of AUTOLOAD
# Params:  none
# returns: none
sub DESTROY {}

# Method:  body_class
# Purpose: Set and get body class for bgcolor
# Params:  0: class name
# Returns: class name
sub body_class {
    my $self = shift;
    my $class = shift;

    if ($class) {
        $self->_set_param('body_class', $class);
    }
    return $self->_get_param('body_class');
}

# Method:  body_content
# Purpose: Set and get body content
# Params:  0+: array or arrayref of html or RenderObject::Elements
# Returns: list
sub body_content {
    my $self = shift;
    my @content = ref $_[0] eq ref [] ? @{$_[0]} : @_;

    if (@content) {
        $self->_set_param('body_content', \@content);
    }
    return $self->_get_param('body_content');
}

# Method:  body_top
# Purpose: Set and get content that should be at the top of the body
# Params:  0+: array or arrayref of html or RenderObject::Elements
# Returns: list
sub body_top {
    my $self = shift;
    my @content = ref $_[0] eq ref [] ? @{$_[0]} : @_;

    if (@content) {
        $self->_set_param('body_top', \@content);
    }
    return $self->_get_param('body_top');
}

# Method:  bottom
# Purpose: Set and get closing html tags
# Params:  0+: array or arrayref of html to add to the bottom
# Returns: array of html to add to the bottom of html
sub bottom {
    my $self = shift;
    my $bottom = ref $_[0] eq ref [] ? $_[0] : \@_;

    if (@{$bottom}) {
        $self->_set_param('bottom', $bottom);
    }
    return $self->_get_param('bottom');
}

# Method:  calendar
# Purpose: Set and get flag to include calendar widget
# Params:  0: boolean
# Returns: boolean
sub calendar {
    my $self = shift;
    my $include = shift;

    if ($include) {
        $self->_set_param('calendar', 1);
    }
    return $self->_get_param('calendar');
}

# Method:  called
# Purpose: Set and get parameter to indicate get_display was called
# Params:  0: boolean
# Returns: boolean
sub called {
    my $self = shift;
    my $called = shift;

    if ($called) {
        $self->_set_param('called', 1);
    }
    return $self->_get_param('called');
}

# Method:  ccow
# Purpose: Extends the object if use_ccow returns true
# Params:  none
# Returns: boolean
sub ccow {
    my $self = shift;
    if ($self->use_ccow) {
        $self->_extend('ccow');
        return 1;
    }
    return;
}

# Method:  current_patient
# Purpose: Set and get the values for the currentPatient javascript hash
# Params:  0: a hashref of data for the currentPatient hash, with the values going to $pat->get_field
# Returns: the javascript hash with the data for displaying in currentPatient
sub current_patient {
  my $self = shift;
  my $data_mapping = shift;

  if ($data_mapping) {
    $self->_set_param('current_patient', $data_mapping);
  }

  return $self->_get_param('current_patient');
}

# Method:  file_loader
# Purpose: Creates a javascript string to load JS or CSS file
# Params:  0: CSS or JS filename
#          1: true if JS needs to be loaded instantly
# Returns: js string
sub file_loader {
    my $self = shift;
    my $file = shift;
    my $load = shift;

    my $method = $file =~ /\.css$/i ? 'loadCSS':
                 $load              ? 'loadJS':
                                      'queueJS';

    return qq/$method("$file");\n/;
}

# Method:  focus
# Purpose: Set javascript for focus
# Params:  0: id of html element to set focus
# Returns: none
sub focus {
    my $self = shift;
    my $focus = shift;

    if ($focus) {
        $self->_set_param('focus', qq/sf('$focus');/);
    }
    return;
}

# Method:  doctype
# Purpose: Set and get flag for HTML doctype
# Params:  0: HTML doctype declaration (should be a constant)
# Returns: string of HTML doctype declaration
sub doctype {
    my $self = shift;
    my $doctype = shift;

    if ($doctype) {
        $self->_set_param('doctype', $doctype);
    }

    return $self->_get_param('doctype');
}

# Method:  editchecks
# Purpose: Set and get messages for editcheck screen
# Params:  0: array or arrayref of messages
# Returns: list of messages
sub editchecks {
  my $self = shift;
  my @editchecks = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  if (@editchecks) {
    $self->_set_param('editchecks', \@editchecks);

    ## remove any onload functions to avoid possible javascript errors
    $self->_set_default('onload');
  }
  return $self->_get_param('editchecks');
}

# Method:  execute_js
# Purpose: Set and get javascript code to execute
# Params:  0+: An array of javascript code
# Returns: list of js functions
sub execute_js {
    my $self = shift;

    if (my @js_to_execute = @_) {
      $self->_set_param('execute_js', \@js_to_execute);
    }

    return $self->_get_param('execute_js');
}

# Method:  header_content
# Purpose: Set and get fixed_header (Set will override the fixed_header)
# Params:  0+: array or arrayref of html or RenderObject::Elements
# Returns: list
sub header_content {
    my $self = shift;
    my @content = ref $_[0] eq ref [] ? @{$_[0]} : @_;

    if (@content) {
        $self->_set_param('header_content', \@content);
    }
    return $self->_get_param('header_content');
}

# Method:  javascript
# Purpose: Set and get javascript files to load or queue
# Params:  0: hashref (random order) (keys = filename, values = 'load' or 'queue')
#              or
#             array or arrayref (containing hashrefs or filenames)
# Returns: array (files or load hashrefs)
sub javascript {
    my $self = shift;
    my @files = ref $_[0] eq ref [] ? @{$_[0]} :
                ref $_[0] eq ref {} ? ($_[0]) :
                                      @_;

    if (@files) {
        $self->_set_param('javascript', \@files);
    }
    return $self->_get_param('javascript');
}

# Method:  keep_focus
# Purpose: Set and get javascript to keep window on top
# Params:  0: boolean
# Returns: javascript function
sub keep_focus {
    my $self = shift;
    my $keep = shift;

    if ($keep) {
        $self->_set_param('keep_focus', qq/setTimeout('self.focus()',750);/);
    }
    return $self->_get_param('keep_focus');
}


# Method:  mvvm
# Purpose: For now, set the globalb bootstrappedData variable for use in an mvvm-ish program
# Params:  0 - Hashref of optional bootstrapped data
# Returns: none
sub mvvm {
    my $self = shift;
    my $bootstrappedData = shift;

    $self->onload('Date.shortDateFormat=\''.$self->drs->get_field('short_date_fmt').'\'');
    $self->onload('Date.longDateFormat=\''.$self->drs->get_field('long_date_fmt').'\'');

    if (defined $bootstrappedData && ref $bootstrappedData eq 'HASH') {
        $self->execute_js('var bootstrappedData = ' . to_json($bootstrappedData));
    }

    return;
}

# Method:  namespace
# Purpose: Set and get the html namespace;
# Params:  0: namespace
# Returns: namespace
sub namespace {
    my $self = shift;
    my $ns = shift;

    if ($ns =~ /\S/) {
        $self->_set_param('namespace', $ns);
    }
    return $self->_get_param('namespace');
}

# Method:  no_cache
# Purpose: Set and get flag to not allow caching
# Params:  0: boolean
# Returns: boolean
sub no_cache {
    my $self = shift;
    my $no_cache = shift;

    if ($no_cache) {
        $self->_set_param('cache', 0);
    }
    return !$self->_get_param('cache');
}

# Method:  no_fixed_header
# Purpose: Turn on javascript to run at body onload
# Params:  0: boolean
# Returns: javascript if set
sub no_fixed_header {
    my $self = shift;
    my $suppress = shift;

    if ($suppress) {
        $self->_set_param('fixed_header', 'fixedHeader();');
    }
    return $self->_get_param('fixed_header');
}

# Method:  no_html_header
# Purpose: Set and get setting to turn off http/html header
# Params:  0: boolean
# Returns: boolean
sub no_html_header {
    my $self = shift;
    my $off = shift;

    if ($off) {
        $self->_set_param('html_header', 0);
    }
    return !$self->_get_param('html_header');
}

# Method:  no_pulsecheck_header
# Purpose: Set and get setting to turn off pulsecheck header
# Params:  0: boolean
# Returns: boolean
sub no_pulsecheck_header {
  my $self = shift;
  my $off = shift;

  if ($off) {
    $self->_set_param('pulsecheck_header', 0);
  }
  return !$self->_get_param('pulsecheck_header');
}

# Method:  no_header_iframe
# Purpose: Set and get setting to suppress iframe creation on header
# Params:  0: boolean
# Returns: boolean
sub no_header_iframe {
  my $self = shift;
  my $off = shift;

  if ($off) {
    $self->_set_param('header_iframe', 0);
  }
  return !$self->_get_param('header_iframe');
}

# Method:  no_resize
# Purpose: Turn off resize frame
# Params:  0: boolean
# Returns: none
sub no_resize {
    my $self = shift;
    my $off = shift;

    if ($off) {
        $self->_set_param('resize', '');
    }
    return;
}

# Method:  no_toolbar
# Purpose: Set and get setting to turn off toolbar
# Params:  0: boolean
# Returns: boolean
sub no_toolbar {
  my $self = shift;
  my $off = shift;

  if ($off) {
    $self->_set_param('toolbar', '');
  }
  return !$self->_get_param('toolbar');
}

# Method:  onload
# Purpose: Set body.onload functions
# Params:  0: array or arrayref of javascript commands
# Returns: none
sub onload {
    my $self = shift;
    my @func = ref $_[0] eq ref [] ? @{$_[0]} : @_;

    if (@func) {
        $self->_set_param('onload', \@func);
    }

    return;
}

# Method:  onload_functions
# Purpose: Get onload functions
# Params:  none
# Returns: list of js functions
sub onload_functions {
    my $self = shift;
    my @list = $self->_get_param('onload');
    foreach my $action (@{ONLOAD_PARAMS()}) {
        if (my $js = $self->_get_param($action)) {
            push @list, $js;
        }
    }
    return @list;
}

# Method:  onselectstart
# Purpose: Get and set onselectstart body event
# Params:  0+: array or arrayref of js
# Returns: js string
sub onselectstart {
  my $self = shift;
  my @func = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  if (@func) {
    $self->_set_param('onselectstart', \@func);
  }
  my @list = $self->_get_param('onselectstart');
  return join ';', @list;
}

# Method:  page_in_list
# Purpose: Check if the current page is in the list specified
# Params:  0: array or arrayref of files
# Returns: boolean
sub page_in_list {
    my $self = shift;
    my @list = ref $_[0] eq ref [] ? @{$_[0]} : @_;
    return grep { $self->page eq $_ } @list;
}

# Method:  patbar_params
# Purpose: Set and get parameters for patient header bar
# Params:  0: Hashref of patient header bar (look at IBEX::Patient)
# Returns: hashref patient header bar parameters
sub patbar_params {
    my $self = shift;
    my $params = shift;

    if (ref $params eq ref {}) {
        $self->_set_param('patbar_params', $params);
    }
    return $self->_get_param('patbar_params');
}

# Method:  refresh
# Purpose: Set and get parameters for auto-refreshing page
# Params:  0: hashref (required for auto-refreshing page)
#               page  => page to refresh
#               query => query string
# Returns: hashref refresh parameters
sub refresh {
    my $self = shift;
    my $params = shift;

    if (ref $params eq ref {}) {
        $self->_set_param('refresh',$params);
    }
    return $self->_get_param('refresh');
}

# Method:  renew
# Purpose: Clean up object to be like new
# Params:  0: input hash or hashref (keys from INPUTS constant)
# Returns: none
sub renew {
    my $self = shift;
    my $inputs = (ref $_[0] eq ref {}) ? shift : {@_};

    bless $self, __PACKAGE__;
    $self->_contract();
    $self->_init();
    foreach my $input (@{INPUTS()}) {
        delete $self->{$input};
    }
    $self->_set_inputs($inputs);
    return;
}

# Method:  screen_name
# Purpose: Set and get the screen name (defaults to lookup IBEX::PROGRAMS)
# Params:  0: screen name (optional)
# Returns: screen name
sub screen_name {
    my $self = shift;
    my $title = shift;

    if ($title =~ /\S/) {
        $self->_set_param('screen_name', $title);
    }

    $title = $self->_get_param('screen_name');

    if ($title !~ /\S/) {
        require 'lib24.ibx';
        my %progs = IBEX::PROGRAMS::progs();
        $title = $progs{$self->page} || $self->page;
    }

    return $title;
}

# Method:  scroll
# Purpose: Set auto scrolling javascript
# Params:  0: boolean
# Returns: none
sub scroll {
    my $self = shift;
    my $scroll = shift;

    if ($scroll) {
        $scroll =~ tr/0-9//dc;
        $self->_set_param('scroll', qq/time_scroll($scroll);/);
    }
    return;
}

# Method:  single_page_app
# Purpose: Enable single page app for this page (pull in require, backbone, handlebars stack)
# Params:  0 - App details (A hash ref for 1 app, or array ref of hash refs for multiple apps)
#                           formatted as ->  { moduleName: string, element: string } per app where element is optional
#          1 - Hashref of optional bootstrapped data
# Returns: none
sub single_page_app {
    my $self = shift;
    my $apps = shift;
    my $bootstrappedData = shift;

    $self->onload('Date.shortDateFormat=\''.$self->drs->get_field('short_date_fmt').'\'');
    $self->onload('Date.longDateFormat=\''.$self->drs->get_field('long_date_fmt').'\'');

    my $app_details;
    # Multiple apps on one page
    if (ref $apps eq 'ARRAY') {
        my @multiple_apps;
        for my $app (@{$apps}) {
            push @multiple_apps, {
                'enabled' => 1,
                'modules' => {
                    'moduleName' => $app->{'moduleName'},
                    'element' => exists $app->{'element'} ? $app->{'element'} : 'main-content'
                }

            };
        }

        $app_details = \@multiple_apps;
    } else {
        # Single app on one page
        $app_details = {
            'enabled' => 1,
            'modules' => {
                'moduleName' => $apps->{'moduleName'},
                'element' => exists $apps->{'element'} ? $apps->{'element'} : 'main-content'
            }
        };
    }

    $self->execute_js('var singlePageApp = ' . to_json($app_details));

    if (defined $bootstrappedData && ref $bootstrappedData eq 'HASH') {
        $self->add_bootstrapped_data($bootstrappedData);
    }
    return;
}

sub add_bootstrapped_data {
    my $self = shift;
    my $data = shift;

    $self->execute_js('var bootstrappedData = ' . to_json($data));
    return;
}

# Method:  set_all_params
# Purpose: Process the parameters
# Params:  0: hash or hashref of parameters
# Returns: none
sub set_all_params {
    my $self = shift;
    my $params = ref $_[0] eq ref {} ? shift : {@_};

    foreach my $param (keys %{PARAMS()}) {
        my $field = PARAMS()->{$param}->{'field'} || $param;
        if (exists $params->{$field}) {
            $self->$field($params->{$field});
        }
    }
    return;
}

# Method:  style_num
# Purpose: Get the default stylesheet number
# Params:  none
# Returns: stylesheet number
sub style_num {
    return DEFAULT_STYLESHEET();
}

# Method:  stylesheets
# Purpose: Get the css files to use
# Params:  0+: an array or arrayref of css files
# Returns: css filename array ref
sub stylesheets {
    my $self = shift;
    my @stylesheets = ref $_[0] eq ref [] ? @{$_[0]} : @_;

    if (@stylesheets) {
        $self->_set_param('stylesheets', \@stylesheets);
    }

    @stylesheets = $self->_get_param('stylesheets');
    unshift @stylesheets, 'stylesheet/master.css', 'display'.sprintf('%02d', $self->style_num).'.css';

    return @stylesheets,
}

# Method:  templates
# Purpose: Load inline templates used by javascript
# Params:  0+: an array or arrayref of template files
# Returns: template filename array
sub templates {
  my $self = shift;
  my $templates = ref $_[0] eq ref [] ? shift : \@_;

  if (@{$templates}) {
    $self->_set_param('templates', $templates);
  }

  return $self->_get_param('templates');
}

# Method:  unload
# Purpose: Set and get body.onbeforeunload functions
# Params:  0: array or arrayref of javascript commands
# Returns: String of javascript commands
sub unload {
    my $self = shift;
    my @func = ref $_[0] eq ref [] ? @{$_[0]} : @_;

    if (@func) {
        $self->_set_param('unload', \@func);
    }
    my @list = $self->unload_functions();
    return join ';', @list;
}

# Method:  unload_functions
# Purpose: Get onbeforeunload functions
# Params:  none
# Returns: list of js functions
sub unload_functions {
    my $self = shift;
    return $self->_get_param('unload');
}

# Method:  use_ccow
# Purpose: Method stub for ccow settings
# Params:  none
# Returns: none
sub use_ccow {
    return;
}

# Method:  _contract
# Purpose: Revert extended classes
# Params:  0+: Package names to revert
# Returns: none
sub _contract {
    my $self = shift;
    my @classes = @_;

    if (!@classes) {
        my %seen;
        @classes = grep {!$seen{$_}++} values %{EXTEND()};
    }
    foreach my $class (@classes) {
        no strict 'refs';
        if ( %{$class.'::'} && $class->can('contract')) {
            $class->contract();
        }
    }
    return;
}

# Method:  _extend
# Purpose: Extend object based on EXTEND constant
# Params:  0: method called
# Returns: true if method can be called
sub _extend {
    my $self = shift;
    my $called = shift;

    if (exists EXTEND()->{$called}) {
        my $class = EXTEND()->{$called};

        my $path = $class.'.pm';
        $path =~ s/::/\//g;
        require $path;

        # object is already an Expander
        if ($self->can('expand')) {
            $self->expand($class);
        }
        else {
            # expand class if it is an Expander
            if ($class->can('expand')) {
                $class->expand($self);
            }
            # re-bless
            bless $self, $class;
        }
        return $self->can($called);
    }
    return;
}

# Method:  _get_param
# Purpose: Get parameter
# Params:  0: parameter name
# Returns: parameter value
sub _get_param {
    my $self = shift;
    my $param = shift;
    my $value = $self->{'_params'}->{$param};
    return ref $value eq ref [] ? @{$value} : $value;
}

# Method:  _init
# Purpose: Set all the default values for parameters
# Params:  none
# Returns: none
sub _init {
  my $self = shift;

  foreach my $param (keys %{PARAMS()}) {
    $self->_set_default($param);
  }
  return;
}

# Method:  _set_default
# Purpose: Set the default value for a specific parameter
# Params:  0 - the param which should be set to its default value
# Returns: none
sub _set_default {
  my $self = shift;
  my $param = shift;

  my $default = PARAMS()->{$param}->{'default'};
  if (ref $default eq ref []) {
    $default = [@{$default}];
  }
  elsif (ref $default eq ref {}) {
    $default = {%{$default}};
  }
  $self->{'_params'}->{$param} = $default;

  return;
}

# Method:  _set_inputs
# Purpose: Set inputs
# Params:  0: input hashref (keys from INPUTS constant)
# Returns: none
sub _set_inputs {
    my $self = shift;
    my $inputs = shift;

    foreach my $input (@{INPUTS()}) {
        if (exists $inputs->{$input}) {
            $self->$input($inputs->{$input});
        }
    }
    return;
}

# Method:  _set_param
# Purpose: Set parameter to value
# Params:  0: parameter name
#          1: value
# Returns: none
sub _set_param {
  my $self = shift;
  my $param = shift;
  my $value = shift;

  return if !exists PARAMS()->{$param};
  if (ref $self->{'_params'}->{$param} eq ref []) {
    if (ref $value eq ref []) {
      push @{$self->{'_params'}->{$param}}, @{$value};
    }
    else {
      push @{$self->{'_params'}->{$param}}, $value;
    }
  }
  elsif (ref $self->{'_params'}->{$param} eq ref {}) {
    while (my ($k, $v) = each %{$value}) {
      $self->{'_params'}->{$param}->{$k} = $v;
    }
  }
  else {
    $self->{'_params'}->{$param} = $value;
  }
  return;
}

1;
