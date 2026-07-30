#################################################################
#                                                               #
#             IBEX_MasterPage_Invalid_get_field.t               #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core files are using get_field in                #
#   IBEX::MasterPage objects to request database column values  #
#   that do not exist.                                          #
#                                                               #
#   This test currently does not check things like              #
#     my $pat = $MP->pat->get_all_fields()                      #
#     my $lname = $pat->{'lnme'}                                #
#                                                               #
#   But I suppose it could in the future.                       #
#                                                               #
#   R. Rarey  12/29/2011                                        #
#                                                               #
#################################################################

use strict;
use Test::More tests => 3;
use_ok('IBEX::DB');
use_ok('TestMethods');

# List of IBEX::MasterPage subroutines that will return objects that should
# not be used as hash references
my @object_returns = qw(org pat drs);

my (@files, %failures, %valid_columns);
if (@ARGV) {
  @files = @ARGV;
} else {
  my $ROOT = get_root();
  @files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

my $DB = IBEX::DB->create();
foreach my $tbl (@object_returns) {
  my $res = $DB->select_row("SELECT * FROM $tbl");
  if ($tbl eq 'pat') {
    my $res2 = $DB->select_row("SELECT * FROM hst");
    @{$res}{keys %{$res2}} = values %{$res2};
    
    ## also check the adr table, since it's joined to pat/hst in the select
    $res2 = $DB->select_row("SELECT * FROM adr");
    @{$res}{keys %{$res2}} = values %{$res2};
  }
  $valid_columns{$tbl} = $res;
}

my $checklist = join('|', @object_returns);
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

  my ($masterpage_variable, %masterpage_objects, $in_subs, %renamed_columns);
  foreach (@lines) {
    if (/ibexinit\s*\(/) {
      my ($assign, $init) = split(/\s*=\s*/, $_);
      $assign =~ s/^\s*\w+\s*\(\s*//;
      $assign =~ s/\s*\)\s*$//;
      my @vars = split(/\s*,\s*/, $assign);
      if (@vars == 4) {
        $masterpage_variable = $vars[-1];
      }
    } elsif (/^\s*sub\s+\w+/) {
      $in_subs = 1;

    # TODO: This could be better. Looking for columns that are renamed in SQL,
    # but this could match outside of SQL. It is also attempting to store
    # variable concatenation because we can't know what column it is making
    # and a later check avoids reporting these types of things as failures.
    } elsif (/((\$\w+\s*\.\s*['"])?\s*\w+)\s+as\s+(\w+)/i && !/^\s*#/) {
      $renamed_columns{$3} = $1;
    }

    # If we found the masterpage variable from ibexinit, store instances of the
    # return variable for a checklist method, as well as instances of checklist
    # method->get_field() calls.
    if ($masterpage_variable) {
      if(/(\$\w+)\s*=\s*\Q$masterpage_variable\E\s*\-\>\s*($checklist)(?:\(.+\))?[^-]?/) {
        my $variable = $1;
        my $method = $2;
        $masterpage_objects{$variable} = $method;
      } elsif (/\Q$masterpage_variable\E\s*\-\>\s*($checklist)(?:\(.+\))?\s*->\s*get_field/) {
        my $method = $1;
        my $variable = $1;
        $masterpage_objects{$variable} = $method;
      }

      # Check get_field uses, storing failures and their reasons
      foreach my $mp (keys %masterpage_objects) {
        next unless ($mp && (/\Q$mp\E\s*->\s*get_field\(\s*['"](\w+)["']\s*\)/));
        my $column = $1;
        unless (exists $valid_columns{$masterpage_objects{$mp}}->{$column} ||
                (exists $renamed_columns{$column} && exists $valid_columns{$masterpage_objects{$mp}}->{$renamed_columns{$column}})) {
          next if ($renamed_columns{$column} =~ /\$/);
          $_ =~ s/^\s+//;
          my $tbl = $masterpage_objects{$mp};
          $tbl .= '/hst' if ($tbl eq 'pat');
          push(@{$failures{$file}->{$mp}}, {
            'line' => $_,
            'msg'  => "Column '$column' does not exist in ibex..$tbl DB table",
          });
        }
      }
    }
  }
}

unless(ok(!%failures, "All files are using get_field on IBEX::MasterPage variables properly")) {
  diag("  Files and possible incorrect uses of get_field in IBEX::MasterPage variables:");
  foreach my $file (sort {lc $a cmp lc $b} keys (%failures)) {
    diag("");
    my $description =  get_file_description($file);
    diag("    $file" . ($description =~ /\S/ ? " ($description)" : '') . vss_last_modified($file, 1));
    foreach my $variable (sort {lc $a cmp lc $b} keys (%{$failures{$file}})) {
      diag("      $variable:");
      foreach my $failure (@{$failures{$file}->{$variable}}) {
        diag("        $failure->{'line'}");
        diag("        ($failure->{'msg'})");
      }
    }
  }
}