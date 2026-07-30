####################################################################
#                                                                  #
#                    incorrect_glpage.t                            #
#                                                                  #
#   This program uses the Test::More module to determine if        #
#   any of the core .mpex, .ibx or .pm scripts are specifying an   #
#   incorrect first parameter to IBEX::AUTH::ibexinit (the $GLPAGE #
#   scalar).  $GLPAGE should be set to the name of the file        #
#                                                                  #
#   R. Rarey  04/07/2009                                           #
#                                                                  #
####################################################################

use Test::More 'no_plan';
use strict;

# Get the 'ROOT' information from the database
use_ok('TestMethods');
our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @files;
if (@ARGV) {
  @files = @ARGV;
} else {
  @files = get_file_list($ROOT);
}
@files =  grep { /\.(ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
foreach (@files) {

  next if (/ibex6h|lib40|houston_r|site06|sitehand06/);

  my $file = $_;
  open(F, $_);
  my @lines = <F>;
  close(F);

  my $match = $_;
  $match =~ s/\..+$//;

  my $GLPAGE;
  foreach(@lines) {
    if (/ibexinit\s*\(\s*['"]?([^'",]+)['"]?\s*\,?\s*/) {
      $GLPAGE = $1;
      $GLPAGE =~ s/\..+$//;
      next if $GLPAGE =~ /^\$/;
      unless(like($match, qr/\Q$GLPAGE\E$/i, "\$GLPAGE '$GLPAGE' looks correct")) {
        diag("\$GLPAGE is incorrect for $file" . vss_last_modified($file, 1));
      }
      last;
    }
  }
}
