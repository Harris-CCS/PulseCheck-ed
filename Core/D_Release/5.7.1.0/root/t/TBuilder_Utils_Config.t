###
#	Tests if path configuration data can be 
#	read from the org table using the 
#	TBuilder::Utils::Config class
###

use strict;
use Test::More qw/no_plan/;

use TestMethods;
use TBuilder::Utils::Config;

my $cfg = test_object('TBuilder::Utils::Config',1);
ok(my $config = $cfg->get_config, 'get_config() returns data');

foreach my $path (keys %{$config}) {
    my $dir;
    ok($dir = $cfg->get_config($path), 'get_config('.$path.') returns '.$dir);
    is($dir, $config->{$path}, 'outputs match');
}
