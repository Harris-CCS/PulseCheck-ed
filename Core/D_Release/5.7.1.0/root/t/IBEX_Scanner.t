# Automated tests for IBEX::Scanner
use strict;

use Test::More 'no_plan';
use Test::Exception;
use TestMethods;
use_ok('IBEX::Scanner');
use_ok('Data::Dumper');

my $SITE = 255;
my $ROOT = get_root();

my $config = {
  'root' => $ROOT . 'foo',
  'site' => $SITE,
};

ok(!IBEX::Scanner->new($config), 'Could not create IBEX::Scanner object without valid $ROOT');

my $invalid_scanner = 'Foo scanner';
$config->{'root'} = $ROOT;
$config->{'scanner'} = $invalid_scanner;
ok(!IBEX::Scanner->new($config), 'Could not create IBEX::Scanner object with invalid scanner name supplied');

delete $config->{'scanner'};
ok(IBEX::Scanner->new($config), 'Created IBEX::Scanner object w/o scanner name, but valid $ROOT');

my $obj = IBEX::Scanner->new($config);
my @available_scanners = $obj->available_scanners();

if(!@available_scanners) {
  diag("No network scanner devices set up. Cannot continue testing.");
  exit; 
}

$config->{'scanner'} = $available_scanners[0];
ok(IBEX::Scanner->new($config), 'Created IBEX::Scanner object w/ valid scanner name');

foreach(@available_scanners) {
  is($obj->scanner($_), $_,  "scanner('$_') successful");
  
  my @resolutions = $obj->resolutions();
  ok(@resolutions,    "$_ resolutions() returned some supported resolutions");
  ok((!grep { /\D/ } @resolutions), "$_ resolutions() has no non-numeric entries");
  
  ok($obj->is_available($_), " is_available() returned true for known available scanner");
}

lives_ok(sub { $obj->acquire(); }, 'acquire() lives');
lives_ok(sub { $obj->acquire({'multi' => 1}); }, 'acquire() with $config lives');
 
ok(!$obj->is_available($invalid_scanner), "is_available() returned false for known invalid scanner");
my @new_available = $obj->available_scanners();
is_deeply(\@new_available, \@available_scanners, "Available scanners list remained the same");

my $cfg_file = $ROOT . '\\inc\\' . $SITE . '\\scanners.cfg';
my $cfg_scanner = $available_scanners[0];
my $cfg_command = "/UseScan2";
open my $cfg, '>', $cfg_file;
print $cfg
  "# This is a comment\n",
  "\n",
  "\n",
  "$cfg_scanner=$cfg_command|\n",
  "  # Another comment\n";
close $cfg;

$config->{'scanner'} = $available_scanners[0];
my $obj2 = IBEX::Scanner->new($config);
ok($obj2, 'Created another IBEX::Scanner object w/ valid scanner name');

my @new_available_scanners = $obj2->available_scanners();
is_deeply(\@new_available_scanners, \@available_scanners, "Available scanners list is the same with config file present");
is(keys %{$obj2->{'extra_commands'}}, 1, "Found expected number of entries in config structure");
is($obj2->extra_commands($cfg_scanner)->{'single'}, $cfg_command, "Scanner has extra commands from config file set properly");

my $obj3 = IBEX::Scanner->new($config);
is($obj3->extra_commands($cfg_scanner)->{'single'}, $cfg_command, "Extra commands can be retrieved immediately from new object");
is($obj3->extra_commands()->{'single'}, $cfg_command, "Extra commands are retrieved for set scanner when scanner name not provided");

delete $config->{'scanner'};
my $obj4 = IBEX::Scanner->new($config);
is($obj4->extra_commands()->{'single'}, '', "Extra commands request without provided or set scanner returned empty string");

unlink $cfg_file;