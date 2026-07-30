use strict;

# Package: IBEX::MasterPage::User
#
# Purpose: MasterPage object to draw user page headers
#
# Methods: drs
#          find_site
#          fontsize
#          get_header_user_name
#          get_patient_bar
#          redirect_params
#          style_num
#          timeout_page
#          toolbar_links
#          use_ccow
#          user
#          user_name
#          user_toolbar
#
# Methods that can die:
#          drs
#
# Test: IBEX_MasterPage_User.t

package IBEX::MasterPage::User;

use IBEX::AUTH;
use IBEX::Drs;
use IBEX::DisplayOptions;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::Permission;
use IBEX::RenderObject::Element;
use IBEX::MasterPage::Constants qw(:all);
use IBEX::Toolbar;

use base 'IBEX::MasterPage::Site';

# Method:  drs
# Purpose: Set and get IBEX::Drs object
# Params:  0: drs hashref, user number, or IBEX::Drs object (optional)
# Returns: IBEX::Drs object
sub drs {
    my $self = shift;
    my $drs = shift;

    if ($drs || !$self->{'drs'}) {
        if (!$drs) {
            $drs = IBEX::Drs->new($self->user);
        }
        elsif (!ref $drs || ref $drs eq ref {}) {
            $drs = IBEX::Drs->new($drs);
        }
        die "Invalid parameter for drs().\n" if ref $drs ne 'IBEX::Drs';
        $self->{'drs'} = $drs;
        $self->user($drs->get_field('num'));
        $self->site($drs->get_field('site'));
    }
    return $self->{'drs'};
}

# Method:  find_site
# Purpose: Find user site number or from cookie
# Params:  none
# Returns: found site
sub find_site {
    my $self = shift;

    my $site = $self->{'site'} || $IBEX::AUTH::USER_SITE;
    $site = $self->SUPER::find_site() if !$site;
    return $site;
}

# Method:  fontsize
# Purpose: Get the user's fontsize
# Params:  0: none
# Returns: fontsize
sub fontsize {
    my $self = shift;
    my $size = $self->drs->get_display_option(IBEX::DisplayOptions::FONT_SIZE());

    if ($size !~ /\d/) {
        $size = $self->SUPER::fontsize();
    }
    else {
        $size += 10;
    }
    return $size;
}

# Method:  get_header_user_name
# Purpose: Create header bar element for user name
# Params:  none
# Returns: RenderObjectElement
sub get_header_user_name {
    my $self = shift;

    my $name = $self->SUPER::get_header_user_name();
    $name->set_attribs({'innerHTML'=>$self->user_name});
    return $name;
}

# Method:  get_patient_bar
# Purpose: Create the patient bar
# Params:  0: IBEX::Patient::HeaderBar object
# Returns: RenderObjectElement
sub get_patient_bar {
    my $self = shift;
    my $header_bar = shift;

    if (!$header_bar) {
        my $patbar = $self->patbar_params;
        return if !$patbar;
        return if !$patbar->{'aerial'};
        require IBEX::Patient::HeaderBar;
        $header_bar = IBEX::Patient::HeaderBar->new();
        $header_bar->param('aerial',1);
    }
    return $self->SUPER::get_patient_bar($header_bar);
}

# Method:  redirect_params
# Purpose: Get params hash for redirect
# Params:  none
# Returns: param hash
sub redirect_params {
  my $self = shift;

  my $page_timeout = $self->timeout_page();
  my $site_timeout = $self->org->get_field('timeout');

  my $params = $self->SUPER::redirect_params();
  if ($params) {
    if ($page_timeout) {
      # find number of refresh counts left
      require POSIX;
      my $count = POSIX::ceil($site_timeout / $params->{'timer'}-1);
      my @fields = split /&/, $params->{'query'};
      for (my $x=0; $x<@fields; $x++) {
        my ($key,$val) = split /=/, $fields[$x];
        if ($key eq '0' && $val =~ /[01]+/) {
          $count = pack('B*', $val) - 1;
          splice @fields, $x, 1;
          last;
        }
      }
      $site_timeout = $params->{'timer'};

      # still have more refresh counts left
      if ($count > 0) {
        $page_timeout = 0;

        # build the new query string
        unshift @fields, '0='.unpack('B*', $count);
        $params->{'query'} = join('&', @fields);
      }
    }
  }

  # page should time out
  if ($page_timeout) {
    my $page = $params ? ($params->{'page'}.'?'.$params->{'query'}) : $self->page();

    $params = {
      'page'  => 'ibex00.ibx',
      'query' => 'r='.$page,
      'timer' => $site_timeout,
      'top'   => 1,
    };
  }

  return $params;
}

# Method:  style_num
# Purpose: Get the user stylesheet number
# Params:  none
# Returns: stylesheet number from drs
sub style_num {
    my $self = shift;
    my $num = $self->drs->get_display_option(IBEX::DisplayOptions::STYLESHEET());
    $num = $self->SUPER::style_num() if $num !~ /\d/;
    return $num;
}

# Method:  timeout_page
# Purpose: Check user's timeout settings
# Params:  none
# Returns: boolean
sub timeout_page {
    my $self = shift;

    return if !$self->SUPER::timeout_page;

    my $setting = $self->drs->get_field('timeout');
    return if $setting eq IBEX::Drs::TIMEOUT_NONE();
    return if ($self->refresh && $setting eq IBEX::Drs::TIMEOUT_NON_REFRESH());
    return 1;
}

