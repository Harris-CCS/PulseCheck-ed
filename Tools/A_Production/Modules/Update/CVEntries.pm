#
#
# CV Entries class for manipulation
#   Interacts with P4 to:
#     1. Obtain CV Entries
#     2. Obtain CV Scripts
#     3. Edit/Update CV Entries
#     4. Add new CV Entries
package Update::CVEntries;

use strict;
use warnings;


use XML::Simple;
use File::Copy;
use Data::Dumper;
use Update::Config;
use Update::Hall;



use constant PERFORCE_CV_ROOT_DIR  =>  '//Updates/cv_entries/';


# Constructor
sub new {
	my ($class, %args) = @_;

	my $self = {};

  $self->{ '_p4' } = $args{ 'p4' } || die "Need P4 Driver to get CV entries";
  $self->{ '_depot_root'  }  = PERFORCE_CV_ROOT_DIR;
	$self->{ '_cv_folders' }  = ['dev'];

	bless $self, $class;

	$self->init();

	return $self;
}



# Init function
sub init {
	my $self = shift;



}


# ----------------------------------------------------
# Accessors ------------------------------------------
# ----------------------------------------------------


sub get_p4 {
  my $self = shift;
  return $self->{'_p4'};
}


sub get_depot_root {
  my $self = shift;
  return $self->{'_depot_root'};
}


sub get_cv_folders {
  my $self = shift;
  return @{ $self->{'_cv_folders'} };
}



# -------------------------------------------------------------------------------
# Static Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------



# Take the perl script as a string and dump it into a txt file in the appropriate location
# ARGUMENTS  - mversion
#              version
#              script
sub generate_script {
	my ($self, %args ) = @_;

	unless (defined $args{'script'}) {
		return;
	}

  unless( -d $self->get_p4()->get_directory() . "$args{'mversion'}") {
     mkdir $self->get_p4()->get_directory() . "$args{'mversion'}";
  }

  if (-e $self->get_p4()->get_directory() . "$args{'mversion'}\\$args{'version'}.txt") {
    unlink $self->get_p4()->get_directory() . "$args{'mversion'}\\$args{'version'}.txt";
  }

  open my $script_file, '>', $self->get_p4()->get_directory() . "$args{'mversion'}\\$args{'version'}.txt"
      or die "Can't create $args{'version'}.xml: $!";

  print $script_file $args{'script'};

  close $script_file;

}







# Takes a hash and converts it into the cv entry xml file format
# ARGUMENTS  -  version
#               xml
#               mversion
sub generate_xml {
	my ($self, %args ) = @_;

  unless( -d $self->get_p4()->get_directory() . "$args{'mversion'}") {
     mkdir $self->get_p4()->get_directory() . "$args{'mversion'}";
  }

  if (-e $self->get_p4()->get_directory() . "$args{'mversion'}\\$args{'version'}.xml") {
    unlink $self->get_p4()->get_directory() . "$args{'mversion'}\\$args{'version'}.xml";
  }

  open my $xml_file, '>', $self->get_p4()->get_directory() . "$args{'mversion'}\\$args{'version'}.xml"
      or die "Can't create $args{'version'}.xml: $!";

  print $xml_file XMLout( $args{'xml'}, 'RootName' => undef );

  close $xml_file;




}









# -------------------------------------------------------------------------------
# Public Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------


# Figure out the latest version number, skip DELETED entries
# ARGUMENTS  - None
sub get_latest_version_number {
  my ($self) = @_;

  my @files = $self->get_p4()->get_depot_files( 'depot' => '//Updates/cv_entries/...');
  
  my $max_version = 0;


  
  
  for my $file (@files) {
    my @depotFile = split '/', $file->{'depotFile'};

    my $version = $depotFile[-1];
  
    $version  =~ s/\.[\w]{3}$//;
  
    unless ($version =~ /^[\d]+$/) {
      next;
    }

    if ($file->{'action'} eq 'delete') {
      next;
    }
   


  
    if ($version > $max_version) {
      $max_version = $version;
    }
  }


  return $max_version;

}







# Determine the last mversion before DEV
# ARGUMENTS  - None
sub get_previous_mversion {
	my ($self) = @_;

	my $root = $self->get_depot_root();

  my @files = $self->get_p4()->get_depot_files( 'depot'  =>  "$root...");
  my $latest_mversion = 0;



  for my $file (@files) {

    my $mversion = $self->_extract_mversion( $file->{'depotFile'} );
    # Ignore mversions that do not have only digits in them
    if ($mversion !~ m/^[\d]+$/) {
    	next;
    }

    if ($mversion > $latest_mversion) {
    	$latest_mversion = $mversion;
    }
  }

  push @{ $self->{'_cv_folders'} }, $latest_mversion;
 
  return $latest_mversion;
}





