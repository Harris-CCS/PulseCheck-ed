use strict;

# Package: IBEX::Medication::Actions
#
# Purpose: Retrieve Med Service actions/statuses
#
# Methods: new
#          get_action
#          get_action_by_name
#          get_actions
#          get_auth_setting
#          get_form
#          get_statuses
#          load_auth_settings
#          load_custom_actions
#          _get_custom_by
#          _get_route_file
#          _idb
#          _org
package IBEX::Medication::Actions;

use IBEX::DB;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::SitePreferences;

use JSON;

use constant {
  ORDER        => 'O',
  ACKNOWLEDGE  => 'A',
  HOLD         => 'H',
  UNHOLD       => 'U',
  GIVE         => 'G',
  REPEAT       => 'R',
  CANCEL       => 'C',
  DELETE       => 'D',
  COSIGN       => 'S',
  DISCONTINUE  => 'E',
  DISCONTINUED => 'F',

  DISPLAY_BEFORE_GIVEN => 'B',
  DISPLAY_AFTER_GIVEN  => 'A',
  DISPLAY_ALWAYS       => 'Y',

  NO_COLOR => '',
  RED      => 'O',
  PURPLE   => 'I',
  BLUE     => 'S',
  ORANGE   => 'A',
  YELLOW   => 'Y',
  GRAY     => 'C',
  GREEN    => 'D',
};

use constant COLOR_CODES => [
  {'value' => NO_COLOR(), 'text' => 'None'},
  {'value' => ORANGE(),   'text' => 'Orange'},
  {'value' => PURPLE(),   'text' => 'Purple'},
];

use constant DISPLAY_CODES => [
  {'value' => DISPLAY_BEFORE_GIVEN(), 'text' => 'Before Given'},
  {'value' => DISPLAY_AFTER_GIVEN(),  'text' => 'After Given'},
  {'value' => DISPLAY_ALWAYS(),       'text' => 'Always'},
];

use constant SORTED_ACTIONS => [
  ORDER(),
  ACKNOWLEDGE(),
  [HOLD(), UNHOLD()],
  GIVE(),
  REPEAT(),
  CANCEL(),
  DELETE(),
  COSIGN(),
  [DISCONTINUE(), DISCONTINUED()],
];

use constant SORTED_STATUSES => [
  {'code' => ORDER(),        'color' => RED()},
  {'code' => GIVE(),         'color' => GREEN(),    'for' => 'text' },
  {                          'color' => PURPLE()},
  {'code' => ACKNOWLEDGE(),  'color' => BLUE()},
  {                          'color' => ORANGE()},
  {'code' => HOLD(),         'color' => YELLOW()},
  {'code' => DELETE(),       'color' => NO_COLOR(), 'for' => 'status' },
  {'code' => CANCEL(),       'color' => GRAY(),     'for' => 'status' },
  {'code' => GIVE(),         'color' => GREEN(),    'for' => 'status' },
  {'code' => DISCONTINUE(),  'color' => GRAY()},
  {'code' => GIVE(),         'color' => GREEN(),    'for' => 'indicator' },
  {'code' => DISCONTINUED(), 'color' => GREEN()},
];

use constant NAME => {
  ORDER()        => 'order',
  ACKNOWLEDGE()  => 'ack',
  HOLD()         => 'hold',
  UNHOLD()       => 'unhold',
  GIVE()         => 'give',
  REPEAT()       => 'rep',
  CANCEL()       => 'cancel',
  DELETE()       => 'del',
  COSIGN()       => 'cosign',
  DISCONTINUE()  => 'discontinue',
  DISCONTINUED() => 'discontinued',
};

use constant DESCRIPTION => {
  ORDER()        => 'Order',
  ACKNOWLEDGE()  => 'Acknowledge',
  HOLD()         => 'Hold',
  UNHOLD()       => 'Unhold',
  GIVE()         => 'Give',
  REPEAT()       => 'Repeat',
  CANCEL()       => 'Cancel',
  DELETE()       => 'Delete',
  COSIGN()       => 'Co-sign',
  DISCONTINUE()  => 'Discontinue',
  DISCONTINUED() => 'Discontinued',
};

