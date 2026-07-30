use strict;

use Test::More qw/no_plan/;
use TestMethods;

use constant TEST_SITE => 255;

use_ok('IBEX::DB');
use_ok('IBEX::MasterPage');
use_ok('IBEX::Permission');
use_ok('IBEX::Tabs');

my $db = IBEX::DB->allocate();
my $user = get_test_user(TEST_SITE());

## Give the user permissions so we can check having requirements
set_field('drs', "num = $user", 'grid', IBEX::Permission::WRITE_PERM() x IBEX::Permission::PERM_GRID_SIZE());

my $tab_type = IBEX::Tabs::ALL_MED_PRO_TABS();
my $mp = $IBEX::AUTH::MasterPage = IBEX::MasterPage->new('idb' => $db, 'user' => $user, 'site' => TEST_SITE());
my $tabs = test_object('IBEX::Tabs', {'type' => $tab_type});
is($tabs->type(), $tab_type, 'type was properly set');

is($tabs->_mp(), $mp, 'used the MasterPage object from IBEX::AUTH when not passed in');
ok($tabs->get_tab_bar(), 'Can get a tab bar with no active tab selected');
is($tabs->get_tab_bar_html(), $tabs->get_tab_bar()->get_html(), "HTML from get_tab_bar_html matches HTML from get_tab_bar()'s RenderObject::Element");

my $active_tab = IBEX::Tabs::RECONCILIATION();
is($tabs->active($active_tab), $active_tab, 'Setting the active tab returns the tab id');
is($tabs->active(), $active_tab, 'Getting the active tab returns the tab id');

my $test_patient = get_test_patient();
is($tabs->ibex($test_patient), $test_patient, "Setting the patient's ibex number returns the ibex number");
is($tabs->ibex(), $test_patient, "Getting the patient's ibex number returns the ibex number");

my $opts = $mp->org->org_options();
foreach my $tab_id (@{$tab_type}) {
  my $tab_display  = IBEX::Tabs::TAB_DATA()->{'display'};
  my $tab_href     = IBEX::Tabs::TAB_DATA()->{'href'};
  
  ## set the required org fields
  if (exists IBEX::Tabs::REQUIREMENTS()->{$tab_id}) {
    if (exists IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_FIELD()}) {
      foreach my $org_col (keys %{IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_FIELD()}}) {
        set_field('org', 'site = ' . TEST_SITE(),  $org_col, IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_FIELD()}->{$org_col});
      }
    }
    
    if (exists IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_OPT()}) {
      foreach my $org_opt (keys %{IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_OPT()}}) {
        $opts->set_index(IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_OPT()}, IBEX::Tabs::REQUIREMENTS()->{$tab_id}->{IBEX::Tabs::ORG_OPT()}->{$org_opt});
      }      
    }
    
    ## because we're cheating with the requirements, we need to reload them
    $tabs->_init();
    $tabs->_load_requirements();
  }
  
  my $tab_bar_html = $tabs->get_tab_bar_html();
  like($tab_bar_html, qr/$tab_display/, "Found the proper display for the tab in the HTML for tab id $tab_id");
  like($tab_bar_html, qr/$tab_href/, "Found the proper href for the tab in the HTML for tab id $tab_id");
}