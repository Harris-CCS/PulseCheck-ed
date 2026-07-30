## input_sep_local_vrfy.t - Written by: Brad Harum
##
## This test program will verify that the input seperator
## $/ is locally defined within a program 'local $/;' properly
##
##

use Test::More no_plan;
use_ok('TestMethods');
my $ROOT = get_root();

my @FILES;
if (@ARGV) {
  @FILES = @ARGV;
} else {
  @FILES = get_file_list($ROOT);
}
@FILES = grep { /\.(?:ibx|mpex|lib|pm)$/i } @FILES;

if (@FILES) {
  my $exceplist = join('|', qw(lib01));
  for my $file (@FILES) {
    my ($filename, undef) = split(/\./, $file, 2);
    if ($filename =~ /(?:$exceplist)/i) {
      ok(1, 'Exception - test not applied to file ' . $file . ' 2.0 code');
      next;
    }

    my (%first, $second);
    open(FI, $file);
    my @FILE1 = <FI>;
    close FI;
    my $ctr = 0;
    my ($found1, $found2);

    for (@FILE1) {
      if ($_ =~ /(local\$\/|local\s*\$\/\s*)/) {
        $first{$ctr} = $_;
        substr($_, index($_, $1), length($1)) = '';
        push(@FILE2, $_);
        $found1 = 1;
        $ctr++;
        next;
      }

      push(@FILE2, $_);

      $ctr++;
    }

    $ctr = 0;
    for (@FILE2) {
      chomp;
      if ($_ =~ /(\$\/\s*\=)/) {
        $second{$ctr} = $_;
        $_ =~ s/$1//ig;
        $found2 = 1;
      }

      $ctr++;
    }

    if ($found1 && $found2) {
      my $result = _check_order(\%first, \%second);
      if ($result) {
        ok($result, 'Success - $/ defined locally for ' . $file);
      } else {
        ok($result, 'Failed  - $/ NOT defined locally for ' . $file);
      }
    } elsif ($found1 && !$found2) {
      ok(1, 'Success - local $/ defined properly for ' . $file);
    } elsif (!$found1 && $found2) {
      ok(0, 'Failed - Local $/ input seperator declaration failure for ' . $file);
    } elsif (!$found1 && !$found2) {
      ok(1, 'Success - local $/ not used in ' . $file);
    }

    @FILE1  = ();
    @FILE2  = ();
    %first  = ();
    %second = ();
  }
}

sub _check_order {

  my ($first, $second) = @_;
  my $low2 = 1000000;

  for my $key2 (keys %$second) {
    if ($key2 < $low2) {
      $low2 = $key2;
    }
  }
  my $low1 = 1000000;
  for my $key1 (keys %$first) {
    if ($key1 < $low1) {
      $low1 = $key1;
    }
  }

  if ($low1 < $low2) {
    return 1;
  } elsif ($low1 == $low2) {
    $first->{$low1} =~ /(local\$\/|local\s*\$\/\s*)/;
    my $index1 = index($first->{$low1}, $1);

    $first->{$low1} =~ /(\$\/\s*\=)/;
    my $index2 = index($first->{$low1}, $1);
    ($index1 < $index2) ? 1 : 0;
  } elsif ($low1 > $low2) {
    return 0;
  }

}
