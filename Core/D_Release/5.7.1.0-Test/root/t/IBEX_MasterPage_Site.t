use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::MasterPage::Constants;

my $db = IBEX::DB->create();
my $site = get_test_site();

set_field( 'org', "site=$site", 'opts', IBEX::OrgOptions::NO, IBEX::OrgOptions::PERFORMANCE_MON );
set_field( 'org', "site=$site", 'opts', IBEX::OrgOptions::NO, IBEX::OrgOptions::HTML_NO_CACHE );
set_field( 'org', "site=$site", 'opts', IBEX::OrgOptions::NO, IBEX::OrgOptions::DEFAULT_STYLE_SHEET );
set_field( 'org', "site=$site", 'opts', IBEX::OrgOptions::NO, IBEX::OrgOptions::CCOW_AVAIL_DEBUG );
set_field( 'org', "site=$site", 'opts', IBEX::OrgOptions::FOURTH_LEVEL, IBEX::OrgOptions::ED_STATES );
set_field( 'org', "site=$site", 'timeout', 100 );
set_field( 'org', "site=$site", 'refresh', 10 );

my $org_hash = $db->select_row('SELECT * FROM org WHERE site=?', $site);
my $org = IBEX::Org->new($org_hash);

use_ok('IBEX::MasterPage::Site');

my $mp = test_object('IBEX::MasterPage::Site');

# Set site
{
    local *IBEX::MasterPage::Site::find_site = sub {return $site};
    is( $mp->site(), $site, 'site() sets properly from find_site()' );
}
is( $mp->site($site), $site, 'site('.$site.') sets properly' );
is( $mp->site(), $site, 'site() gets properly' );

# Set org
isa_ok( $mp->org(), 'IBEX::Org', 'org()' );
isa_ok( $mp->org($site), 'IBEX::Org', 'org('.$site.')' );
isa_ok( $mp->org($org_hash), 'IBEX::Org', 'org(hash)' );
is( $mp->org($org), $org, 'org(IBEX::Org) returns IBEX::Org' );
is( $org->get_field('site'), $site, 'IBEX::Org has proper site' );
dies_ok( sub { $mp->org([]); }, 'org(array) dies' );

# test find_site
{
    local *IBEX::AUTH::cookietype = sub {return ('s', $site)};
    is( $mp->find_site(), $site, 'find_site() with cookie type s' );
    local *IBEX::AUTH::cookietype = sub {return ('x','x',$site)};
    is( $mp->find_site(), $site, 'find_site() with default cookie' );
}

{
    local *IBEX::MasterPage::Base::head_js = sub {return ()};
    local *IBEX::MasterPage::Base::onload_functions = sub {return ()};
    local *IBEX::MasterPage::Base::unload_functions = sub {return ()};

    # test pmonitor
    ok( !$mp->pmonitor(), 'pmonitor() returns false' );

    # test head_js
    ok( !$mp->head_js(), 'head_js() returns nothing' );

    # test onload_functions
    {
        local *IBEX::MasterPage::Site::refresh_function = sub {return ''};
        ok( !$mp->onload_functions(), 'onload_functions() returns nothing' );
        local *IBEX::MasterPage::Site::refresh_function = sub {return 'refresh()'};
        is( $mp->onload_functions(), 1, 'onload_functions() returns one function' );
    }

    # test unload_functions
    ok( !$mp->unload_functions(), 'unload_functions() returns nothing' );

    # simulate pmonitor on
    local *IBEX::Org::get_org_option = sub {return 'Y'};

    # test pmonitor
    ok( $mp->pmonitor(), 'pmonitor() returns true' );

    # test head_js
    ok( $mp->head_js(), 'head_js() returns data' );

    # test onload_functions
    ok( $mp->onload_functions(), 'onload_functions() returns functions' );

    # test unload_functions
    is( $mp->unload_functions(), 1, 'unload_functions() returns functions' );
}

# test no_cache
{
    local *IBEX::MasterPage::Base::no_cache = sub {shift;return shift};

    ok( !$mp->no_cache(), 'no_cache() returns false' );
    ok( $mp->no_cache(1), 'no_cache(1) returns true' );

    # simulate no_cache on
    local *IBEX::Org::get_org_option = sub {return 'Y'};
    ok( $mp->no_cache(), 'no_cache() returns true' );
}

# test refresh_function
# these refresh tests need to be revisted - they currently don't really test much
$mp->refresh({'page'=>'test','query'=>'0=0'});
$IBEX::AUTH::USER = 'test';
ok( $mp->refresh_function(), 'refresh_function() times out test page' );
$mp->refresh({'page'=>'ibex70','query'=>'0=0'});
ok( $mp->refresh_function(), 'refresh_function() does not time out ibex70' );
$mp->refresh({'page'=>'index.mpex','query'=>'0=0'});
like( $mp->refresh_function(), qr/index/, 'refresh_function() refreshes index' );