use constant VERBIAGE => {
  ORDER()        => 'Ordered',
  ACKNOWLEDGE()  => 'Acknowledged',
  HOLD()         => 'Held',
  UNHOLD()       => 'Hold Canceled',
  GIVE()         => 'Given',
  CANCEL()       => 'Canceled',
  DELETE()       => 'Deleted',
  COSIGN()       => 'Co-signed',
  DISCONTINUE()  => 'Discontinue Ordered',
  DISCONTINUED() => 'Discontinued',
};

use constant AUTH_CODE => {
  ORDER()        => ORDER(),
  HOLD()         => HOLD(),
  UNHOLD()       => HOLD(),
  GIVE()         => GIVE(),
  CANCEL()       => CANCEL(),
  DELETE()       => DELETE(),
  COSIGN()       => COSIGN(),
  DISCONTINUE()  => DISCONTINUE(),
  DISCONTINUED() => DISCONTINUE(),
};

use constant TEMPLATE => {
  HOLD()         => 1,
  UNHOLD()       => 1,
  GIVE()         => 1,
  CANCEL()       => 1,
  DISCONTINUE()  => 1,
  DISCONTINUED() => 1,
};


my $ROUTE_FILES = {};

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

# Method:  get_form
# Purpose: get html form for action
# Params:  0: hashref of code, custom, and route_id
# Returns: html form as string
sub get_form {
  my $self = shift;
  my $data = shift;

  my $code = $data->{'code'};
  my $form;
  if ($data->{'custom'}) {
    my $action = $self->_get_custom_by('code')->{$code};
    if (my $template = $action->{'template'}) {
      my @form;
      if ($template->{'list'} && @{$template->{'list'}}) {
        foreach my $item (@{$template->{'list'}}) {
          my $escaped = IBEX::Escape::html_escape($item);
          push @form, '<input type="checkbox" name="^D^'.$action->{'name'}.'" value="'.$escaped.'">'.$escaped;
        }
      }
      if ($template->{'freetext'}) {
        push @form, '<textarea class="txtarea" name="^C^OTHERTEXT:" cols="80" rows="4"></textarea>';
      }
      if (@form) {
        $form = '<tr><td class="title" colspan="2" style="font-weight:bold">'.$action->{'description'}.'</td></tr>'
        .'<tr><td class="normaln" colspan="2"><input type="hidden" name="^H" value="'.$code.'">'.join('<br>', @form).'</td></tr>';
      }
    }
  }
  elsif (TEMPLATE()->{$code}) {
    my $org = $self->_org();
    my $root = $org->get_field('root');
    my $site = $org->site();

    my $description = DESCRIPTION()->{$code};
    my $folder = 'parts';
    my $file = $description;
    if ($code eq GIVE()) {
      $folder = 'medparts';
      $file = $self->_get_route_file($data->{'route_id'});
    }
    if (open my $FILE, '<', $root.join('\\', 'htdocs',$site,$folder,$file.'.txt')) {
      my @part = <$FILE>;
      close $FILE;
      s/\<textarea /<textarea class=\"txtarea\" /i for @part;
      $form = join('',@part);
    }
    if (!$form) {
      $form = '<tr><td class="title" colspan="2" style="font-weight:bold">'.$description.'</td></tr>'
      .'<tr><td class="normaln" colspan="2"><input type="hidden" name="^H" value="'.$code.'">'
      .'Notes: <textarea class="txtarea" name="^C^OTHERTEXT" cols="80" rows="4"></textarea></td></tr>';
    }
  }
  return $form;
}

