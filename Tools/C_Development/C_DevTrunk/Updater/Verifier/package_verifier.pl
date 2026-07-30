#!/perl/bin/perl
use strict;

use Digest::MD5;
use Cwd qw (abs_path getcwd);




my $original_checksum = $ARGV[0] || print_menu("Need to supply checksum from version control.");

# Make sure supplied checksum is a valid checksum: 32 chars, hexadecimal
unless ($original_checksum =~ m/^[a-fA-F0-9]{32}$/) {
   print_menu("Invalid checksum, must be 32 characters");
}


my $path = getcwd;
opendir my $dir_handle, $path || die "Could not open $path: $!";
my $package_name = undef;

# Determine the package name, must be the only .zip in the current directory
my $count = 0;
while (readdir $dir_handle) {
  if( $_ =~ m/^[a-zA-Z_0-9]+\.zip$/) {
     $package_name = $_;
     $count++;
  }
}

# There is more than 1 .zip in the directory, ask for the package name
if ($count > 1) {
  print "Multiple .zip files found, please enter the name of the package \n(i.e. Breckenridge_Refresh_K)";
  print "\n>  ";

  $package_name = <STDIN>;
  chomp $package_name;

  unless ($package_name =~ m/\.zip$/) {
    $package_name .= '.zip';
  }


}

unless(defined $package_name) {
  die "Could not reliably determine package name.";
}


$package_name = abs_path ($package_name);

print "Opening $package_name\n\n";

open my $package, '<', $package_name;

# Calculate the checksum for the package
my $md5 = Digest::MD5->new;
$md5->addfile($package);
my $checksum = $md5->hexdigest();

print "Supplied:   $original_checksum\n";
print "Calculated: $checksum\n\n";


# Output 
if ($checksum eq $original_checksum) {
  print "\n[OK] Checksums match.\n";
} else {
  print "\n[FAIL] Checksums do NOT match.\n";
}




sub print_menu {
  my $message = shift;



my $help = <<HELP;

=========================================================================

EDPC Update Package Verifier.

To use this script:
   1. Extract just this script first from the package.
         [The script must be in the same directory as the .zip package]
   2. There should only be 1 .zip package in this directory
   3. Pass in the checksum as the first and only command line parameter

   ex. package_verifier.pl f30feb2eda214824f24e461811a29f87

=========================================================================

HELP

print $help;
  if (defined $message) {
    print "[ERROR]\t$message\n";
  }
system('pause');

exit(0);
}