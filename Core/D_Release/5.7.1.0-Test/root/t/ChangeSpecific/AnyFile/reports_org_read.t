#################################################################
#                                                               #
#                    reports_org_read.t                         #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core reports files are not pulling org table     #
#   information necessary for report features like the enter    #
#   and display drop downs.                                     #
#                                                               #
#   R. Rarey  01/27/2010                                        #
#                                                               #
#################################################################

use Test::More tests => 3;
use strict;
use_ok('TestMethods');
use_ok('IBEX::DB');

my $DB = IBEX::DB->create();
my $ROOT = $DB->select_row("SELECT root FROM org WHERE site=1")->{'root'};

my (@list, @files, %failures);
if (@ARGV) {
  @files = @ARGV;
} else {
  @files = get_file_list($ROOT);
}
@files = grep { /rep.*\.(?:ibx|mpex)$/ } @files;

foreach my $file (@files) {
  chomp($file);

  open(F, $file);
  my @lines = <F>;
  close(F);
  my @newlines;
  foreach (@lines) {
    next if (/^\s*#/);
    my @sublines = split(/;/, $_);
    foreach my $s (@sublines) {
      next if ($s =~ /^\s*#/);
      if ($s =~ /ibexinit/ && $newlines[-1] =~ /=\s*$/) {
        $newlines[-1] .= $s;
      } else {
        push(@newlines, $s);
      }
    }
  }
  @lines = @newlines;

  next unless (grep { /enter_and_display_dropdowns|lib19_dropdown/ } @lines);

  my @need_cols = qw(opts gotrx gotmeds scanroot);
  my ($four_param_init, $MP_var, @org_read, @org_reads, @missing, $in_select);
  foreach (@lines) {
    if (/ibexinit\s*\(/) {
      my ($assign, $init) = split(/\s*=\s*/, $_);
      $assign =~ s/^\s*\w+\s*\(\s*//;
      $assign =~ s/\s*\)\s*$//;
      my @vars = split(/\s*,\s*/, $assign);
      if (@vars == 4) {
        $MP_var = $vars[-1];
      }
    }
    if (/SELECT /i) {
      if ($in_select) {
        @org_read = ();
      } else {
        $in_select = 1;
      }
    }
    if (/ FROM ORG/i) {
      push(@org_read, $_);
      my $sql = join('', @org_read);
      $sql =~ tr/ / /s;
      push(@org_reads, $sql);
      @org_read = ();
      $in_select = 0;
    }
    push(@org_read, $_) if $in_select;

    # IBEX::MasterPage's org() routine
    if ($MP_var && /\Q$MP_var\E\s*\-\>\s*org(?:\(\))?/) {
      @org_reads = (join(',', @need_cols));
      last;
    }
  }

  next unless @org_reads;
  my $org_sql = (sort { length($b) <=> length($a) } @org_reads)[0];

  if ($org_sql !~ /\s+\*\s+/) {
    foreach(@need_cols) {
      push(@missing, "org.$_") if ($org_sql !~ /\b$_\b/i);
    }
  }

  $failures{$file} = \@missing if @missing;
}

unless(ok(!%failures, "All reports are pulling necessary org table columns")) {
  diag("  Reports and missing org table columns:");
  foreach my $file (sort {lc $a cmp lc $b} keys (%failures)) {
    diag("    Report: $file (" . get_file_description($file) . ")" . vss_last_modified($file, 1));
    foreach my $failure (@{$failures{$file}}) {
      diag("      $failure");
    }
  }
}