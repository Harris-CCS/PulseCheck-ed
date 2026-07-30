use strict;
use Archive::Zip qw(:ERROR_CODES :CONSTANTS);

my $ZIP_FILE = $ARGV[0] || "UNKNOWN";

use constant DRUG_DB_FILES => qw(
	multumdb.gif
	ready.gif
	stop.gif
	install.bat
	install.ibx
	cvshortupd.ibx
	cvrestore.ibx
	updater.vsn
);

# create an Updater Version based on the SourceSafe verisons of the instal.cvcshorupd.drug_database_<vendor> source
my $db_vendor = $ZIP_FILE;
$db_vendor =~ /^([^_]+)_([^_]+)_(\d+)_/;
$db_vendor = $1;
print "vendor='$db_vendor'\n";
my $db_domain = $2;
print "domain='$db_domain'\n";
my $db_version = $3;
print "version='$db_version'\n";
my $db_creator = 'drug_database_' . lc $db_vendor . '.ibx';
my @versions;
for ( 'install.ibx', 'cvshortupd.ibx', $db_creator ) {
	push @versions, get_version($_);
}
open my $fp, '>', 'updater.vsn';
# Warning: the ' - ' separators are used in install.ibx - make sure changes do not affect the installer
print $fp join ( '.', @versions ), " - $db_vendor - $db_version - $db_domain\n";
close $fp;

print "Preparing to zip files to '$ZIP_FILE'\n";
my $zip = Archive::Zip->new();
foreach my $afile ( DRUG_DB_FILES ) {
	my $member = $zip->addFile($afile);
	if ( $member ) {
		$member->desiredCompressionLevel( COMPRESSION_LEVEL_BEST_COMPRESSION );
	} else {
		die "Error adding $afile";
	}
}
my $dir_member = $zip->addTree( 'Leaflets', 'Leaflets', sub { -f && -r } );
$dir_member = $zip->addTree( 'tables', 'tables', sub { -f && -r } );

print "Writing to '$ZIP_FILE'\n";
if ( $zip->writeToFileNamed($ZIP_FILE) != AZ_OK ) {
	die "Write error writing zip file $ZIP_FILE";
}

print "Success writing $ZIP_FILE\n";

unlink <leaflets/*>;
unlink <tables/multum/dbo/*>;
unlink <tables/dosing_decision_support/dbo/*>;
unlink <tables/dosing_decision_support/mds/*>;
unlink <tables/*>;
unlink 'updater.vsn';

rmdir 'leaflets';
rmdir 'tables/multum/dbo';
rmdir 'tables/multum';
rmdir 'tables/dosing_decision_support/dbo';
rmdir 'tables/dosing_decision_support/mds';
rmdir 'tables/dosing_decision_support';
rmdir 'tables';

exit(0);


sub get_version {
  my $file = shift;
  
	my $exec = '//picischi-public/sourcesafe_repo$/win32/ss.exe Properties "$/Picis Drug Database TK/' . $file . '" 2>&1 |';
  my $handle;
  my ( $current_version, $version );

  open $handle, $exec;
  while( my $i = <$handle> ) {
  	$current_version = $version = $1 if $i =~ /^  Version:\s*(\d+) /;
  }
  close $handle;
  return 'XX' unless $version;
  my $vss_dir   = '$/Picis Drug Database TK/';
  print "Check '$file' for Version $version\n";
  $exec = '//picischi-public/sourcesafe_repo$/win32/ss.exe Diff -V'.$version.' -DU70X1 "'.$vss_dir.$file.'" ".\\'.$file.'" -I-  2>&1 |';
  open $handle, $exec;
  while( my $i = <$handle> ) {
    return $version if $i  =~ /No differences./;
  }
  return 'XX';
}