# Get list of cv entries for each _cv_folders
# ARGUMENTS  - mversion	  [If supplied, pull cv entries from this mversion only]
sub get_cv_filelist {
	my ($self, $mversion) = @_;

  my $root = $self->get_depot_root();

  if (defined $mversion) {
    $self->{'_cv_folders'} = [$mversion];
  }
  
  my @folders;
  for my $depot (@ { $self->{'_cv_folders'} }) {
  	push @folders, $self->get_p4()->get_depot_files ( 'depot' =>  $root . $depot . '/...');
  }
  
  my @entries;
  for my $file (@folders) {
  	my $depotFile = $file->{'depotFile'};

   if ($file->{'action'} eq 'delete') {
    next;
   }


    # Skip file unless its an xml file
  	unless ($depotFile =~ /\.xml/) {
  		next;
  	}

    my $xml = $self->get_p4()->print_file( 'depotFile'  =>  $depotFile);


    my $data = XMLin($xml->{'content'}, 'ForceArray' => ['STATEMENT']);
    $data->{'MVERSION'} = $self->_extract_mversion( $depotFile );

    push @entries, $data;
  }

  # Sort the CV Entries by version number before returning
  @entries = sort {$a->{'VERSION'} <=> $b->{'VERSION'}} @entries;

  return @entries;



}





# Create the view for the mversion in the CV Depot
# ARGUMENTS  - mversion
sub map_view {
	my ($self, $mversion) = @_;

  my $clientname = $self->get_p4()->get_clientname();

  $self->get_p4()->create_client_with_views('views' => ["//Updates/cv_entries/$mversion/... //$clientname/$mversion/..."]);
  
  #unless(-d $self->get_p4()->get_directory() . "$mversion\\") {
  #  mkdir $self->get_p4()->get_directory() . "$mversion\\" or die "Can't create $mversion directory: $!";
  #}

  $self->get_p4()->download_depot_contents( "//Updates/cv_entries/$mversion");

}



# Fetch the script file from perforce
# ARGUMENTS -  mversion
#              version
sub fetch_script {
  my ($self, $mversion, $version) = @_;

  my $script = $self->get_p4()->print_file('depotFile' => $self->get_depot_root() . "$mversion/$version.txt");

  unless (defined $script) {
    return undef;
  }

  return $script->{'content'};

}




# Fetch the xml file from perforce and convert it into a hash object
# ARGUMENTS -  mversion
#              version
sub fetch_xml {
  my ($self, $mversion, $version) = @_;

  my $xml = $self->get_p4()->print_file('depotFile' => $self->get_depot_root() . "$mversion/$version.xml");


  unless (defined $xml) {
     return undef;
  }



  return  XMLin($xml->{'content'}, 'ForceArray' => ['STATEMENT']);


}





# Save the CV entry into perforce
# ARGUMENTS  - version
#              mversion
#              username [username determined by active directory or session]
sub save_entry {
	my ($self, $mversion, $version, $username, $cv_description) = @_;
  my $clientname = $self->get_p4()->get_clientname();
  my $has_script = -e $self->get_p4()->get_directory() . "$mversion\\$version.txt";

  # Check to see if cv entry already exists in perforce
  my $xml_exists = $self->get_p4()->exists_in_depot( 'full_path' => "$self->{'_depot_root'}$mversion/$version.xml");
  $self->get_p4()->addFile( 'file'  =>  "//$clientname/$mversion/$version.xml",
                            'edit'  =>  $xml_exists);

  my $script_exists = 0;
  if( $has_script ) {
    $script_exists = $self->get_p4()->exists_in_depot( 'full_path' => "$self->{'_depot_root'}$mversion/$version.txt");
    $self->get_p4()->addFile( 'file'  =>  "//$clientname/$mversion/$version.txt",
                              'edit'  =>  $script_exists);
  }

  my $edit_type = 'added';
  if ($xml_exists || $script_exists) {
     $edit_type = 'edited'
  }

  my $description = <<"  DESC";
CV Entry $version $edit_type by $username
$cv_description
  DESC
  
  my $success = $self->get_p4()->submit_changelist($description);

  if ($success) {
    $self->_notify_hall_users($version, $mversion, $username, $cv_description, $edit_type);
  }

  return $success;



}











# -------------------------------------------------------------------------------
# Private Functions -------------------------------------------------------------
# -------------------------------------------------------------------------------


# Extract the mversion folder name from the fully qualified depot path
# ARGUMENTS  - Depot Path
sub _extract_mversion {
	my ($self, $depotFile) = @_;

  my $root = quotemeta $self->get_depot_root();
  $depotFile =~ s/$root//; # strip out depot root leaving mversion/filename

  my @pieces = split '/', $depotFile;

  return $pieces[0];

}





# Send a message to Hall to notify users of a new/edited CV Entry
# ARGUMENTS  - Version
#              MVersion
#              Username
#              CV Description
#              Action [Edited, Added]
sub _notify_hall_users {
  my ($self, $version, $mversion, $username, $cv_description, $action) = @_;


  my $hall = Update::Hall->new(
      "apiKey"  => HALL_DEVELOPMENT_ROOM,
      "message" => "<b>$username</b> $action CV Entry <a href='http://ross-perforce:8080/edit_cv_entry.ibx?version=$version&mversion=$mversion'>$version</a> for $mversion\n$cv_description"
  );
  $hall->send_message();

}

















sub DESTROY {
	my $self = shift;
}



1;