# Tests methods in parse_template_group

use strict;
use Test::More 'no_plan';
use_ok('IBEX::DB');
require_ok('lib34.ibx');

my $db = IBEX::DB->create();
my $ORG = $db->select_row("SELECT * FROM org WHERE site=1");
my $dir = join('\\', $ORG->{'root'}, 'inc', $ORG->{'nctcs'});

opendir INC, $dir;
my @groups = grep { /\.templategrp$/ } readdir(INC);
closedir INC;

foreach(@groups) {
  my $file = $dir . '\\' . $_;

  open my $f, '<', $file;
  my @content = <$f>;
  close $f;

  my %grouping = parse_template_group::read_group_file($file);
  foreach(keys(%grouping)) {
    is(ref($grouping{$_}), ref [], "Key '$_' points to a list");

    my @parse_results = @{$grouping{$_}};
    my @sorted_results = @parse_results;
    @sorted_results = sort { lc $a cmp lc $b } @sorted_results;
    is_deeply(\@parse_results, \@sorted_results, "Items sorted in proper order");
  }

  parse_template_group::write_group_file($file, \%grouping);
  my %new_grouping = parse_template_group::read_group_file($file);
  unless(is_deeply(\%grouping, \%new_grouping, "Rewrote group file content correctly")) {
    diag("Something went wrong here.  Restoring file backup");
    open my $f, '>', $file;
    print $f @content;
    close $f;
  }
}