#Every once in a while we accidently use fnction prototypes in Perl by including a () after a sub declaration
#like:
# sub thing() {
#
#}
#
#instead of the correct:
#
#sub thing{
#
#}
#
#this is an accident that can cause Perl's funciton prototype logic to kick in an cause crashes.

use Test::More no_plan;
use_ok('TestMethods');

my $ROOT = get_root();

if (@ARGV) {
  @PROGS = @ARGV;
} else {
  @PROGS = get_file_list($ROOT);
}
@PROGS = grep { /\.(?:ibx|pm|pl|mpex)$/ } @PROGS;

if (@PROGS) {
  my $count = 0;
APROG:
  foreach my $acode (@PROGS) {
    if (open(F, $acode)) {
      $count++;
      my @code = grep !/^\#/, <F>;
      close(F);
      my $lc = 0;
      foreach my $aline (@code) {
        $lc++;
        if ($aline =~ m/^sub(?:\s+)(?:\w+)(?:\s*)\(/g) {
          my $pos = pos($aline);
          fail("$acode " . vss_last_modified($acode, 1) . " contains possible accidental function Perl prototype at approximately line $lc byte $pos");
          diag($aline);
          next APROG;
        }
      }
      ok(1, "no prototype in $acode");
    }
  }
}
