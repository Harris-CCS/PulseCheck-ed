# Automated test to find use of IBEX::Grid_field objects and spot
# code that is attempting to do substrings on one of these objects, do
# string comparisons on the object, do direct string assignments on the
# object, pass an IBEX::Grid_field object to a routine known to expect
# a string, or use IBEX::Grid_field objects in an incorrect way that
# typically pops up after a screen is converted to use them.
# All of which are very likely to yield unexpected results and Polar
# Bear sightings.
#
# R. Rarey  05/11/2009

use Test::More 'no_plan';
use strict;
use_ok('PPI');

use_ok('TestMethods');

# Look for instances of these objects
my @packages = ('IBEX::Permission', 'IBEX::OrgOptions');

my @files;
my @expect_scalars = (
  'lib19_dropdown',
);

my $subs_regex = '(?:' . join('|', map { quotemeta } @expect_scalars) . ')';

unless (@ARGV) {
  @files = get_file_list( get_root() );
} else {
  @files = @ARGV;
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

my %bad;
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
    diag("$@") if ($@);
    next;
  }

  foreach my $pkg (@packages) {
    my $use_grid_field_nodes = $Document->find(
      sub {
        $_[1]->isa('PPI::Statement::Include') && $_[1]->statement() =~ /\Q$pkg/;
      }
    );

    # Code is not using IBEX::Grid_field objects
    next unless (ref($use_grid_field_nodes) eq ref []);

    my $assignment_nodes = $Document->find(
      sub {
        $_[1]->isa('PPI::Node') &&
        $_[1]->content() =~ /\Q$pkg/ &&
        $_[1]->content() =~ /new/;
      }
    );

    # Couldn't find nodes creating an IBEX::Grid_field object
    next unless ref $assignment_nodes eq ref [];

    my ($assignment_variable, @more_assignments);
    foreach(@{$assignment_nodes}) {
      $_->prune( 'PPI::Token::Whitespace' );
      my $i = 0;
      my @children = $_->children();
      foreach(@children) {
        if ($_->content() eq 'new' && ((defined $children[$i + 2] && $children[$i + 2]->content() eq ';') || 
                                       (defined $children[$1 + 1] && $children[$i + 1] eq ';'))) {
          my $var = $children[$i-4]->content();
          my $match = ($pkg =~ /Permission/) ? 'gri?d' : 'opt(?:ion)?s?';
          if (join('', @children[$i .. $i+5]) =~ /$match/i) {
            $assignment_variable = $var unless $assignment_variable =~ /\S/;
            $assignment_variable = '' if $assignment_variable =~ /\[?\d+\]?/;
          } else {
            push(@more_assignments, quotemeta($var));
          }
        }
        $i++;
      }
    }

    # Couldn't find an assignment variable
    next unless $assignment_variable =~ /^\$/;

    my $usage_nodes = $Document->find(
      sub {
        $_[1]->isa('PPI::Node') &&
        $_[1]->statement() =~ /\Q$assignment_variable/;
      }
    );

    my $valid_assignments = '(?:' . join('|', @more_assignments) . ')';
    USAGE: foreach(@{$usage_nodes}) {
      next if $_->content() =~ /\Q$pkg\E\W{2,}/;
      next unless $_->content() =~ /\Q$assignment_variable\E\W?/;

      my @children = $_->children();
      foreach(@children) {
        next unless $_->content() =~ /\Q$assignment_variable\E\W/ || $_->content() =~ /\(\s*(['"])?U\1\s*\)/;

        if (
             # Substringing on IBEX::Grid_field object
             !unlike($_->content(),
                     qr/substr\W*\Q$assignment_variable/,
                     "No substrings on $assignment_variable"
                    )
             ||

             # Assigning a non-IBEX::Grid_field object variable to a variable
             # used as an IBEX::Grid_field object
             (@more_assignments ?
               ($_->content() =~ /\Q$assignment_variable\E\s*=/ ?
                 !like($_->content(),
                       qr/\Q$assignment_variable\E\s*=.*$valid_assignments/,
                       "No string assignments to $assignment_variable"
                      ) : 0) :
               (!unlike($_->content(),
                        qr/\Q$assignment_variable\E\s*=\s*/,
                        "No string assignments to $assignment_variable"
                       )
               )
             )
             ||

             # Doing an eq/ne check on an IBEX::Grid_field object
             ($_->content() !~ /ref.+\Q$assignment_variable/ ?
               (!unlike($_->content(),
                        qr/\Q$assignment_variable\E\s*(?:\Wne\W|\Weq\W)/,
                        "No eq/ne evaluations on $assignment_variable"
                       )
               ) : 0)
             ||

             # Calling a subroutine that expects a string, but
             # passing it an IBEX::Grid_field object
             !unlike($_->content(),
                     qr/$subs_regex.+\Q$assignment_variable\s*[^-]/,
                     "$assignment_variable not being sent to subroutines expecting a scalar"
                    )

             ||

             # Trying to do a wlr('U') call based on the assignment variable.
						 # Since an object is always returned from the constructor, this
						 # check does not work properly.
             !unlike($_->content(),
                     qr/\(\s*(['"])?U\1\s*\)/,
                     "$assignment_variable not being used in wlr('U') call"
                    )
           ) {

          diag("$file appears to be performing string operations on $pkg object in $assignment_variable");
          last USAGE;
        }
      }
    }
  }
}
