#
#===============================================================================
#
#         FILE:  IBEX_Override_get_override_display.t
#
#  DESCRIPTION:  Tests the get_ovverridde_display subroutine in IBEX/Override.pm
#
#===============================================================================

use strict;

use Test::More 'no_plan';
use Test::Exception;
use_ok('IBEX::Override');
use_ok( 'IBEX::DB' );

my $db = IBEX::DB->create();

my $over = IBEX::Override->new();
ok(ref $over eq 'IBEX::Override', "Able to create IBEX::Override object w/o params");

my $over = IBEX::Override->new(cs=>'1');
ok(ref $over eq 'IBEX::Override', "Able to create IBEX::Override object w/ missing params");
lives_ok(sub {$over->set_override_options()}, 'Can call set_override_options() w/o params');
lives_ok(sub {$over->set_override_options(1)}, 'Can call set_override_options() w/ missing params');
lives_ok(sub {$over->set_override_options(undef,'CB')}, 'Can call set_override_options() w/ missing params');
lives_ok(sub {$over->set_override_options(1,'CB')}, 'Called set_override_options w/ valid params');
my $override = $over->get_override_display();
ok($override =~ /action/, "get_override_display successful");
$over->{'overrides'} = [];
is($over->get_override(), undef, 'No override without overrides stored');
delete $over->{'override_object'};
$over->{'overrides'} = [];
is($over->get_override_display(), undef, 'No override display without overrides stored');

my $over = IBEX::Override->new(type=>'CB');
ok(ref $over eq 'IBEX::Override', "Able to create IBEX::Override object w/ missing params");

my $over = IBEX::Override->new(db=>$db, cs=>'1',type=>'CB');
ok(ref $over eq 'IBEX::Override', "Able to create IBEX::Override object");

my $override = $over->get_override_display('CareBridge');
ok($override =~ /action/, "get_override_display successful");

my $override_no_args = $over->get_override_display();
ok($override_no_args =~ /action/, "get_override_display successful");
