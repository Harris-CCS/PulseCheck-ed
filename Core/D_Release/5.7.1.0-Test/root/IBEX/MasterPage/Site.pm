use strict;

# Package: IBEX::MasterPage::Site
#
# Purpose: MasterPage object to draw site page headers
#
# Methods: find_site
#          get_em_level_bar
#          get_ie_mode
#          get_header_hospital_name
#          get_root
#          get_version
#          head_js
#          no_cache
#          onload_functions
#          org
#          pmonitor
#          redirect_params
#          refresh_function
#          site
#          style_num
#          timeout_page
#          toolbar_links
#          unload_functions
#          use_ccow
#
# Methods that can die:
#          org
#
# Test: IBEX_MasterPage_Site.t

package IBEX::MasterPage::Site;

use IBEX::AUTH;
use IBEX::Escape;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::RenderObject::Element;
use IBEX::MasterPage::Constants qw(:all);

use base 'IBEX::MasterPage::Base';

# Method:  find_site
# Purpose: Find site number from cookie
# Params:  none
# Returns: found site
sub find_site {
    my $self = shift;

    my $site;
    my ($type, $data, $default) = IBEX::AUTH::cookietype();
    if ($type eq 's') {
        ($site) = split /\|/, $data;
    }
    elsif ($default) {
        $site = $default;
    }
    return $site;
}

# Method:  get_em_level_bar
# Purpose: Create a RenderObjectElement for the em level bar
# Params:  none
# Returns: RenderObjectElement
sub get_em_level_bar {
    my $self = shift;

    return if !$self->page_in_list(EMLEVEL_PAGES());

    my $level = $self->org->get_org_option(IBEX::OrgOptions::ED_STATES());
    return if $level == IBEX::OrgOptions::FOURTH_LEVEL();

    my $wording = EM_DISPLAY()->{$level}->{'wording'};
    if (my $desc = $self->idb->select_row('SELECT name FROM idx WHERE site=? AND type=? AND id=?', $self->site, 'ES', $wording)->{'name'}) {
        $wording = IBEX::Escape::html_escape($desc);
    }
    return IBEX::RenderObject::Element->new('div', {
            'id'        => 'em_state',
            'class'     => 'EM_state '.EM_DISPLAY()->{$level}->{'class'},
            'innerHTML' => 'Emergency State: '.$wording,
        });
}

# Method:  get_ie_mode
# Purpose: get site ie mode
# Params:  none
# Returns: site's ie mode
sub get_ie_mode {
  my $self = shift;
  return $self->org->get_org_option(IBEX::OrgOptions::IE_MODE());
}

# Method:  get_header_hospital_name
# Purpose: Create header bar element for hospital name
# Params:  none
# Returns: RenderObjectElement
sub get_header_hospital_name {
    my $self = shift;

    my $name = $self->SUPER::get_header_hospital_name();
    $name->set_attribs({'innerHTML'=>$self->org->get_field('name')});
    return $name;
}

# Method:  get_root
# Purpose: Get ibex root for site
# Params:  none
# Returns: ibex root
sub get_root {
  my $self = shift;
  return $self->org()->get_field('root');
}

# Method:  get_version
# Purpose: Get PulseCheck version number
# Params:  none
# Returns: mversion and version appended
sub get_version {
  my $self = shift;
  return $self->org()->get_field('mversion').$self->org()->get_field('version');
}

# Method:  head_js
# Purpose: Get js for the html head
# Params:  none
# Returns: list of js to load or run
sub head_js {
    my $self = shift;

    my @scripts;
    if ($self->pmonitor) {
        @scripts = (
            {'text' => 'pmonitor_r0=new Date().getTime();'},
            {'src'  => '/pmonitor.js'},
        );
    }
    push @scripts, $self->SUPER::head_js;
    return @scripts;
}

# Method:  no_cache
# Purpose: Set no caching for find the cache settings
# Params:  0: boolean
# Returns: boolean
sub no_cache {
    my $self = shift;
    my $no_cache = shift;

    if ($self->SUPER::no_cache($no_cache) ||
        # if caching is not turned on for site
        $self->org->get_org_option(IBEX::OrgOptions::HTML_NO_CACHE()) eq IBEX::OrgOptions::YES()) {
        return 1;
    }
    return;
}

# Method:  onload_functions
# Purpose: Get onload functions
# Params:  none
# Returns: list of js functions
sub onload_functions {
    my $self = shift;
    my @list = $self->SUPER::onload_functions();
    if ($self->pmonitor) {
        push @list, 'stopMeter(pmonitor_r0);';
    }
    if (my $refresh = $self->refresh_function) {
        push @list, $refresh;
    }
    return @list;
}

# Method:  org
# Purpose: Set and get IBEX::Org object
# Params:  0: org hashref, site number or IBEX::Org object (optional)
# Returns: IBEX::Org object
sub org {
    my $self = shift;
    my $org = shift;

    if ($org || !$self->{'org'}) {
        if (!$org) {
            $org = IBEX::Org->new($self->site);
        }
        elsif (!ref $org || ref $org eq ref {}) {
            $org = IBEX::Org->new($org);
        }
        die "Invalid parameter for org().\n" if ref $org ne 'IBEX::Org';
        $self->{'org'} = $org;
        $self->site($org->get_field('site'));
    }
    return $self->{'org'};
}

