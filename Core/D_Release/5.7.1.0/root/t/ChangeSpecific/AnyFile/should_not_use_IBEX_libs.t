#######################################################################
##                                                                   ##
##               should_not_use_IBEX_libs.t                          ##
##                                                                   ##
##     Tests proper use IBEX::lib in .ibx, .mpex and .pm files       ##
##                                                                   ##
#######################################################################
use strict;
use lib '..';

use File::Basename;

use Test::More qw(no_plan);

use_ok('TestMethods');
# Get the 'ROOT' information from the database
our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

# Create a list of files we don't want this to check
# All files should be using die_handler
# If a file is still using lib40, we'll assume it should (for now)
# lib09 is weird in the way it has a package called "main" that is
#   meant for 2.x code, but isn't in the list of 2.x files.  We will
#   just kind of hope files using lib09 really need it.
my @libs_to_skip = qw(die_handler lib40 lib09.ibx lib41.pm);

my @skip_subdirs = qw(DDS);

# gather all the packages from the $ROOT\root directory libraries
my (%ROOT_packages, %lib_global_subs, %subs_library);

$ROOT_packages{'FORMULARY'}{'lib05.ibx'} = 1;
$ROOT_packages{'DRUG'}{'lib05.ibx'} = 1;
$ROOT_packages{'DRUGID'}{'lib05.ibx'} = 1;
$ROOT_packages{'ALG_MED'}{'lib05.ibx'} = 1;
$ROOT_packages{'DRUG::DISPLAY'}{'lib51.pm'} = 1;
$ROOT_packages{'DRUG::SEARCH'}{'lib51.pm'} = 1;

opendir my $DIR, "$ROOT/root";
foreach my $file (grep { /^lib\d+\.(?:pm|ibx)$/ } readdir $DIR) {
  open my $FILE, "$ROOT/root/$file";
  my @libsubs;
  my $no_more_globals;
  foreach (<$FILE>) {
    next if /^\s*\#/;
    if (/package\s+(?:IBEX::)?([\w:]*)\s*;/) {
      $ROOT_packages{$1}{$file} = 1;
      $no_more_globals = 1;
    } elsif (/^\s*\*\w+\s*=\s*\\&IBEX::((\w+(::)?)+);/) {
      $ROOT_packages{$1}{$file} = 1;
    } elsif (/^\s*\*IBEX::((?:\w+(?:::)?)+)::\w+\s*=\s*\*IBEX::((?:\w+(?:::)?)+)::\w+;/) {
      $ROOT_packages{$1}{$file} = 1;
      $ROOT_packages{$2}{$file} = 1;
    }
    unless ($no_more_globals) {
      if (/^\s*sub\s+(\w+)\s*/) {
        push @libsubs, $1;
        $subs_library{$1} = $file;
      }
    }
  }
  $lib_global_subs{$file} = join '|', @libsubs;
  close $FILE
}
closedir $DIR;


# gather all the packages from the $ROOT\root\IBEX directory libraries
my %IBEX_packages;
load_IBEX_packages("$ROOT/root", 'IBEX', \%IBEX_packages);

my (@errors, $file_directory, @two_x_files);
if (@ARGV) {
  @two_x_files = get_2x_files($ROOT);
  foreach my $file (@ARGV) {
    (undef, $file_directory) = fileparse($file);
    check_files($file);
  }
}
else {
  $file_directory = $ROOT . 'root\\';
  my @root_files = get_file_list($ROOT);
  @two_x_files = get_2x_files($ROOT);
  check_files(@root_files);
}