# Method:  get_action
# Purpose: get action data by code
# Params:  0: hashref of code, custom, auth
# Returns: hashref of action data
sub get_action {
  my $self = shift;
  my $params = shift;

  my $code = $params->{'code'};
  my $action = {};
  if ($params->{'custom'}) {
    my $by_code = $self->_get_custom_by('code');
    if (my $a = $by_code->{$code}) {
      $action = \%{$a};
    }
  }
  else {
    $action->{'code'} = $code;
    $action->{'name'} = NAME()->{$code};
    $action->{'description'} = DESCRIPTION()->{$code};
    $action->{'verbiage'} = VERBIAGE()->{$code};
    $action->{'template'} = TEMPLATE()->{$code} if exists TEMPLATE()->{$code};
  }
  if ($params->{'auth'}) {
    $action->{'auth'} = $self->get_auth_setting($action);
  }
  return $action
}

# Method:  get_action_by_name
# Purpose: get action data by name
# Params:  0: action name
#          1: include auth
# Returns: hashref of action data
sub get_action_by_name {
  my $self = shift;
  my $name = shift;
  my $auth = shift;

  my $params = {
    'code'   => uc($name),
    'custom' => 1,
    'auth'   => $auth,
  };
  if ($name =~ /^c_(.*)$/i) {
    $params->{'code'} = uc($1);
  }
  else {
    foreach my $code (keys %{NAME()}) {
      if (lc($name) eq NAME()->{$code}) {
        $params->{'code'} = $code;
        $params->{'custom'} = 0;
        last;
      }
    }
  }
  return $self->get_action($params);
}

# Method:  get_actions
# Purpose: get actions data
# Params:  0: hashref of static, custom, collapsed, and auth
# Returns: arrayref of hashrefs of action data
sub get_actions {
  my $self = shift;
  my $params = shift || {};

  my @actions;
  if ($params->{'static'}) {
    my $by_group = $params->{'custom'} ? $self->_get_custom_by('group') : {};
    foreach my $action (@{SORTED_ACTIONS()}) {
      my @action = ref $action eq ref [] ? @{$action} : ($action);
      if (!$params->{'collapsed'}) {
        foreach my $a (@action) {
          push @actions, $self->get_action({'code'=>$a});
        }
      }
      elsif (!$params->{'auth'} || AUTH_CODE()->{$action[0]}) {
        push @actions, {
          'code'        => $action[0],
          'description' => join('/', map {DESCRIPTION()->{$_}} @action),
        };
      }
      if ($params->{'custom'}) {
        my $lookup = $action[0];
        if (exists $by_group->{$lookup}) {
          foreach my $a (@{$by_group->{$lookup}}) {
            push @actions, \%{$a};
          }
        }
      }
    }
  }
  elsif ($params->{'custom'}) {
    foreach my $action (@{$self->_get_custom_by('order')}) {
      push @actions, \%{$action};
    }
  }
  if ($params->{'auth'}) {
    foreach my $action (@actions) {
      $action->{'auth'} = $self->get_auth_setting($action);
    }
  }
  return \@actions;
}

# Method:  get_auth_setting
# Purpose: get auth setting for the requested action
# Params:  0: hashref of action data
# Returns: auth mode
sub get_auth_setting {
  my $self = shift;
  my $params = shift;

  if (!exists $self->{'auth'}) {
    $self->load_auth_settings();
  }
  my $mode = $self->{'auth'}->{'mode'};
  if ($mode ne IBEX::OrgOptions::NONE()) {
    my $auth_code = $params->{'code'};
    my $type = 'custom';
    if (!$params->{'custom'}) {
      $auth_code = AUTH_CODE()->{$params->{'code'}};
      return if !$auth_code;
      $type = 'static';
    }

    if (grep {$auth_code eq $_} @{$self->{'auth'}->{$type}}) {
      return $mode;
    }
  }
  return;
}