# Method:  pmonitor
# Purpose: Check Performance Monitor setting
# Params:  none
# Returns: boolean
sub pmonitor {
    my $self = shift;
    return $self->org->get_org_option(IBEX::OrgOptions::PERFORMANCE_MON()) eq IBEX::OrgOptions::YES();
}

# Method:  redirect_params
# Purpose: Get params hash for redirect
# Params:  none
# Returns: param hash
sub redirect_params {
  my $self = shift;

  # page has refresh parameters
  if (my $params = $self->refresh()) {
    my $page = exists $params->{'page'} ? $params->{'page'} : $self->page();

    # get the full program name
    if (index($page, '.') == -1) {
      my $root = $self->org->get_field('root').'root'.$IBEX::DIR;
      foreach my $ext ('mpex','ibx') {
        if (-e $root.$page.'.'.$ext) {
          $page .= '.'.$ext;
          last;
        }
      }
    }
    return {
      'page'  => $page,
      'query' => $params->{'query'},
      'timer' => $self->org->get_field('refresh'),
      'top'   => 0,
    };
  }

  return;
}

# Method:  refresh_function
# Purpose: Get javascript for auto-refreshing page or timeout
# Params:  none
# Returns: js function
sub refresh_function {
  my $self = shift;

  if (my $params = $self->redirect_params()) {
    my $redirect = '/'.$params->{'page'}.'?'.$params->{'query'};
    return qq/refresh($params->{'timer'},'$redirect',$params->{'top'});/;
  }
	
  return;
}

# Method:  site
# Purpose: Set and get site number
# Params:  0: site number (optional)
# Returns: site number
sub site {
    my $self = shift;
    my $site = shift;

    if ($site || !$self->{'site'}) {
        $self->{'site'} = $site || $self->find_site();
    }
    return $self->{'site'};
}

# Method:  style_num
# Purpose: Get site default stylesheet number
# Params:  none
# Returns: stylesheet number
sub style_num {
    my $self = shift;
    my $num = $self->org->get_org_option(IBEX::OrgOptions::DEFAULT_STYLE_SHEET());
    $num = $self->SUPER::style_num() if $num !~ /\d/;
    return $num;
}

# Method:  timeout_page
# Purpose: Check if the page should timeout
# Params:  none
# Returns: boolean
sub timeout_page {
  my $self = shift;

  return if !$self->SUPER::timeout_page;
  return $self->org->get_field('timeout');
}

# Method:  toolbar_links
# Purpose: Create toolbar links
# Params:  none
# Returns: list of RenderObjectElements
sub toolbar_links {
    my $self = shift;

    return if $self->page_in_list(LOGIN_PAGES());
    return (
        IBEX::RenderObject::Element->new('a', {
            'class'     => 'toolbar',
            'target'    => '_top',
            'href'      => LOGIN_SCREEN().'.mpex?n='.$self->site,
            'innerHTML' => 'Login',
        })
    );
}

# Method:  unload_functions
# Purpose: Get onbeforeunload functions
# Params:  none
# Returns: list of js functions
sub unload_functions {
    my $self = shift;
    my @list = $self->SUPER::unload_functions();
    if ($self->pmonitor) {
        push @list, 'startMeter();';
    }
    return @list;
}

# Method:  use_ccow
# Purpose: Get ccow settings for site
# Params:  0: user number (used for user check)
# Returns: boolean
sub use_ccow {
    my $self = shift;
    my $user = shift; # sent in from IBEX::MasterPage::User to get site setting

    # turned off for site
    my $ccow_site = $self->org->get_org_option(IBEX::OrgOptions::CCOW_AVAIL_DEBUG());
    if ($ccow_site ne IBEX::OrgOptions::YES() &&
        $ccow_site ne IBEX::OrgOptions::DEBUG()) {
        return;
    }

    # no user and not a login page
    if (!$user && !$self->page_in_list(LOGIN_PAGES())) {
        return;
    }
    return 1;
}

# PC-24519: Below code was part of an attempt to send site name dimension to Google Analytics.  In the end, Perl changes were not necessry / not working
#sub google_analytics_js {
    #my $self = shift;# PC-24519: Below code was part of an attempt to send site name dimension to Google Analytics.  In the end, Perl changes were not necessry / not working

    ## Get the default GA code
    #my @scripts = $self->SUPER::google_analytics_js();

    ## Add the site name to know which site is accessing the page
    #my $site_name = IBEX::Escape::js_escape($self->org->get_field('name'));
    #push @scripts, {'text' => q[(function(){ga('set', '] . GA_DIMENSION_SITE_NAME . qq[', '$site_name');})]};
	#push @scripts, {'text' => q[dataLayer.push({'] . GA_DIMENSION_DATALAYER_SITE_NAME . qq[' : '$site_name'});]};

    #return @scripts;
#}

1;
