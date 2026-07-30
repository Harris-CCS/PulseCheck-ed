#################################################################
#                                                               #
#                 single_quoted_variables.t                     #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   variables within single-quoted strings which then may not   #
#   be interpolated, leading to unexpected program behavior.    #
#                                                               #
#   R. Rarey  01/28/2010                                        #
#                                                               #
#################################################################

use Test::More tests => 5;
use strict;
use_ok('PPI');
use_ok('TestMethods');

my $ignore_files = join('|', qw(apache_deny_attack site hand ibex5c hlp));
my $ignore_files_regex = qr/(?:$ignore_files)/;

# Some files have content that generates false positives.  List those here.
# Each list item is evaluated as a quoted regex.
my %exceptions = (
  'ibex2d'          => ['$ROOT/inc/$SITE/'],
  'ibex3i'          => ['s/(\w+)/\u\L$1/g'],
  'ibex51'          => ['$LIMIT'],
  'lib02'           => ['$SOCK->close()'],
  'lib05'           => ['$AUTOLOAD'],
  'lib16'           => ['$AUTOLOAD'],
  'lib45'           => ['$field =~ '],
  'allergies'       => ['$arrange'],
  'currentmeds'     => ['$arrange'],
  'algMed'          => ['$arrange'],
  'tabs'            => ['\$\$IBEX\$\$'],
  'interfaceupdate' => ['IBEX $ROOT'],
  'rep17'           => ['$0.00'],
);

our $ROOT = get_root();
ok($ROOT, '$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @files;
unless (@ARGV) {
  @files = get_file_list($ROOT);
} else {
  @files = @ARGV;
}
@files = grep { /\.(?:ibx|pm|mpex)$/ && $_ !~ $ignore_files_regex } @files;

# Examine each file in list
my (%single_quoted_variables);
foreach my $file (@files) {
  my @fparts = (split(/[\\\/]+/, $file));
  my $fname = lc $fparts[-1];
  $fname =~ s/\..+$//;

  # Skip over .ibx extension files when they have been converted to .mpex
  if ($file =~ /\.ibx$/) {
    my $check = $file;
    $check =~ s/\.ibx$/.mpex/;
    next if grep { /\Q$check/ } @files;
  }

  my $Document;
  eval {
    $Document = PPI::Document->new($file);
  };
  if ($@ || !$Document) {
    diag("Could not create PPI::Document from $file");
    diag($@) if ($@);
    next;
  }

  my $single_quotes = $Document->find('PPI::Token::Quote::Single');
  next unless (ref($single_quotes) eq ref []);

  my @bad;
  foreach my $expr (@{$single_quotes}) {
    my $text = $expr->content();
    if ($text =~ /\$\w+'?$/ && $text !~ /\$\$\w/) {
    
      # See if this single-quoted string is a regular expression.  Skip
      # over it if it is.
      my $test_doc;
      eval {
        $test_doc = PPI::Document->new(\$text);
      };
      if ($@ || !$test_doc) {
        diag("Could not create PPI::Document from text '$text'");
        diag($@) if ($@);
        next;
      }

      my $re = $test_doc->find('PPI::Token::Regexp');
      if ((ref($re) ne ref []) || ($re->content() ne $text)) {

        # If this isn't in the exceptions list, mark it as bad
        unless(grep { $text =~ /\Q$_/ } @{$exceptions{$fname}}) {
          push(@bad, $text);
        }
      }
    }
  }

  $single_quoted_variables{$file} = \@bad if @bad;
}

# Result output
unless(ok(!%single_quoted_variables, "No variables found in single-quoted strings")) {
  foreach my $file (sort {lc $a cmp lc $b} keys (%single_quoted_variables)) {
    diag("  File:  $file (" . get_file_description($file) . ")" . vss_last_modified($file, 1));
    foreach(@{$single_quoted_variables{$file}}) {
      diag("      $_");
    }
  }
}
