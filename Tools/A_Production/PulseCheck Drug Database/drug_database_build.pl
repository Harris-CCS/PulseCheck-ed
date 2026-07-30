# FDB Drug Database Updater package creation
use strict;

use Cwd;
use Data::Dumper;

use DDB::utils;

my $db_name;
my $db_vendor;
my $zip_vendor;
my $dds_type;
my $rxn_location = $ENV{'RXNORM_SERVER'} || 'ROSS-DEVMAIN.picis.com';
my $rxn_no_download;
# After "upgrading" this server to Windows Server 2012 (per Harris CIT requirements),
# this does not list the available updated on F: anymore.
# Greg and I tested this out.  If we use the full path (\\ros-fs-p01.harriscomputer.com\common$)
# rather than F: to access the files, we're good.
# Thusly, lets change the default from f to the full path.
# Winston Murdock, 05/06/2019.
# my $sourcedrive = 'F';
my $sourcedrive = '\\\\ros-fs-p01.harriscomputer.com\\common$';

my $error_message = "Command: $0 (fdb|fdb_ca|fdb_interop|vantagerx|vantagerx_ca) [rxnorm=(skip|no_download|<server ip>)] [dds=(skip|full)] [sourcedrive=<drive>]\n";

my %drug_db_info = (
  'fdb' => {
  },
  'fdb_ca' => {
  },
  'fdb_interop' => {
  },
  'vantagerx' => {
  },
  'vantagerx_ca' => {
  }
);

for ( @ARGV ) {
  if ( exists $drug_db_info{ lc $_ } ) {
    if ( $db_name ) {
      print "Command: $0\n - Vendor is already specified as '$db_name'\n";
      exit;
    }
    $db_name = lc $_;
  } elsif ( $_ =~ /dds=(.+)/i ) {
    # skip or perform a full dds generation
    $dds_type = lc $1;
    unless ( $dds_type eq 'skip' || $dds_type eq 'full' ) {
      print $error_message;
      exit;
    }
  } elsif ( $_ =~ /rxnorm=no_download/i ) {
    $rxn_no_download = 1;
  } elsif ( $_ =~ /rxnorm=skip/i ) {
    $rxn_location = '';
  } elsif ( $_ =~ /rxnorm=(.+)/i ) {
    # use a generic RXNorm database intalled on a specific Sql server.
    $rxn_location = $1;
  } elsif ( $_ =~ /sourcedrive=(.+)/i ) {
    # use a generic RXNorm database intalled on a specific Sql server.
    $sourcedrive = $1;
  } else {
    print $error_message;
    exit;
  }
}
unless ( $db_name ) {
  print $error_message;
  exit;
}

create_log_file();

require DDB::DDS_build;
if ( $db_name eq 'fdb' ) {
  require DDB::FDB_build;
  $db_vendor = 'FDB';
  $zip_vendor = 'FDB_NDDF';
  $dds_type = 'fdb' unless $dds_type;
} elsif ( $db_name eq 'fdb_interop' ) {
  require DDB::FDB_build;
  $db_vendor = 'FDB';
  $zip_vendor = 'FDB_NDDF';
  $dds_type = 'skip';
  $rxn_location = '';
} elsif ( $db_name eq 'fdb_ca'  || $db_name eq 'fdb_ca_demo' ) {
  require DDB::FDB_build;
  $db_vendor = 'FDB';
  $zip_vendor = 'FDB_IDDF';
  $dds_type = 'skip';
} elsif ( $db_name eq 'vantagerx' ) {
  require DDB::Multum_build;
  $db_vendor = 'VantageRx';
  $zip_vendor = 'Multum_VantageRx';
  $dds_type = 'multum' unless $dds_type;
} elsif ( $db_name eq 'vantagerx_ca' ) {
  require DDB::Multum_build;
  $db_vendor = 'VantageRx';
  $zip_vendor = 'Multum_VantageRx';
  $dds_type = 'skip';
}

#
# Prepare for the Database Creation
#

# create folders to contain the .ini and bcp files
mkdir 'tables' unless -e 'tables';

initialize ( $db_name, $db_vendor );

extract_files($sourcedrive);

my $db = sql_connect( $db_name, '.' ) or my_die ( "Failed Sql connect. Check URL and/or existence of '$db_name' database" );

my $dds_ini_info = {};
dds_build( $db, $dds_ini_info, $dds_type, $db_vendor ) unless $dds_type eq 'skip';

if ( $rxn_location ) {
  my $rxn_db = sql_connect( 'rxnorm', $rxn_location ) ||  my_die ("Failed to connnect to the Sql server ($rxn_location):\n  $DBI::errstr");
  sql_do ( $rxn_db, 'USE rxnorm' );    
  require DDB::RXNorm_install;
  rxnorm_install( $rxn_db, $rxn_location, $rxn_no_download );
}

my $db_ini_info = {};
create_tables( $db, $rxn_location, $db_ini_info );

logit("Database Generation Complete");

create_leaflets( $db );
logit("Leaflet Generation Complete\n");

create_package( $db, $dds_ini_info, $db_ini_info, $db_name, $zip_vendor );
