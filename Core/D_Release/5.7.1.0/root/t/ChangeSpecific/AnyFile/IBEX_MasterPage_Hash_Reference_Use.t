#################################################################
#                                                               #
#             IBEX_MasterPage_Hash_Reference_Use.t              #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core files are using IBEX::MasterPage objects    #
#   as hash references, which is no bueno.                      #
#                                                               #
#   R. Rarey  06/23/2011                                        #
#                                                               #
#################################################################

use strict;
use Test::More tests => 2;
use_ok('TestMethods');

# List of IBEX::MasterPage subroutines that will return objects that should
# not be used as hash references
my @object_returns = qw(org pat drs);

my (@files, %failures);
if (@ARGV) {
  @files = @ARGV;
} else {
  my $ROOT = get_root();
  @files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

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

  my ($masterpage_variable, %masterpage_objects, $in_subs);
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
    }

    # If we found the masterpage variable from ibexinit, look for uses of
    # it where the object return functions are called
    if ($masterpage_variable) {
      if(/(\$\w+)\s*=\s*\Q$masterpage_variable\E\s*\-\>\s*($checklist)\(?\)?[^-]/) {
        $masterpage_objects{$1} = 1;
      }
    }
  }
  foreach (@lines) {
    if (/^\s*sub\s+\w+/) {
      $in_subs = 1;
    }    
    # If get_all_fields is used on one of the objects and the return is being
    # stored, we don't need to worry about it anymore because it's back to
    # being a hash/hash reference
    foreach my $mp (keys %masterpage_objects) {
      if ($mp && (/\Q$mp\E\s*=\s*.+get_all_fields/ || ($in_subs && /my[ (]+\Q$mp\E\b/))) {
        delete $masterpage_objects{$mp};
      }
    }
  }
  foreach (@lines) {
    # Check for non-commented-out hash-reference uses of the masterpage
    # objects we found, and store them as failures.
    foreach my $mp (keys %masterpage_objects) {
      if ($mp && /\Q$mp\E\s*(\-\>)?\s*\{/ && !/#.+\Q$mp\E/) {
        $_ =~ s/^\s+//;
        push(@{$failures{$file}->{$mp}}, $_);
      }
    }
  }
  
  $in_subs = 0;
  %masterpage_objects = ();
  foreach (@lines) {
    if (/^\s*sub\s+\w+/) {
      $in_subs = 1;
    }

    # If we found the masterpage variable from ibexinit, look for uses of
    # it where the object return functions are called
    if ($masterpage_variable) {
      if(/(\$\w+)\s*=\s*\Q$masterpage_variable\E\s*\-\>\s*($checklist)\(?\)?[^-]/) {
        $masterpage_objects{$1} = 1;
      }
    }

    # If get_all_fields is used on one of the objects and the return is being
    # stored, we don't need to worry about it anymore because it's back to
    # being a hash/hash reference
    foreach my $mp (keys %masterpage_objects) {
      if ($mp && (/\Q$mp\E\s*=\s*.+get_all_fields/ || ($in_subs && /my[ (]+\Q$mp\E\b/))) {
        delete $masterpage_objects{$mp};
      }
    }

    # Check for non-commented-out hash-reference uses of the masterpage
    # objects we found, and store them as failures.
    foreach my $mp (keys %masterpage_objects) {
      if ($mp && /\Q$mp\E\s*(\-\>)?\s*\{/ && !/#.+\Q$mp\E/) {
        $_ =~ s/^\s+//;
        push(@{$failures{$file}->{$mp}}, $_);
      }
    }
  }    
}

unless(ok(!%failures, "All files are using IBEX::MasterPage variables properly")) {
  diag("  Files and possible incorrect uses of IBEX::MasterPage variables:");
  foreach my $file (sort {lc $a cmp lc $b} keys (%failures)) {
    diag("");
    my $description =  get_file_description($file);
    diag("    $file" . ($description =~ /\S/ ? " ($description)" : '') . vss_last_modified($file, 1));
    foreach my $variable (sort {lc $a cmp lc $b} keys (%{$failures{$file}})) {
      diag("      $variable:");
      foreach my $line (@{$failures{$file}->{$variable}}) {
        diag("        $line");
      }
    }
  }
}