# ----------- Main charting board refresh/timeout start ----------------------------------
# No time out when there's no user logging in.
$IBEX::AUTH::USER = 0;
$mp->refresh({'page'=>'index.mpex','query'=>'0=0'});
unlike( $mp->refresh_function(), qr/ibex00/, 'refresh_function() times out index' );

# Time out when there's user loggin in
$IBEX::AUTH::USER = 'test';
$mp->refresh({'page'=>'index.mpex','query'=>'0=0'});
like( $mp->refresh_function(), qr/index/, 'refresh_function() times out index' );
# ----------- Main charting board refresh/timeout end -------------------------------------

# test style_num
is( $mp->style_num(), $mp->DEFAULT_STYLESHEET, 'style_num() returns default stylesheet' );
{
    local *IBEX::Org::get_org_option = sub {return 2};
    is( $mp->style_num(), 2, 'style_num() returns site stylesheet' );
}

# test timeout_page
$mp->page('ibex70');
ok( !$mp->timeout_page(), 'timeout_page() returns false for ibex70' );
$mp->page('test');
ok( $mp->timeout_page(), 'timeout_page() returns true for test page' );

# test toolbar_links
$mp->page('ibex23');
ok( !$mp->toolbar_links(), 'toolbar_links() returns nothing for login page' );
$mp->page('test');
ok( my @links = $mp->toolbar_links(), 'toolbar_links() returns array' );
isa_ok( $links[0], 'IBEX::RenderObject::Element', 'toolbar_links item' );

# test use_ccow
ok( !$mp->use_ccow(), 'use_ccow() returns false if site is not from cookie' );
{
    local *IBEX::MasterPage::Site::find_site = sub {return $site};
    ok( !$mp->use_ccow(), 'use_ccow() returns false for site turned off' );

    # simulate ccow yes
    local *IBEX::Org::get_org_option = sub {return IBEX::OrgOptions::YES};
    ok( !$mp->use_ccow(), 'use_ccow() returns false for no user' );
    ok( $mp->use_ccow(1), 'use_ccow(user) returns true for user' );

    # simulate ccow DEBUG
    local *IBEX::Org::get_org_option = sub {return IBEX::OrgOptions::DEBUG};
    $mp->page('ibex23');
    ok( $mp->use_ccow(), 'use_ccow() returns true for login page' );

}

# test get_em_level_bar
ok( !$mp->get_em_level_bar(), 'get_em_level_bar() returns nothing for login page' );
$mp->page('index');
ok( !$mp->get_em_level_bar(), 'get_em_level_bar() returns nothing for level 4' );
{
    my $cleanup_levels;
    unless ($db->select_row('select top 1 type from idx where type = ? and site = ?', 'ES', $site)->{'type'}) {
      my @em_levels = ({'id' => 'Bypass', 'name' => 'byp', 'misc2' => '000'},
                       {'id' => 'Level 1', 'name' => 'lev 1', 'misc2' => '001'},
                       {'id' => 'Level 2', 'name' => 'lev 2', 'misc2' => '002'},
                       {'id' => 'Level 3', 'name' => 'lev 3', 'misc2' => '003'},
                       {'id' => 'Level 4', 'name' => 'lev 4', 'misc2' => '004'},
                      );
        
      my $sql = "insert into idx(type,site,id,status,name,misc2) values ('ES', ?, ?,'A',?,?)";
      
      foreach (@em_levels) {
        $db->execute($sql, $site, $_->{'id'}, $_->{'name'}, $_->{'misc2'}); 
      }
      $cleanup_levels = 1;
    }
  
  
    my $em_level = IBEX::OrgOptions::THIRD_LEVEL;
    my $em_id = IBEX::MasterPage::Constants::EM_DISPLAY->{$em_level}->{'wording'};
    my $em_wording = 'ok';

    # simulate em level 3
    local *IBEX::Org::get_org_option = sub {return $em_level};

    set_field( 'idx', "site=$site and type='ES' and id='$em_id'", 'name', $em_wording );
    isa_ok( my $bar1 = $mp->get_em_level_bar(), 'IBEX::RenderObject::Element', 'get_em_level_bar()' );
    like( $bar1->get_html(), qr/Emergency State: $em_wording/, 'get_em_level_bar() contains wording' );

    set_field( 'idx', "site=$site and type='ES' and id='$em_id'", 'name', '' );
    isa_ok( my $bar2 = $mp->get_em_level_bar(), 'IBEX::RenderObject::Element', 'get_em_level_bar()' );
    like( $bar2->get_html(), qr/Emergency State: $em_id/, 'get_em_level_bar() contains wording' );
    
    if ($cleanup_levels) {
      $db->execute('delete from idx where type = ? and site = ?', 'ES', $site); 
    }
}

# test get_header_hospital_name
my $hosp_name = $org->get_field('name');
isa_ok( my $name = $mp->get_header_hospital_name(), 'IBEX::RenderObject::Element', 'get_header_hospital_name()' );
like( $name->get_html(), qr/$hosp_name/, 'get_header_hospital_name() has proper name' );
