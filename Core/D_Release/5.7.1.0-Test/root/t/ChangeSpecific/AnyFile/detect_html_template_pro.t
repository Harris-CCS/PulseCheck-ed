###########################################################
#
# detect_html_template_pro.t
#
# DESCRIPTION: LOOKS THROUGH ALL THE FILES IN \IBEX\ROOT
#              for 'HTML::Template::Pro' BEING USED AND
#              REPORTS THE RESULT.
#
###########################################################
use strict;
use Test::More qw(no_plan);
use_ok('TestMethods');

my (@files, @list);

if (@ARGV) {
	@files = @ARGV;
} else {
  my $root = get_root();
	@files = get_file_list($root);
}
@files = grep { /\.(?:ibx|pm|pl|mpex)$/ } @files;

# SEARCH THE FILES FOR "use HTML::Template::Pro"
# AND LOAD THE NAME OF THE FILE INTO A LIST TO
# BE PRINTED LATER
foreach my $file (@files) {
	if ( open CODE, "<$file" ) {
	  while(<CODE>) {
      if ( $_ =~ /use\s+HTML::Template::Pro/ ) {
        push @list, $file;
        last;
      }
    }
	  close CODE;
  } else {
    next;
  }
}

unless(ok(!@list, "No uses of HTML::Template::Pro found")) {
  diag("Found HTML::Template::Pro use in the following files:");
  foreach(@list) {
    diag("  $_" . vss_last_modified($_, 1));
  }
}