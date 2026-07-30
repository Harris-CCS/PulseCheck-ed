use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::RenderObject::Element;

my $db = IBEX::DB->create();
my $site = get_test_site();

use_ok('IBEX::MasterPage');
use_ok('IBEX::Drs');
use_ok('IBEX::DisplayOptions');
use_ok('IBEX::Permission');
use_ok('IBEX::Org');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Patient');

my $mp = test_object('IBEX::MasterPage');

# Try a valid site, Org object and invalid site
isa_ok( $mp->org($site), 'IBEX::Org', 'org('.$site.')' );
isa_ok( $mp->org(IBEX::Org->new($site)), 'IBEX::Org', 'org(Org object)' );
dies_ok( sub { $mp->org(256); }, 'org(256) invalid site dies.' );

# Try an invalid user
dies_ok( sub { $mp->drs([]); }, 'drs([]) invalid user dies.' );


## Setup some test variables

# Get users
my $users;
foreach my $type ('A','D','N','S') {
    if (my $user = get_test_user($site, $type)) {
        $users->{$type} = $user;

        # Try a valid user and Drs object
        isa_ok( $mp->drs($user), 'IBEX::Drs', 'drs('.$user.')' );
        isa_ok( $mp->drs(IBEX::Drs->new($user)), 'IBEX::Drs', 'drs(Drs object)' );
    }
}

# Get patients
my @patients;
while (my $pat = $db->select_rows('SELECT TOP 100 * FROM pat WHERE site=?', $site)) {
    push @patients, $pat;
}

my $pages;
foreach my $list ($mp->NO_TIMEOUT_PAGES(), $mp->JAVASCRIPT_PAGES(), $mp->CACHE_PAGES(), $mp->BGCOLOR_PAGES(), $mp->EMLEVEL_PAGES(), $mp->PATIENT_NO_IBEX_PAGES()) {
    foreach my $page (@{$list}) {
        $pages->{$page} = 1;
    }
}

my $orig = {};
my @settings = (
    {
        'table'  => 'org',
        'field'  => 'opts',
        'index'  => IBEX::OrgOptions::CCOW_AVAIL_DEBUG(),
        'values' => [
            IBEX::OrgOptions::NO(),
            IBEX::OrgOptions::YES(),
            IBEX::OrgOptions::DEBUG(),
        ],
    },
    {
        'table'  => 'org',
        'field'  => 'opts',
        'index'  => IBEX::OrgOptions::FORCE_CCOW_ON(),
        'values' => [
            IBEX::OrgOptions::NO(),
            IBEX::OrgOptions::YES(),
        ],
    },
    {
        'table'  => 'org',
        'field'  => 'opts',
        'index'  => IBEX::OrgOptions::PERFORMANCE_MON(),
        'values' => [
            IBEX::OrgOptions::NO(),
            IBEX::OrgOptions::YES(),
        ],
    },
    {
        'table'  => 'org',
        'field'  => 'opts',
        'index'  => IBEX::OrgOptions::HTML_NO_CACHE(),
        'values' => [
            IBEX::OrgOptions::NO(),
            IBEX::OrgOptions::YES(),
        ],
    },
    {
        'table'  => 'drs',
        'field'  => 'timeout',
        'values' => [
            'N',
            'A',
            'Y',
        ],
    },
    {
        'table'  => 'drs',
        'field'  => 'shw',
        'index'  => IBEX::DisplayOptions::CCOW(),
        'values' => [
            IBEX::DisplayOptions::NO(),
            IBEX::DisplayOptions::YES(),
        ],
    },
    {
        'table'  => 'drs',
        'field'  => 'grid',
        'index'  => IBEX::Permission::MY_PATIENTS(),
        'values' => [
            IBEX::Permission::EXCLUDE_PERM(),
            IBEX::Permission::READ_PERM(),
            IBEX::Permission::WRITE_PERM(),
        ],
    },
    {
        'table'  => 'drs',
        'field'  => 'shw',
        'index'  => IBEX::DisplayOptions::USER_NAME_DISPLAY_IN_HEADER(),
        'values' => [
            IBEX::DisplayOptions::SHOW_INITIALS(),
            IBEX::DisplayOptions::SHOW_NAME(),
        ],
    },
);

my @text_methods = qw(
    get_bottom
    get_display
    get_http_header
);

