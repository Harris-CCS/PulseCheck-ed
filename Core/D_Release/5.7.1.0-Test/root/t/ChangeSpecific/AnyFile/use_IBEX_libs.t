#######################################################################
##                                                                   ##
##                         use_IBEX_libs.t                           ##
##                                                                   ##
##     Tests proper 'use IBEX::lib in .ibx, .mpex and .pm files      ##
##                                                                   ##
#######################################################################
use strict;
use Test::More tests => 4;

# Get the 'ROOT' information from the database
use_ok('TestMethods');
our $ROOT = get_root();;
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');


# Packages and defined constants that look like packages that need to be skipped
# The IBEX:: prefix does not need to be supplied
my %skips = (
  'DIR'     => 1,  # the constant definition for '\\';
  'LOGO'    => 1,  # an external package in the 'utils' directory
  'RULE'    => 1,  # an external package supplied and used by the Rules Engine
  'RULESET' => 1,  # an external package supplied and used by the Rules Engine
  'SDK'     => 1,  # there is no actual IBEX::SDK package, but a couple variables are set for it
);

# Create a list of files we don't want this to check,
# because they can set package variables or sub routines
# outside of the regular packages.
my @files_to_skip = qw(die_handler.pm die_handler_lib40.pm lib40.pm);

# Packages that originally came from lib40 and thus it is a problem
# if we find a 'use' of these packages along with a use of lib40 in
# a single program.
# Do not include the 'IBEX::' prefix.
my @from_lib40 = ('Time', 'Utils', 'AUTH', 'die_handler', 'Transaction', 'DB');

# Some files execute code to perform their exports and exports cannot be
# determined from parsing.  List those scripts and their package names here
my %dynamic_exports = (
  'lib03.ibx' => [
    'PostScript::Grid',
    'FDF',
    'FDF::RX',
    'FDF::Rx',
    'FLOWSHEET',
    'Flowsheet',
    'MAKE_TABLE_MARKUP',
    'MakeTableMarkup',
    'PATIENT_SUMMARY',
    'PatientSummary',
    'POSTSCRIPT',
    'PostScript',
    'POSTSCRIPT::BARCODE',
    'PostScript::Barcode',
    'POSTSCRIPT::TEMPLATE',
    'PostScript::Template',
    'PRINT',
    'Print',
    'PRINTERS',
    'Printers',
  ],
  'lib05.ibx' => [
    'Formulary',
    'FORMULARY',
    'DRUG_ID',
    'DrugID',
    'Drug',
    'DRUG',
    'AlgMed',
    'ALG_MED',
  ],
  'lib51.pm' => [
    'DRUG::DISPLAY',
    'DRUG::SEARCH',
  ],
);

# Store the packages in the hash where the package name is the selector and the containing file is in the value stored as an array
# gather all the packages from the $ROOT\root directory libraries
my %ROOT_packages;
foreach my $file (keys(%dynamic_exports)) {
  foreach my $pkg (@{$dynamic_exports{$file}}) {
    $ROOT_packages{$pkg} = [$file];
  }
}

opendir my $DIR, "$ROOT/root";
foreach my $file ( grep /lib\d*\.pm|lib\d*\.ibx/, readdir $DIR ) {
  open my $FILE, "$ROOT/root/$file";
  foreach ( <$FILE> ) {
    next if /^\s*\#/;
    if (/package\s+IBEX::([\w:]*)\s*;/) {
      push @{$ROOT_packages{$1}}, $file;
    } elsif (/^\s*\*\w+\s*=\s*\\&IBEX::((\w+(::)?)+);/) {
      push @{$ROOT_packages{$1}}, $file;
    } elsif (/^\s*\*IBEX::((?:\w+(?:::)?)+)::\w+\s*=\s*\*IBEX::((?:\w+(?:::)?)+)::\w+;/) {
      push @{$ROOT_packages{$1}}, $file;
      push @{$ROOT_packages{$2}}, $file;
    }
  }
  close $FILE
}
closedir $DIR;


# gather all the packages from the $ROOT\root\IBEX directory libraries
my %IBEX_packages;
load_IBEX_packages ( "$ROOT/root", 'IBEX', \%IBEX_packages );

my @errors;
if (@ARGV) {
  check_files(@ARGV);
}
else {
  check_files(get_file_list($ROOT));
}

ok ( ! @errors, "IBEX package 'use <package>;' definitions" );
foreach ( @errors ) {
  diag($_);
}