my %files_libs_used;
sub check_files {
  foreach my $file (@_) {
    next if grep { $file =~ /\Q$_\E[^\.]/ } @ skip_subdirs;
    next if $file =~ /(?:apache|site)/ || $file !~ /\.(?:ibx|mpex|pm)$/ || grep { $file =~ /\Q$_/ } @libs_to_skip;
    my $file_tr = $file;
    $file_tr =~ tr/\\//s;
    next if grep { $_ eq $file_tr; } map { $_ =~ tr/\\//s; $_; } @two_x_files;
    my (%has_package, %IBEX_package, %library_used, $lib_reg_ex);

    my $delete_them = sub {
      foreach my $pkg (@_) {
        if (delete $library_used{$pkg}) {
          push @{$files_libs_used{$file}}, $pkg;
        }
        elsif (delete $IBEX_package{$pkg}) {
          push @{$files_libs_used{$file}}, "IBEX::$pkg";
        }

        if (exists $ROOT_packages{$pkg}) {
          foreach my $lib (keys %library_used) {
            if (exists $ROOT_packages{$pkg}{$lib}) {
              delete $library_used{$lib};
              push @{$files_libs_used{$file}}, $lib;
            }
          }
        }
      }
    };

    open my $FILE, $file or diag("$file does not exist!");
    foreach (<$FILE>) {
      next if $_ =~ /^\s*\#/; # skip comment lines
      last if $_ =~ /^__END__/;

      if (/(?:require|use)\s*['"](lib\d+\.(ibx|pm))/) {
        $library_used{$1} = 1;
        my @subs = grep { /\S/ } @lib_global_subs{keys %library_used};
        $lib_reg_ex = '(' . (join '|', @subs) . ')' if @subs;
        $lib_reg_ex = qr/$lib_reg_ex/;
      }
      elsif (/(?:use|require) (lib\d+)/) {
        $library_used{"$1.pm"} = 1
      }
      elsif (/^\s*package\s+IBEX::((\w+(::)?)+);/) {
        $has_package{$1} = 1;
      }
      elsif (/use\s+IBEX::((\w+(::)?)+)\s*;/) {
        $IBEX_package{$1} = 1;
      }
      elsif (/new\s+(?:IBEX::)?((\w+(::)?)+)\s*[\(;]/) {
        $delete_them->($1);
      }
      else {
        ##capture the ones calling methods in the form IBEX::package::method
        while (/(?:IBEX::)?((\w+(::)?)+)::\w+\s*[^:\b]/g) {
          $delete_them->($1);
        }

        ##capture the ones in the form IBEX::package->method
        while (/(?:IBEX::)((\w+(::)?)+)->/g) {
          $delete_them->($1);
        }

        ##capture the variables $IBEX::package::variable
        while (/[\$&]IBEX::((\w+(::)?)+)::\w+/g) {
          $delete_them->($1);
        }

        if ($lib_reg_ex) {
          while ($_ =~ /$lib_reg_ex/g) {
            $delete_them->($subs_library{$1});
          }
        }
      }
    }
    close $FILE;

    $delete_them->(@libs_to_skip);

    foreach my $unused ((map { "IBEX::$_" } keys %IBEX_package), keys %library_used) {
      unless(ok(0, "$unused is not needed by $file")) {
        diag("$file" . vss_last_modified($file, 1) . " should not be using $unused");
      }
    }
  }
}

sub load_IBEX_packages {
  my ($root, $dir, $list) = @_;

  opendir my $DIR, "$root/$dir";
  foreach my $file (readdir $DIR) {
    next if $file =~ /^\./;
    if (-d "$root/$dir/$file") {
      load_IBEX_packages($root, "$dir/$file", $list);
    }
    else {
      open my $FILE, "$root/$dir/$file";
      foreach (<$FILE>) {
        next if /^\s*\#/;
        if (/package\s+IBEX::([\w:]*)\s*;/) {
          push @{$list->{$1}}, $file;
        }
      }
      close $FILE;
    }
  }
  closedir $DIR;
}

sub convert_to_file {
  my $library = $_[0];
  $library =~ s/::/\\/g;
  $library .= '.pm' unless $library =~ /\.(?:pm|ibx)$/;
  return $file_directory . $library;
}