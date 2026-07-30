use strict;

# Package: IBEX::Interfaces::Settings
#
# Purpose: Handle various interface settings
package IBEX::Interfaces::Settings;

use IBEX::SitePreferences;

use constant {
  SETTING_ALL => {
    'val' => 'A',
    'label' => 'Send All',
  },
  SETTING_ON_FORMULARY => {
    'val' => 'F',
    'label' => 'Send only if match on formulary',
  },
  SETTING_FORMULARY_EXACT_MATCH => {
    'val' => 'M',
    'label' => 'Send exact match only',
  },
  SETTING_DO_NOT_SEND_EXACT_MATCH => {
    'val' => 'D',
    'label' => 'Do not send exact match',
  },
  SETTING_DO_NOT_SEND => {
    'val' => 'N',
    'label' => 'Do not send',
  },
  SETTINGS_YES_NO => [
    { 'val' => 'Y',
      'label' => 'Yes',
    },
    { 'val' => 'N',
      'label' => 'No',
    },
  ],
};

use constant {
  SETTINGS_PAT_FORMULARY => [
    SETTING_ALL,
    SETTING_ON_FORMULARY,
    SETTING_FORMULARY_EXACT_MATCH,
    SETTING_DO_NOT_SEND,
  ],
  SETTINGS_MACHINE_FORMULARY => [
    SETTING_ALL,
    SETTING_ON_FORMULARY,
    SETTING_DO_NOT_SEND_EXACT_MATCH,
    SETTING_DO_NOT_SEND,
  ],
};

use constant {
  MED_SVC_SETTINGS => [
    { 'field' => 'in_form',
      'label' => 'Inpatient formulary',
      'options' => SETTINGS_PAT_FORMULARY(),
    },
    { 'field' => 'out_form',
      'label' => 'Outpatient formulary',
      'options' => SETTINGS_PAT_FORMULARY(),
    },
    { 'field' => 'machine_form',
      'label' => 'Machine formulary',
      'options' => SETTINGS_MACHINE_FORMULARY(),
    },
    { 'field' => 'order_placed',
      'label' => 'New Medication Order',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_ack',
      'label' => 'Order Acknowledged',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_held',
      'label' => 'Order Held',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_unheld',
      'label' => 'Order Unheld',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_given',
      'label' => 'Order Given',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_cancel',
      'label' => 'Order Canceled',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_delete',
      'label' => 'Order Deleted',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_discontinue',
      'label' => 'Order Discontinue',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'order_discontinued',
      'label' => 'Order Discontinued',
      'options' => SETTINGS_YES_NO(),
    },
    { 'table' => 'medsvc_custom_statuses',
      'prefix' => 'order_custom_',
      'field' => 'code',
      'label' => 'description',
      'options' => SETTINGS_YES_NO(),
    },
    { 'field' => 'min_age',
      'label' => 'Min age',
      'size' => 3,
    },
    { 'field' => 'max_age',
      'label' => 'Max age',
      'size' => 3,
    },
  ],
};

use constant {
  SETTINGS => {
    'omh' => {
      'site_pref' => IBEX::SitePreferences::MED_SVC_TRIGGER_HL7(),
      'settings' => MED_SVC_SETTINGS(),
      },
    'omi' => {
      'site_pref' => IBEX::SitePreferences::MED_SVC_TRIGGER_IMAGE(),
      'settings' => MED_SVC_SETTINGS(),
    },
  },
};

sub get_settings {
  my $site = shift;
  my $setting_id = shift;
  my $db = shift;

  my $s_p = IBEX::SitePreferences->new($db, $site);
  my $current = $s_p->get(_get_site_pref_id($setting_id));

  my @settings;
  foreach my $setting (@{SETTINGS->{$setting_id}->{'settings'}}) {
    my @rows;
    
    if ( $setting->{'table'} ) {
      my $sql = "SELECT * FROM $setting->{'table'} WHERE site=? AND status=? ORDER BY $setting->{'label'}";
      while ( my $res = $db->select_rows( $sql, $site, 'A' ) ) {
        push @rows, {
          'field' => $setting->{'prefix'} . $res->{$setting->{'field'}},
          'label' => $res->{$setting->{'label'}},
          'options' => $setting->{'options'},
          'size' =>  $setting->{'size'},
        };
      }
    }
    else {
      push @rows, $setting;
    }

    for my $row ( @rows ) {
      my $display;
      if ($row->{'options'}) {
        my @display = qq[<select name="setting$row->{'field'}">];
        $current->{$row->{'field'}} = 'N' unless $current->{$row->{'field'}};
        foreach my $opt (@{$row->{'options'}}) {
          push @display, qq[<option value="$opt->{'val'}"], ($opt->{'val'} eq $current->{$row->{'field'}} ? ' selected' : ''), qq[>$opt->{'label'}</option>];
        }
        $display = join '', @display, '</select>';
      }
      else {
        $display = qq[<input size="$row->{'size'}" maxlength="$row->{'size'}" name="setting$row->{'field'}" value="$current->{$row->{'field'}}">];
      }
      push @settings, {
        'label' => $row->{'label'},
        'display' => $display,
      };
    }
  }
  return \@settings;
}

sub save_settings {
  my $site = shift;
  my $setting_id = shift;
  my $settings = shift;
  my $db = shift;

  my $sp = IBEX::SitePreferences->new($db, $site);
  $sp->set(_get_site_pref_id($setting_id), $settings);

  return $sp->save();
}

sub _get_site_pref_id {
  my $setting_id = shift;
  return SETTINGS()->{$setting_id}->{'site_pref'};
}

1;