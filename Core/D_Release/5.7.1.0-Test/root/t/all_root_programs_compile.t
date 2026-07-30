use strict;
use warnings;

use Test::More 'no_plan';
use Test::Compile;
use File::Find;

use_ok('TestMethods');

unlink 'fatal.log';

my $ROOT = get_root();
ok($ROOT, '$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my $ROOT_ROOT = get_root_root();
ok(opendir(ROOT, $ROOT_ROOT), '$ROOT opened');
closedir(ROOT);
ok($IBEX::DIR, 'Directory separator exists');
push(@INC, $ROOT_ROOT, $ROOT_ROOT.'TBuilder'.$IBEX::DIR.'lib');

my @modules;
my @scripts;

chdir '..';

find(\&find_modules, '.');
find(\&find_scripts, '.');


foreach my $drive ('A' .. 'Z') {
  my $path = $drive . ':/Apache24/bin';
  if (-d $path) {
    my $modules = $drive . ':/Apache24/modules';
    $ENV{'PATH'} .= ';' . join(';', $path, $modules);
    last;
  }
}

foreach my $drive ('A' .. 'Z') {
  my $path = $drive . ':/Apache22-interfaces/bin';
  if (-d $path) {
    my $modules = $drive . ':/Apache22-interfaces/modules';
    $ENV{'PATH'} .= ';' . join(';', $path, $modules);
    last;
  }
}

my $compiler = Test::Compile->new();

for my $module (@modules) {
  ok($compiler->pm_file_compiles($module), $module . " should compile as a module");
}

for my $script (@scripts) {
  ok($compiler->pl_file_compiles($script), $script . " should compile as a script");
}

unlink 'fatal.log';

exit(0);


sub find_modules {
  my $file = $File::Find::name;
  
  # If it isn't .pm we don't want it.
  return unless ($file =~ /\.pm$/);
  
  # There are missing dependencies for these libraries
  return if ($file =~ /RESTAPI/);
  
  # skip test directory
  return if ($file =~ /\/t\//);
  
  # Trim leading ./
  $file =~ s/^\.\///;
  
  push @modules, $file;
}

sub find_scripts {
  my $file = $File::Find::name;
  
  # If it isn't .pl .ibx or .mpex we don't want it.
  return unless ($file =~ /\.(pl|ibx|mpex)$/);
  
  # skip test directory
  return if ($file =~ /\/t\//);
  
  # Trim leading ./
  $file =~ s/^\.\///;
  
  push @scripts, $file;
}