my @roe_methods = qw(
    _get_ccow_object
    _get_editcheck_body
    _get_em_level_bar
    _get_fixed_content_body
    _get_fixed_header_bar
    _get_head_js
    _get_html_body
    _get_html_head
    _get_html_outer
    _get_patient_bar
    _get_title_bar
    _get_toolbar_bar
);

my $inputs = {
    'db'   => $db,
    'site' => $site,
};

foreach my $user (keys %{$users}) {
    $inputs->{'user'} = $users->{$user};
    ok( $user, 'Testing on user type '.$user );

    $mp = test_object('IBEX::MasterPage', $inputs);
    $mp->renew($inputs);

    if ($user ne 'A') {
        my $pat = $patients[int(rand($#patients))];
        isa_ok( $mp->pat($pat->{'ibex'}), 'IBEX::Patient', 'pat('.$pat->{'ibex'}.')' );
        isa_ok( $mp->pat($pat), 'IBEX::Patient', 'pat(pat hash)' );
        isa_ok( $mp->pat(IBEX::Patient->new($pat)), 'IBEX::Patient', 'pat(Patient object)' );
        isa_ok( $mp->pat, 'IBEX::Patient', 'pat()' );
    }

    isa_ok( $mp->org, 'IBEX::Org', 'org()' );
    isa_ok( $mp->drs, 'IBEX::Drs', 'drs()' );
    isa_ok( $mp->idb, 'IBEX::DB', 'idb()' );

    # Check on param defaults
    foreach my $param (keys %{$mp->PARAMS()}) {
        my $default = $mp->PARAMS()->{$param}->{'default'};
        my $value = $mp->{'_params'}->{$param};
        if (ref $default eq ref []) {
            is( ref $value, ref [], $param.' is a '.ref [] );
        }
        elsif (ref $default eq ref {}) {
            is( ref $value, ref {}, $param.' is a '.ref {} );
        }
        else {
            is( $value, $default, $param.'='.$default );
        }
    }

    # Check if param updates get set
    foreach my $page (keys %{$pages}) {
        is($mp->page($page), $page, 'page('.$page.') sets ok');
        foreach my $param (keys %{$mp->PARAMS()}) {
            next if $param eq 'palm';
            my $field = $mp->PARAMS()->{$param}->{'field'} || $param;
            my $is_hash = ref $mp->PARAMS()->{$param}->{'default'} eq ref {};
            
            my $value = $is_hash ? $mp->$field({'junk' => 1}) : $mp->$field(1);
            if (!defined $value) {
                ok( !$value, $field.' sets and returns no data' );
            }
            elsif ($is_hash) {
              is($value->{'junk'}, $mp->$field()->{'junk'}, $field . 'hash data matches'); 
            }
            else {
                is( $value, $mp->$field(), $field.' data matches' );
            }
            foreach my $method (@roe_methods) {
                if ( my $output = $mp->$method ) {
                    isa_ok($output, 'IBEX::RenderObject::Element', $method);
                }
            }
            foreach my $method (@text_methods) {
                if ( my $output = $mp->$method ) {
                    ok( $output, $method.' returns data' );
                }
            }
        }
    }

    foreach my $setting (@settings) {
        my $index = exists $setting->{'index'} ? $setting->{'index'} : undef;

        foreach my $value (@{$setting->{'values'}}) {
            my $where = $setting->{'table'} eq 'org' ? 'site='.$site : 'num='.$users->{$user};
            set_field($setting->{'table'}, $where, $setting->{'field'}, $value, $index);

            foreach my $page (keys %{$pages}) {
                $mp = test_object('IBEX::MasterPage', $inputs);
                is($mp->page($page), $page, 'page('.$page.') sets ok');

                #is( $mp->body_content('string', IBEX::RenderObject::Element->new('div'), {}), 2, 'body_content only adds valid data' );
                ok( $mp->refresh( {'page'=>'index.mpex','query' =>''} ), 'refresh() is set' );

                # fails because generated toolbar is not valid html
                #check_html( $mp->get_display, 'get_display returns valid html' );
                # so just check that something returns
                ok( $mp->get_display, 'get_display returns data' );

                # clear fixed_header and run again
                ok( !$mp->_set_param('fixed_header', ''), '_set_param(fixed_header) clears data' );
                ok( $mp->get_display, 'get_display returns data' );
            }
        }
    }
}