# Method:  get_statuses
# Purpose: get actions that can be statuses
# Params:  0: flag to include cancel and delete
# Returns: arrayref of hashref of status data
sub get_statuses {
  my $self = shift;
  my $include_removed = shift;

  my @statuses;
  foreach my $action (@{$self->get_actions({'static'=>1,'custom'=>1})}) {
    next if $action->{'custom'} && !$action->{'color'};
    next if $action->{'code'} eq UNHOLD();
    next if $action->{'code'} eq REPEAT();
    next if !$include_removed && $action->{'code'} eq CANCEL();
    next if !$include_removed && $action->{'code'} eq DELETE();
    push @statuses, $action;
  }
  return \@statuses;
}

# Method:  load_auth_settings
# Purpose: preload auth settings
# Params:  none
# Returns: none
sub load_auth_settings {
  my $self = shift;

  my $org = $self->_org();

  my $opts = $org->org_options();
  my $prefs = $org->preferences();
  $self->{'auth'} = {
    'mode'   => $opts->get_option(IBEX::OrgOptions::MED_SVC_AUTHENTICATION()),
    'static' => $prefs->get_MED_SVC_AUTH_STATIC(),
    'custom' => $prefs->get_MED_SVC_AUTH_CUSTOM(),
  };
  return;
}

# Method:  load_custom_actions
# Purpose: preload custom actions
# Params:  none
# Returns: none
sub load_custom_actions {
  my $self = shift;

  my $by_code = {};
  my $by_group = {};
  my $by_order = [];
  my $idb = $self->_idb();
  my $cs = $self->_org()->code_share();
  my $site = $cs->get_cs_site($cs->MEDSVC_CUSTOM_ACTION());

  my $sql = 'SELECT mcs.code,mcs.description,mcs.verbiage,mcs.template,mcs.color,mcs.display,mcs.place FROM dbo.medsvc_custom_statuses mcs WHERE mcs.site=? AND mcs.status=? ORDER BY mcs.position';
  while (my $action = $idb->select_rows($sql, $site, 'A')) {
    $action->{'custom'} = 1;
    $action->{'name'} = 'c_'.$action->{'code'};
    $action->{'verbiage'} ||= $action->{'description'};
    my $template;
    if (my $json = $action->{'template'}) {
      if ($template = from_json($json)) {
        if ((!$template->{'list'} || !@{$template->{'list'}}) && !$template->{'freetext'}) {
          $template = '';
        }
      }
    }
    $action->{'template'} = $template;
    $by_code->{$action->{'code'}} = $action;
    if (!exists $by_group->{$action->{'place'}}) {
      $by_group->{$action->{'place'}} = [];
    }
    push @{$by_group->{$action->{'place'}}}, $action;
    push @{$by_order}, $action;
  }
  $self->{'custom'} = {
    'by_code'  => $by_code,
    'by_group' => $by_group,
    'by_order' => $by_order,
  };
  return;
}

# Method:  _get_custom_by
# Purpose: get custom actions by requested sort order
# Params:  0: sort order (code, group, order)
# Returns: hashref(code, group) or arrayref(order)
sub _get_custom_by {
  my $self = shift;
  my $by = shift;

  if (!exists $self->{'custom'}) {
    $self->load_custom_actions();
  }
  return $self->{'custom'}->{'by_'.$by};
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

# Method:  _get_route_file
# Purpose: cache and get route file
# Params:  0: route_id
# Returns: route file name
sub _get_route_file {
  my $self = shift;
  my $route_id = shift;

  if (!exists $ROUTE_FILES->{$route_id}) {
    my $idb = $self->_idb();
    my $cs = $self->_org()->code_share();
    my $site = $cs->get_cs_site($cs->MEDICATION_ROUTE());

    $ROUTE_FILES->{$route_id} = $idb->select_row('SELECT misc FROM idx WHERE site=? AND type=? AND status=? AND id=?', $site, 'AC', 'A', $route_id)->{'misc'};
  }
  return $ROUTE_FILES->{$route_id};
}

1;
