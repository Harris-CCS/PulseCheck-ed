# Examine core ibex/rep code and report subroutines that appear to be unused
# by the code. In the future this test could be expanded to include unused
# subroutines in core libraries

use Test::More tests => 2;
use strict;
use_ok('TestMethods');

my @files =
  grep { /(?:ibex|rep)\d+\.(?:ibx|mpex)$/ }
  ((@ARGV) ? @ARGV : get_file_list(get_root()));
my @list;

foreach my $file (@files) {
	next unless -e $file;
	chomp;

  open(F, $file);
  my @lines = <F>;
  close(F);
  my @newlines;
  foreach (@lines) {
    next if (/^\s*#/);
    my @sublines = split(/;/, $_);
    foreach my $s (@sublines) {
      next if ($s =~ /^\s*#/);
      push(@newlines, $s);
    }
  }
  @lines = @newlines;

  my %sub_names;
  foreach(grep { /^\s*sub\s+\w+/ } @lines) {
    $sub_names{$1}++ if (/sub\s+(\w+)/);
  }
  next unless %sub_names;

  foreach my $line (@lines) {
    foreach(keys %sub_names) {
      if ($line =~ /&$_\s*;?/ ||
          $line =~ /$_\s*\(/  ||
          $line =~ /sort\W+$_/
         ) {
        delete $sub_names{$_};
      }
    }
  }

  if (keys %sub_names) {
    push(@list, {'file' => $file, 'sub_list' => [sort { lc $a cmp lc $b } keys %sub_names]});
  }
}

# If there are unused subroutines found
if (!(ok((@list==0),"No unused subroutines found"))) {
  diag("  Possible unused subroutines:");

  foreach my $entry (@list) {
    diag("    $entry->{'file'}" . vss_last_modified($entry->{'file'}, 1) . ':');
    diag("    \t" . join(', ', (@{$entry->{'sub_list'}})));
  }
}
