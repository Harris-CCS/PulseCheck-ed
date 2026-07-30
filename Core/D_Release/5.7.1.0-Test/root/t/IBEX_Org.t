use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Org');

my $db = IBEX::DB->create();
my $site = get_test_site();

# Default test
my $org = test_object('IBEX::Org');

# Try again with a site sent in
$org = test_object('IBEX::Org', $site);

# Try again with an invalid site
dies_ok( sub { IBEX::Org->new(256) }, 'new with invalid site dies.' );

# Try again with a default site set
$IBEX::AUTH::USER_SITE = $site;
$org = test_object('IBEX::Org');

# Try again with an org hashref
my $lookup_org = $db->select_row('SELECT * FROM org WHERE site=?',$site);
$org = test_object('IBEX::Org', $lookup_org); 

# Check all the fields
foreach my $field (keys %{$lookup_org}) {
    is( $org->get_field($field), $lookup_org->{$field}, 'get_field('.$field.') returns correctly.' );
}

is( $org->get_all_fields(), $lookup_org, 'get_all_fields() returns correctly' );

# Check all of org->opts fields
isa_ok( $org->org_options(), 'IBEX::OrgOptions', 'org_options()' );
ok( !$org->get_org_option(), 'get_org_option() returns nothing.' );
for (my $i=0; $i<length($lookup_org->{'opts'}); $i++) {
    is( $org->get_org_option($i), substr($lookup_org->{'opts'}, $i, 1), 'get_org_option('.$i.') returns correctly.' );
}

isa_ok($org->org_options(1), 'IBEX::OrgOptions::Admin', 'org_options(1)');
isa_ok($org->org_options(1), 'IBEX::OrgOptions::Admin', 'org_options(1)');

# Check all of org->prtset fields
isa_ok( $org->print_settings(), 'IBEX::Print_settings', '_print_settings()' );
ok( !$org->get_print_setting(), 'get_print_setting() returns nothing.' );
for (my $i=0; $i<length($lookup_org->{'prtset'}); $i++) {
    is( $org->get_print_setting($i), substr($lookup_org->{'prtset'}, $i, 1), 'get_print_setting('.$i.') returns correctly.' );
}

$IBEX::AUTH::USER = 1;
my $gotmail = delete $lookup_org->{'gotmail'};
$org = test_object('IBEX::Org', $lookup_org); 
is($org->get_field('gotmail'), $gotmail, 'org lookup performed when gotmail is missing');

$IBEX::AUTH::USER = 1;
$lookup_org->{'gotmail'} = $gotmail;
delete $lookup_org->{'site'};
$org = test_object('IBEX::Org', $lookup_org); 
is($org->site, $site, 'org lookup used expected site number');