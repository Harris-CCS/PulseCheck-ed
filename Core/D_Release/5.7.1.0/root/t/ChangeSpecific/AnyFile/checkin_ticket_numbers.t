# Make sure recently-changed files have a ticket number, NTR, or
# "testing" in the comment. This test expects command line arguments
# consisting of full paths to a list of files to test.

use strict;
use Test::More 'no_plan';
use_ok('TestMethods');

# Examine each file in list
foreach my $file (@ARGV) {
  next unless $file =~ /\.(?:css|gra|ibx|js|mpex|pl|pm|t|tmpl)$/i;
  my $info = vss_file_info($file);
  next unless exists $info->{'comment'};
    
  my $comment = $info->{'comment'};
  my $match;
  my $test_name = 'Comment is valid';
  my $failure_desc = 'is missing a ticket number or explanation for lack of a ticket number';
  if ($comment =~ /PC\s*\-?\s*\d+/i) {
    $match = 1;
    my @matches = ($comment =~ /PC\s*\-?\s*\d+/ig);
    if (@matches > 1) {
      $test_name = 'Comment contains only one JIRA ticket number';    
      $failure_desc = 'has only one ticket number specified in checkin comment';
      $match = 0;
    }
  } elsif ($comment =~ /NTR/i             || $comment =~ /test(?:ing)?/i || 
           $comment =~ /^Perltidybot/i    || $comment =~ /no ticket/i    ||
           $comment =~ /branch of.+from/i || $comment =~ /^\s*rollback/i ||
           $comment =~ /Merging \/\/.+ to /) {
    $match = 1
  }
  unless(ok($match, 'Comment is valid')) {
    diag($file . vss_last_modified($file, 1) . ' ' . $failure_desc);
    diag("Current comment: $comment");       
  }
}