sub check_files {
  foreach my $file (@_) {
    chomp;
    next if $file =~ /(?:apache|site)/ || $file !~ /\.(?:ibx|mpex|pm)$/ || grep { $file =~ /\Q$_/ } @files_to_skip;
    my ($use_ibex40, %has_package, %IBEX_package, %package_used, %library_used);
    my ($check_file) = reverse(split(/[\\\/]+/, $file));
    if (exists($dynamic_exports{$check_file})) {
      foreach(@{$dynamic_exports{$check_file}}) {
        $IBEX_package{$_} = 1;
      }
    }
    my $linenumber;##used to capture the last the package is used on (technically, only gets the last line)
    open my $FILE, $file;
    my @lines = <$FILE>;

    foreach my $base (get_base(@lines)) {
      if ($base =~ /IBEX::((\w+(::)?)+)/) {
        $IBEX_package{$1} = 1;
      }
    }

    foreach (@lines) {
      $linenumber++;
      next if $_ =~ /^\s*\#/; # skip comment lines
      last if $_ =~ /^__END__/;
      if ( /use\s+lib40/ ) {
        $use_ibex40 = 1;
        $library_used{'lib40.pm'} = 1;
      }
      elsif ( /(lib\d+\.(ibx|pm))/) {
        $library_used{$1} = 1;
      }
      elsif ( /(?:use|require) (lib\d+)/) {
        $library_used{"$1.ibx"} = 1;
        $library_used{"$1.pm"} = 1;
      }
      elsif ( /^\s*package\s+IBEX::((\w+(::)?)+);/ ) {
        $has_package{$1} = 1;
      }
      elsif ( /(?:use|require)\s+IBEX::((\w+(::)?)+)(?:\s+.*)?;/ ) {
        $IBEX_package{$1} = 1;
      }
      elsif ( /require ['"]?IBEX\W+(\w+)\.pm['"]?;/) {
        $IBEX_package{$1} = 1;
      }
      elsif (/use\s+(?:base|parent)\s+['"]?IBEX::((\w+(::)?)+)["']?\s*;/) {
        $IBEX_package{$1} = 1;
      }
      elsif ( /new\s+IBEX::((\w+(::)?)+)\s*[\(;]/ ) {
        $package_used{$1} = $linenumber;
      }
      else {
        while ( /(?<![\$@%])IBEX::((\w+(::)?)+)::\w+\s*[\(;]/g ) {##capture the ones calling methods in the form IBEX::package::method
          $package_used{$1} = $linenumber;
        }
        while ( /(?<![\$@%])IBEX::((\w+(::)?)+)->/g ) {##capture the ones in the form IBEX::package->method
          $package_used{$1} = $linenumber;
        }
      }
    }

    foreach my $pkg ( keys %package_used ) {
      next if $skips{$pkg} == 1 or $has_package{$pkg};
      my $used_lib;
      foreach my $file (@{$ROOT_packages{$pkg}}) {
        if (grep {$_ eq $file} keys(%library_used)) {
          $used_lib = 1;
          last;
        }
      }
      if ( ! (exists $IBEX_packages{$pkg} || exists $ROOT_packages{$pkg} )) {
        push @errors, "$file" . vss_last_modified($file, 1) . ": missing use for 'IBEX::$pkg' at line $package_used{$pkg}";
      }
      elsif (! ($used_lib || $use_ibex40 || exists $IBEX_package{$pkg})) {
        push @errors, "$file" . vss_last_modified($file, 1) . ": missing use for 'IBEX::$pkg' at line $package_used{$pkg}";
      }
      if ( $use_ibex40 && $IBEX_package{$pkg} && grep {$_ eq $pkg} @from_lib40) {
        push @errors, "$file" . vss_last_modified($file, 1) . ": conflicting use of lib40.pm and 'IBEX::$pkg'\n";
      }
    }
    close $FILE;
  }
}

sub load_IBEX_packages {
  my ( $root, $dir, $list ) = @_;

  opendir $DIR, "$root/$dir";
  foreach my $file ( readdir $DIR ) {
    next if $file =~ /^\./;
    if ( -d "$root/$dir/$file" ) {
      load_IBEX_packages ( $root, "$dir/$file", $list );
    }
    else {
      open my $FILE, "$root/$dir/$file";
      foreach ( <$FILE> ) {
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
