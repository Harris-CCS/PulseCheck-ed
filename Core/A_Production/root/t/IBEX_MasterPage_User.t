use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::AUTH;
use IBEX::DisplayOptions;
use IBEX::Patient::HeaderBar;

my $db = IBEX::DB->create();
my $site = get_test_site();
my $user = get_test_user($site);
my $user_hash = $db->select_row('SELECT * FROM drs WHERE num=?', $user);

use_ok('IBEX::MasterPage::User');

my $mp = test_object('IBEX::MasterPage::User');

is( $mp->page('test'), 'test', 'page(test) is set' );

# Testing before site is set
# PC-24451: Disabling this test as find_site will only return nothing if you clear browser cookies.  No need for this test anyways as we explicitly set site for next test.
#ok( !$mp->find_site(), 'find_site() found nothing' );
$IBEX::AUTH::USER_SITE = $site;
is( $mp->find_site(), $site, 'find_site() found '.$site );

# Set site and test again
is( $mp->site($site), $site, 'site('.$site.') is set' );
is( $mp->find_site(), $site, 'find_site() found '.$site );

# set the default style sheet to something other than 1
$mp->org->org_options->set_index(IBEX::OrgOptions::DEFAULT_STYLE_SHEET(), 2);
# Testing before user is set
is( $mp->fontsize(), $mp->DEFAULT_FONTSIZE(), 'fontsize() returns default font size' );

is( $mp->style_num(), $mp->org->get_org_option(IBEX::OrgOptions::DEFAULT_STYLE_SHEET()), 'style_num() returns default stylesheet' );

$IBEX::AUTH::USER = $user;
# Set user
is( $mp->user(), $user, 'user() sets properly from $IBEX::AUTH::USER' );
is( $mp->user($user), $user, 'user('.$user.') sets properly' );
is( $mp->user(), $user, 'user() gets properly' );

# Set drs
isa_ok( $mp->drs(), 'IBEX::Drs', 'drs() returns IBEX::Drs' );
isa_ok( $mp->drs($user), 'IBEX::Drs', 'drs('.$user.') returns IBEX::Drs' );
isa_ok( my $drs = $mp->drs($user_hash), 'IBEX::Drs', 'drs(hash) returns IBEX::Drs' );
is( $mp->drs($drs), $drs, 'drs(IBEX::Drs) returns IBEX::Drs' );
is( $drs->get_field('num'), $user, 'IBEX::Drs has proper user' );
dies_ok( sub { $mp->drs([]); }, 'drs(array) dies' );

# test font
my $user_font = $drs->get_display_option(IBEX::DisplayOptions::FONT_SIZE()) + 10;
is( $mp->fontsize(), $user_font, 'fontsize() returns user font size' );

# test style
my $user_style = $drs->get_display_option(IBEX::DisplayOptions::STYLESHEET());
is( $mp->style_num(), $user_style, 'style_num() returns user stylesheet' );

# test timeout setting
$drs->get_all_fields->{'timeout'} = 'A';
ok( !$mp->timeout_page(), 'timeout_page() returns false for timeout=A' );
$drs->get_all_fields->{'timeout'} = 'N';
ok( $mp->timeout_page(), 'timeout_page() returns true for timeout=N' );
$drs->get_all_fields->{'timeout'} = 'Y';
ok( $mp->timeout_page(), 'timeout_page() returns true for timeout=Y and no refresh' );
$mp->refresh({});
ok( !$mp->timeout_page(), 'timeout_page() returns false for timeout=Y and with refresh' );
$mp->page('ibex70');
ok( !$mp->timeout_page(), 'timeout_page() returns false for ibex70' );

# test user toolbar
ok( $mp->toolbar_links(), 'toolbar_links() returns data' );
{
    # without user links
    local *IBEX::MasterPage::User::user_toolbar = sub {return ''};
    # without mail
    local *IBEX::DB::select_row = sub {return {'cnt'=>0}};
    is( $mp->toolbar_links(), 3, 'toolbar_links() without links, without mail' );

    # with user links
    local *IBEX::MasterPage::User::user_toolbar = sub {return '<a></a>'};
    # with mail
    local *IBEX::DB::select_row = sub {return {'cnt'=>1}};
    is( $mp->toolbar_links(), 6, 'toolbar_links() with links, with mail' );
}

# test use_ccow
{
    # simulate site ccow turned off
    local *IBEX::MasterPage::Site::use_ccow = sub {return 0};
    ok( !$mp->use_ccow(), 'use_ccow returns false with site turned off' );

    # simulate site ccow turned on
    local *IBEX::MasterPage::Site::use_ccow = sub {return 1};

    # simulate site force setting turned off
    local *IBEX::Org::get_org_option = sub {return 'N'};

    # simulate user setting turned off
    local *IBEX::Drs::get_display_option = sub {return 'N'};
    ok( !$mp->use_ccow(), 'use_ccow returns false with user disabled' );

    # simulate user my patients perm exclude
    local *IBEX::Drs::get_permission = sub {return 'X'};

    # simulate user setting turned on
    local *IBEX::Drs::get_display_option = sub {return 'Y'};
    ok( !$mp->use_ccow(), 'use_ccow returns false with no permission' );

    # simulate site force setting turned off
    local *IBEX::Org::get_org_option = sub {return 'N'};
    ok( !$mp->use_ccow(), 'use_ccow returns false with no permission' );

    # simulate user my patients perm write
    local *IBEX::Drs::get_permission = sub {return 'W'};
    ok( $mp->use_ccow(), 'use_ccow returns true with permission' );
}

# test user_name
{
    # simulate initials
    local *IBEX::Drs::get_display_option = sub {return 'I'};
    is( $mp->user_name(), $drs->get_name(1), 'user_name() initials correct' );
    
    $mp->page('ibex05');
    is($mp->user_name(), $drs->get_name(1), 'user_name() initials on Display correct');    
    $mp->page('test');
    
    # simulate full name
    local *IBEX::Drs::get_display_option = sub {return 'N'};
    is( $mp->user_name(), $drs->get_name(0,1), 'user_name() name correct' );
    
    $mp->page('ibex05');
    is($mp->user_name(), $drs->get_name(0,1) . ' (' . $drs->get_name(1) . ')', 'user_name() on Display correct');
    $mp->page('test');
}

# test user_toolbar
ok( $mp->user_toolbar(), 'user_toolbar() returns html' );

# test get_header_user_name
isa_ok( $mp->get_header_user_name(), 'IBEX::RenderObject::Element', 'get_header_user_name() returns IBEX::RenderObject::Element' );

# test get_patient_bar
isa_ok( $mp->get_patient_bar(IBEX::Patient::HeaderBar->new()), 'IBEX::RenderObject::Element', 'get_patient_bar(IBEX::Patient::HeaderBar) returns IBEX::RenderObject::Element' );
ok( !$mp->get_patient_bar(), 'get_patient_bar() returns nothing for no patbar' );
$mp->patbar_params({});
ok( !$mp->get_patient_bar(), 'get_patient_bar() returns nothing for no aerial' );
$mp->patbar_params({'aerial'=>1});
isa_ok( $mp->get_patient_bar(), 'IBEX::RenderObject::Element', 'get_patient_bar() returns IBEX::RenderObject::Element' );