# Method:  toolbar_links
# Purpose: Create toolbar links
# Params:  none
# Returns: list of RenderObjectElement
sub toolbar_links {
    my $self = shift;

    my @links;

    my $mail_count;
    if ($self->org->get_field('gotmail') ne IBEX::Org::MAIL_OFF() &&
        $self->drs->get_permission(IBEX::Permission::MAIL()) ne IBEX::Permission::EXCLUDE_PERM()) {
        $mail_count = $self->drs->get_mail_count('N');
    }
    my $direct_message_count;
    if ($self->org->org_options->is_ON(IBEX::OrgOptions::DIRECT_MESSAGING()) &&
        $self->drs->permissions->is_write(IBEX::Permission::DIRECT_MESSAGING()) &&
        $self->drs->get_field('direct_address')) {
        $direct_message_count = $self->drs->get_direct_message_count('U');
    }
    my $total_message_count = $mail_count + $direct_message_count;
    if ($total_message_count) {
        my $envelope_icon = $direct_message_count ? 'envelope_orange.gif' : 'envelope.gif';
        push @links,
            IBEX::RenderObject::Element->new('a', {
                'class'    => 'page_warning',
                'target'   => '_parent',
                'href'     => 'ibex57.ibx',
                'children' => [
                    ['img', {
                        'class' => 'icon',
                        'src'   => "/rmi/images/$envelope_icon",
                    }],
                    '('.$total_message_count.')',
                ]
            });
    }
    if (my $tb_html = $self->user_toolbar()) {
        push @links,
            $tb_html,
            IBEX::RenderObject::Element->new('span', {
                'class'       => 'toolbar',
                'id'          => 'all_link',
                'title'       => 'All Items',
                'style'       => 'cursor:pointer;',
                'onmouseover' => 'all_lnk_mo();',
                'onclick'     => 'show_all(true,true);',
                'innerHTML'   => 'All',
            });
    }
    push @links,
        IBEX::RenderObject::Element->new('span', {
            'class'     => 'toolbar hand',
            'onclick'   => 'FMCOpenHelp(\''.$self->page.'\');',
            'innerHTML' => 'Help',
        }),
        IBEX::RenderObject::Element->new('a', {
            'class'     => 'toolbar',
            'target'    => '_top',
            'style'     => 'border-right:0px',
            'href'      => 'ibex37.mpex?logout=o',
            'innerHTML' => 'Logout',
        }),
        IBEX::RenderObject::Element->new('a', {
            'title'    => 'Go to bottom of screen',
            'href'     => '#end',
            'children' => [
                ['img', {
                    'class'  => 'icon',
                    'src'    => '/rmi/images/button_bottom_page.gif',
                    'border' => '0',
                }]
            ]
        });
    return @links;
}

# Method:  use_ccow
# Purpose: Get ccow settings for user
# Params:  none
# Returns: boolean
sub use_ccow {
    my $self = shift;

    # site turned off
    return if !$self->SUPER::use_ccow($self->user);

    # no permission to CCOW
    if ($self->org->get_org_option(IBEX::OrgOptions::FORCE_CCOW_ON()) ne IBEX::OrgOptions::YES() &&
        $self->drs->get_display_option(IBEX::DisplayOptions::CCOW()) ne IBEX::DisplayOptions::YES()) {
        return;
    }

    # no permission to My Patients
    if ($self->drs->get_permission(IBEX::Permission::MY_PATIENTS()) eq IBEX::Permission::EXCLUDE_PERM()) {
        return;
    }

    return 1;
}

# Method:  user
# Purpose: Set and get user number (defaults to $IBEX::AUTH::USER)
# Params:  0: user number (optional)
# Returns: user number
sub user {
    my $self = shift;
    my $user = shift;

    if ($user || !$self->{'user'}) {
        $self->{'user'} = $user || $IBEX::AUTH::USER;
    }
    return $self->{'user'};
}

# Method:  user_name
# Purpose: Generate the user name or initials based on drs setting
# Params:  none
# Returns: user name
sub user_name {
    my $self = shift;

    my $drs = $self->drs;
    my $use_initials = $drs->get_display_option(IBEX::DisplayOptions::USER_NAME_DISPLAY_IN_HEADER()) eq IBEX::DisplayOptions::SHOW_INITIALS();
    my $name = $drs->get_name($use_initials, 1);

    # The Display page always shows the user's initials in the header bar,
    # so if the page is not showing initials already, tack them on to the
    # end of the name.
    if ($self->page eq 'ibex05' && !$use_initials) {
      $name .= ' ('.$drs->get_field('init').')';
    }
    return $name;
}

# Method:  user_toolbar
# Purpose: Get html for user toolbar
# Params:  none
# Returns: user toolbar html
sub user_toolbar {
    my $self = shift;

    my $toolbar = IBEX::Toolbar->new($self->idb, {'org'=>$self->org,'drs'=>$self->drs});
    my $tb_html = $toolbar->get_toolbar();

    my $page = $self->page;
    $tb_html =~ s/\$\$GLPAGE\$\$/$page/;

    return $tb_html;
}

1;
