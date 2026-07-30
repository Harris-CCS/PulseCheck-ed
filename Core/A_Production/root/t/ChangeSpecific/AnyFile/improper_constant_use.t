# Test to check constants in packages and report instances where
# constants appear to be used improperly in constant/global structures
# within the package.

use strict;
no strict 'refs';
no warnings;
use Test::More 'no_plan';
use TestMethods;

our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @files;
if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}

@files = grep { /\.pm$/ || /lib\d+\./ } @files;

#my $err = redirect_stderr();
my %bad_constants;
foreach my $file (@files) {
  next if ($file =~ /apache|lib27|test/);
  eval { no warnings; require $file; };
  next if $@;

  my @packages;
  open my $f, '<', $file;
  while(<$f>) {
    chomp;
    if (/^\s*package\s+(.+)\s*;/) {
      push(@packages, $1);
    }
  }
  close $f;
  foreach my $pkg (@packages) {
    my @constants = TestMethods::get_package_constants($pkg);
    next unless @constants;
    my %h = map { $_ => 1 } @constants;
    foreach my $c (sort { lc $a cmp lc $b } keys %h) {
      if ($c eq 'AUTOLOAD' || $c eq 'DESTROY') {
        next;
      }
      eval { $pkg->$c; };
      if ($@ && $@ =~ /AUTOLOAD|DESTROY/) {
        next;
      }
      next unless ref $pkg->$c eq ref {};
      foreach(keys %{$pkg->$c}) {
        if (exists $h{$_} && $pkg->can($_) && $pkg->$_ ne $_) {
          push(@{$bad_constants{$file}}, "Key '$_' in constant hash '$c' may expect to use package constant with value '" . $pkg->$_ . "'");
        }
      }
    }
  }
}

unless(ok(!%bad_constants, "No improper constant use found")) {
  foreach my $file (sort {lc $a cmp lc $b} keys (%bad_constants)) {
    diag("  File:  $file (" . get_file_description($file) . ")" . vss_last_modified($file, 1));
    foreach(@{$bad_constants{$file}}) {
      diag("      $_");
    }
  }
}