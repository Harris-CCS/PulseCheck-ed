#!/usr/bin/perl -w
# Perforce Object Driver Class
#    Intermediate between scripts and actual P4 Object


package P4Driver;

use strict;
use warnings;
use P4;
use Update::Config;
use Data::Dumper;
use Archive::Zip qw( :ERROR_CODES :CONSTANTS );
use File::Path qw (remove_tree);
use File::Copy;
use Digest::MD5;
use CGI::Carp qw(warningsToBrowser fatalsToBrowser);




use constant  PERFORCE => { 'USER'         =>   'zsyed',
                            'CLIENTNAME_CONSTANT'   =>    CLIENT_CONSTANT,
                            'PORT'         =>    PERFORCE_PORT,
                            'SERVER'       =>    PERFORCE_SERVER,
                            'PASSWORD'     =>   '',
                            'OWNER'        =>   'edpctasks',
                            'DIRECTORY'    =>   WORKSPACE_ROOT,
                            'PROJECT'      =>   'PulseCheck',
                            'WORKSPACE'    =>   'updater_workspace'

                          };
use constant DUMP_CONTENT => '1';




# Constructor
sub new {
  my($class, %args) = @_;

  my $self = {};

  $self->{ '_p4'         } = '';
  $self->{ '_VERBOSE'    } = $args{ 'VERBOSE'    } || 0;
  $self->{ '_OWNER'      } = $args{ 'USER'       } || PERFORCE->{ 'OWNER'      };
  $self->{ '_USER'       } = $args{ 'USER'       } || PERFORCE->{ 'USER'       }; 
  $self->{ '_PORT'       } = $args{ 'PORT'       } || PERFORCE->{ 'PORT'       };
  $self->{ '_SERVER'     } = $args{ 'SERVER'     } || PERFORCE->{ 'SERVER'     };
  $self->{ '_PASSWORD'   } = $args{ 'PASSWORD'   } || PERFORCE->{ 'PASSWORD'   };
  $self->{ '_DIRECTORY'  } = $args{ 'DIRECTORY'  } || PERFORCE->{ 'DIRECTORY'  };
  $self->{ '_PROJECT'    } = $args{ 'PROJECT'    } || PERFORCE->{ 'PROJECT'    };
  $self->{ '_WORKSPACE'  } = $args{ 'WORKSPACE'  } || PERFORCE->{ 'WORKSPACE'  };
  $self->{ '_CLIENTNAME' } = $args{ 'USER'       } || PERFORCE->{ 'USER'       };
  $self->{ '_ROOT'       } = $args{ 'ROOT'       } || PERFORCE->{ 'ROOT'       };
  $self->{ '_NONDEFAULT_CLIENTNAME'} = $args{ 'NONDEFAULT_CLIENTNAME'       } || undef;

  # Use a non default client name instead of the username + constant client name
  if (defined $self->{'_NONDEFAULT_CLIENTNAME'}) {
    $self->{'_CLIENTNAME'} = $self->{'_NONDEFAULT_CLIENTNAME'};
  }



  $self->{ '_stream' } = '';
  $self->{ '_label'  } = '';



  bless $self, $class;


  $self->_init();


  return $self;
}



# Init Method - Create P4 Object and attempt to connect to perforce server
sub _init {
  my $self = shift;

  $self->{'_DIRECTORY' } .= "$self->{'_USER'}\\";



  # allow for passing in a non default client name not needing the constant at the end
  unless ($self->{'_NONDEFAULT_CLIENTNAME'}) {
    $self->{'_CLIENTNAME'} .= PERFORCE->{ 'CLIENTNAME_CONSTANT' };
  }

  my $p4 = new P4;
  $p4->SetUser     ( $self->{ '_USER'       } );
  $p4->SetClient   ( $self->{ '_CLIENTNAME' } );
  $p4->SetPort     ( $self->{ '_SERVER' } . ':' . $self->{ '_PORT' } );
  $p4->SetHost     ( $self->{ '_SERVER' }     );
  $p4->SetPassword ( $self->{ '_PASSWORD'   } );

  $p4->Connect() or die "Failed to connect to Perforce Server\n $!";

  $self->{ '_p4' } = $p4;


  $self->_init_log;
  $self->_init_client();
  #$self->clear_workspace();
  #$self->log( $self->get_p4()->Run("info"), DUMP_CONTENT);

}



# Accessors ---------------------


sub get_clientname {
  my $self = shift;
  return $self->{'_CLIENTNAME'};
}

sub get_directory {
  my $self = shift;
  return $self->{'_DIRECTORY'};
}

sub get_label {
  my $self = shift;
  return $self->{'_label'};
}

sub get_owner {
  my $self = shift;
  return $self->{'_OWNER'};
}


sub get_p4 {
  my $self = shift;
  return $self->{'_p4'};
}


sub get_stream {
  my $self = shift;
  return $self->{'_stream'};
}


sub get_verbose {
  my $self = shift;
  return $self->{'_VERBOSE'};
}




# Mutators ----------------------

sub set_label {
  my ($self, $value) = @_;
  $self->{'_label'} = $value;
}

sub set_owner {
  my ($self, $value) = @_;
  $self->{'_owner'} = $value;
}


sub set_p4 {
  my ($self, $value) = @_;
  $self->{'_p4'} = $value;
}

sub set_stream {
  my ($self, $value) = @_;
  $self->{'_stream'} = $value;
}


sub set_verbose {
  my ($self, $value) = @_;
  $self->{'_VERBOSE'} = $value;
}



# ---------------------------------------------------------------------------------------
# Public Functions ----------------------------------------------------------------------
# ---------------------------------------------------------------------------------------


# Add a file to the current change list
# ARGUMENTS  -  * file  [Fully qualified file path relative to client workspace]
#                 edit  [edit or add] (default: 1)
#                 filetype  [binary, text, etc] (Default: text)
sub addFile {
  my ($self, %args) = @_;

  unless (defined $args{'edit'}) {
    $args{'edit'} = 1;
  }

  unless(defined $args{'filetype'}) {
     $args{'filetype'}  = 'text';
  }

  if ($args{'edit'}) {
    my $result = $self->get_p4()->RunEdit('-t', $args{'filetype'}, $args{'file'});
    $self->log( $result, 1 );
  } 
  else {
    my $result = $self->get_p4()->RunAdd('-t', $args{'filetype'}, $args{'file'});
    $self->log( $result, 1 );
  }

}





# Remove all files in workspace client-side
# ARGUMENTS  - None
sub clear_workspace {
  my ($self) = @_;

  my $root = $self->{'_DIRECTORY'};

 if (-d $root) {
   remove_tree( $root, 
               { 'verbose' => 0, 
                 'error'   => \my $errors
               });
   if($errors) {
     $self->log($errors);
   }
 }



  $root =~ s/[\/]+$//;
# $self->log($root, 1);


  mkdir $root or die "Can't create workspace: $!";

 


  
}




# Create a new changelist and return the changelist number
# ARGUMENTS  - Description
sub create_changelist {
  my ($self, $description) = @_;

  my $new_changelist = $self->get_p4()->FetchChangelist();
  $new_changelist->_Description($description);
  my $changelist_number =  @{$self->get_p4()->SaveChangelist($new_changelist)}[0];

  unless (defined $changelist_number) {
    die "Could not create changelist";
  }


  $changelist_number =~ m/^Change ([\d]+) created\.$/;
  $changelist_number = $1;

  return $changelist_number;
}





# Create views for Client in perforce
# ARGUMENTS -  * views  [array ref]
#                clientname
sub create_client_with_views {
  my ($self, %args) = @_;


  if (!defined $args{'clientname'}) {
     $args{'clientname'} = $self->{'_CLIENTNAME'};
  }

  my $client = $self->get_p4()->FetchClient( $args{'clientname'} );

  $client->_View( $args{'views'} );
  $client->_Host(''); #Do not limit which machine can connect to this workspace

  
  $self->log($client, 1);


  $self->get_p4()->SaveClient($client);

}




# Bind stream to view for Client in perforce
sub create_client_with_stream {
  my ($self, %args) = @_;


  unless (defined $args{'clientname'}) {
     $args{'clientname'} = $self->{'_CLIENTNAME'};
  }

  unless (defined $args{'owner'}) {
    $args{'owner'} = $self->{'_OWNER'};
  }

  unless (defined $args{'root'}) {
    $args{'root'} = $self->{'_ROOT'};
  }

  my $client = $self->get_p4()->FetchClient( $args{'clientname'} );


  $client->_Stream( $args{ 'stream' } );
  $client->_Owner( $args{'owner'} );

  if (defined $args{'root'} ) {
    $client->_Root( $args{'root'} );
  } 

  $self->get_p4()->SaveClient($client);

}





# Create and Set client for merging
# ARGUMENTS  - service pack stream
sub create_client_for_merging {
  my ($self, $service_pack_stream) = @_;

  my $client = $self->get_p4()->FetchClient();
  $client->_Root(MERGING_WORKSPACE_ROOT());
  $client->_Stream($service_pack_stream);
  $client->_Host('');
  $self->get_p4()->SaveClient($client);
  $self->get_p4()->RunSync('-f', "$service_pack_stream/...");


}



# Check if the stream exists already
# ARGUMENTS  - Stream Name
sub check_if_stream_exists {
  my ($self, $stream_name) = @_;

  # Append the Root Depot if stream name does not have it already
  unless ($stream_name =~ m#^//[\w]+/#) {
    $stream_name = "//PulseCheck/$stream_name";
  }


 my $result = $self->get_p4()->RunStreams('-m', '1', $stream_name);

 my $count = scalar @{$result};
 return $count == 1;


}










# Delete the changelist (not submitted)
# ARGUMENTS  - Changelist Number
sub delete_changelist {
  my ($self, $changelist_number) = @_;

  # Revert any opened files before deleting changelist (otherwise changelist will not delete)
  my $revert = $self->get_p4()->RunRevert('-c', $changelist_number, '//...');



  my $result = $self->get_p4()->RunChange('-d', $changelist_number);
  if (@{$result}[0] !~ m/^Change [\d]+ deleted.$/) {
    return 0;
  }
  return 1;

}





# Get a list of all mergable changelists in a stream
# ARGUMENTS  - Stream Name
sub detect_stream_merges {
  my ($self, $stream_name) = @_;

  my $merge_files = $self->get_p4()->RunMerge('-n', '-r', "//PulseCheck/$stream_name");

  return $self->_check_empty($merge_files, "No files to merge or error finding possible merges"); 

}





# Create the package zip!
sub create_package_zip {
  my ($self, %args) = @_;

  my $label = $args{'label'};
  my $mversion = $args{'mversion'};

  my $root = $self->{'_DIRECTORY'};

  unless ($args{'keep_dev_dirs'}) {
    $self->_remove_dev_dirs();
  }

  my $source_files = $root . 'files\\';
  my $cv_entries   = $root . 'cv_entries\\' . $args{'mversion'} . '\\';
  my $install_files= $root . 'installer\\';

  my $zip = Archive::Zip->new();

  # Pull Source Code content into files directory in zip file
  mkdir $source_files unless -d $source_files;
  $zip->addTree( $source_files, 'files');

  $zip->addFile( $root . 'update.xml', 'update.xml');
  $zip->addFile( $root . 'package_verifier.pl', 'package_verifier.pl');
  $zip->addTree( $install_files);

  my $status = $zip->writeToFileNamed( "$label.zip");
  if ($status != AZ_OK) {
    $self->log("Zip error: " . $status);
  } else {
    # Ensure that the folder exists:
    if(! -d "$self->{'_DIRECTORY'}update_package") {
      mkdir $self->{'_DIRECTORY'} . 'update_package' or die "Can't make directory update_package: $!";
    }

    # Move the .zip to the correct location
    if (-e $self->{'_DIRECTORY'} . "update_package\\$label.zip") {
      unlink $self->{'_DIRECTORY'} . "update_package\\$label.zip" 
         or die "Could not delete existing label: $!";
    }

    move( WEBROOT . $label . '.zip', $self->{'_DIRECTORY'} . "update_package\\$label.zip") 
        or die "Could not move $label.zip: $!";
    $self->log("$label.zip successfully created");
  }
}




# Create a new stream for a service pack based on the last service pack stream
# ARGUMENTS  - new_stream_name
#              last_sp_name
#              parent_stream_name
sub create_service_pack_stream {
  my ($self, $new_stream_name, $last_sp_name, $parent_stream_name) = @_;

  # Make sure all names do not contain any spaces
  $new_stream_name    =~ s/ /_/g;
  $last_sp_name       =~ s/ /_/g;
  $parent_stream_name =~ s/ /_/g;

  # Create new stream based on last service pack stream
  my $new_stream = $self->get_p4()->FetchStream("//PulseCheck/$new_stream_name");

  # Point new stream to last service pack and fill in all related fields
  $new_stream->_Parent("//PulseCheck/$last_sp_name");
  $new_stream->_Owner('edpctasks');
  $new_stream->_Options('allsubmit unlocked fromparent');



  # Save stream
  my $result = $self->get_p4()->SaveStream($new_stream);

  unless (scalar @{$result}) {
    return {'error' => 'true', 'error_message' => 'Could not create service pack stream'};
  }
  
  $result = @{$result}[0];



  unless ($result =~ m/saved\.$/) {
    return {'error' => 'true', 'error_message' => 'Could not create service pack stream'};
  }

  # Populate new stream with the contents of the last service pack -- effectively duplicating the stream
  my $description = "Initial branch of files from $last_sp_name (//PulseCheck/$last_sp_name) to "
                    . "$new_stream_name (//PulseCheck/$new_stream_name)";
  $result = $self->get_p4()->RunPopulate('-S', "//PulseCheck/$new_stream_name",
                                            '-r', '-d', $description);

  $result = @{ $result }[0];

  # Make sure the files were copied over
  # Key 'change' is the changelist number and fileCount is the file count
  # ie: { 'change'  => 1234, fileCount => 3713}
  unless (ref $result eq 'HASH' && $result->{'fileCount'} > 0) {
    return {'error' => 'true', 'error_message' => 'Could not populate stream with files from last sp'};
  }


  # New stream has been full duplicated from last service pack
  # Now point it to the proper parent
  $new_stream = $self->get_p4()->FetchStream("//PulseCheck/$new_stream_name");
  $new_stream->_Parent("//PulseCheck/$parent_stream_name");

  # Save stream updates
  $result = $self->get_p4()->SaveStream($new_stream);
  $result = @{ $result }[0];
  unless ($result =~ m/saved\.$/) {
    return {'error' => 'true', 'error_message' => 'Could not update service pack stream to point to real parent'};
  }




  return {'error' => 'false'};

}





# Download (sync) files within a depot but not a stream
# ARGUMENTS  - * Depot Location [Fully qualified depot address to directory]
#                               (ex. //Updates/cv_entries/dev)
sub download_depot_contents {
  my ($self, $full_path) = @_;


  my $synced_files = $self->get_p4()->RunSync('-f', "$full_path/..."); # '//Updates/cv_entries/dev/...');



  return $self->_check_empty($synced_files, "There was an error syncing. No files synced! $!");
}





# Download (sync) files within a depot but not a stream
# ARGUMENTS  - * Depot Location [Fully qualified depot address to directory]
#                               (ex. //Updates/cv_entries/dev)
sub download_depot_file {
  my ($self, $full_path) = @_;


  my $synced_files = $self->get_p4()->RunSync('-f', "$full_path"); # '//Updates/packages/Breckenridge_Refresh_D.zip');

  return $self->_check_empty($synced_files, "There was an error syncing. No files synced! $!");
}





# Download (sync) all the files within this stream and label to
#   the local workspace for processing
# ARGUMENTS - * stream name [Fully qualified name]
#             * label name
sub download_label_contents {
  my ($self, $stream, $label) = @_;


  my $stream_label = $stream.'/...';
  $stream_label .= '@'.$label if $label !~ /_Latest$/;
  my $synced_files = $self->get_p4()->RunSync('-f', $stream_label);


  return $self->_check_empty($synced_files, "There was an error syncing. No files synced! $!");
}







# Check if a file exists in a depot already
# ARGUMENTS  - full_path [Fully qualified depot + filename]
sub exists_in_depot {
  my ($self, %args) = @_;

  my $filelog = $self->get_p4()->RunFilelog( $args{'full_path'} );
  
  if(@{ $filelog }) {
    return 1;
  } else {
    return 0;
  }
}




# Get the changelist details for the supplied changelist number
# ARGUMENTS  - changelist
sub get_changelist {
  my ($self, $changelist) = @_;

  $changelist = $self->get_p4()->RunDescribe($changelist);

  return $self->_check_empty($changelist, "Error for changelist $changelist. $!");

}







# Get changesets for stream [optionally between dates]
# ARGUMENTS  - stream name
#              start time
#              end time
sub get_changesets_for_stream {
  my ($self, $stream, $min_date, $max_date) = @_;
  my @changes;

  if (defined $min_date && !defined $max_date) {
    $max_date = '\@now';
  } 

  if (defined $min_date && defined $max_date) {
    @changes = @{$self->get_p4()->RunChanges('-l', '-s', 'submitted', "$stream...$min_date,$max_date")}
  } else {
    @changes = @{$self->get_p4()->RunChanges('-l', '-s', 'submitted', "$stream...")}
  }


  return @changes;
}




  
# Get the current working directory for this connection
sub get_cwd {
  my ($self) = @_;
  
  my $info = $self->get_p4()->RunInfo();

  return @{$info}[0]->{'clientCwd'};

}



# Get files in the changeset
# ARGUMENTS  - changeset
#              root stream path
sub get_files_in_changeset {
  my ($self, $changeset, $path) = @_;

  my $depotFiles = $self->get_p4()->RunFilelog('-c', $changeset, '-s', $path);


  return $self->_check_empty($depotFiles, "No files in $changeset under $path");

}





# STUB
sub get_workspaces_for_owner {
  my ($self, $owner) = @_;
}




# Returns a list of files in a specified depot
# ARGUMENTS  - depot [fully qualified depot location]
sub get_depot_files {
  my ($self, %args) = @_;

  my $files = $self->get_p4()->RunFiles('-e',  $args{'depot'} );

  return $self->_check_empty($files, "There are no files for $args{'depot'} $!");
}




# Run filelog on either a file or a depot path
# ARGUMENTS  - path [Fully qualifed path]
sub get_file_details {
  my ($self, $path) = @_;

  my $files = $self->get_p4()->RunFilelog($path);

  return $self->_check_empty($files, "Nothing at $path. $!");

}









# Get all the labels for this stream
# Note:  Use only the stream name instead of fully qualified name
# Searches using stream and appends _* wildcard
# ARGUMENTS - * stream name
#               owner
sub get_labels_for_stream {
  my ($self, $stream, $owner) = @_;

  if (!defined $stream) {
    $self->log("Sub get_labels_for_stream\n\tNeed stream name");
    return undef;
  }

  $owner = $self->_check_owner($owner);

  my $labels = $self->get_p4()->RunLabels('-e', $stream .'_*', '-u', $owner);

  return $self->_check_empty($labels, "No labels for stream $stream and $owner");

}





# Create the path for the package and return it
# ARGUMENTS  - label name
sub get_package_path {
  my ($self, $label_name) = @_;


  return $self->{'_DIRECTORY'} . "update_package\\$label_name.zip";

}




# Get All possible merge files for stream from parent
# ARGUMENTS  - Stream Name
sub get_possible_merges_for_stream {
  my ($self, $stream_name) = @_;

  my $mergefiles = $self->get_p4()->RunMerge('-n', '-r' ,'-S', $stream_name);
  return $self->_check_empty($mergefiles, "No files to merge for stream $stream_name");
}





# Search all streams for this stream
# ARGUMENTS - * stream name
#               owner 
sub get_specific_stream {
  my ($self, $name, $owner) = @_;

  if (!defined $name) {
    $self->log("Sub get_labels_for_stream\n\tNeed stream name");
    return undef;
  }
  $owner = $self->_check_owner($owner);
  
  my $streams = $self->get_p4()->RunStreams('-F', "Owner=$owner Name=$name");


  my @stream = $self->_check_empty($streams, "Could not find stream $name with owner $owner");
  return (scalar @stream ? $stream[0] : undef);
}





# Get all streams for owner
# ARGUMENTS - owner
sub get_streams_for_owner {
  my ($self, $owner) = @_;
  $owner = $self->_check_owner($owner);
 
  my $streams = $self->get_p4()->RunStreams('-F', "Owner=$owner");

  return $self->_check_empty($streams, "No streams for owner: $owner");
}



# Get all streams that have type = release (main streams: Aspen, Breckenridge, etc)
# ARGUMENTS  - None
sub get_release_streams {
  my ($self) = @_;

  my $streams = $self->get_p4()->RunStreams('-F', 'Type=release');

  return $self->_check_empty($streams, "No streams of type: release");
}




# Get all the streams that are service packs under the parent stream
# ARGUMENTS  - Parent Stream Name
sub get_service_pack_streams_for_parent {
  my ($self, $parent) = @_;

  # Check if the parent stream is fully qualified
  unless ($parent =~ m/^[\/]{2}[\w]+\//) {
    $parent = "//PulseCheck/$parent";  
  }


  my $streams = $self->get_p4()->RunStreams('-F', "Parent=$parent");
  return $self->_check_empty($streams, "No streams for parent: $parent");
}






# Merge files in changelist
# ARGUMENTS  - changelist number
#              stream name
#              file [fully depot qualified]
sub merge_changelist_files {
  my ($self, $changelist_number, $stream, $file) = @_;

  my $merge = $self->get_p4()->RunMerge('-c', $changelist_number, '-r', '-S', $stream, $file);

  return $self->_check_empty($merge, "Merge failed for Changelist $changelist_number at $stream in $file");


}












# Print out the contents of the file supplied. Must use fully qualified path
# ARGUMENTS  - depotFile
# RETURNS
#         Hash object with keys:
#         details  [File Details from perforce]
#         content  [single string xml]
sub print_file {
  my ($self, %args) = @_;

  my $file_contents = $self->get_p4()->RunPrint('-q', $args{'depotFile'} );

  my $file_info = {};

  # If the file does not exist or can't be found in perforce return
  unless (defined $file_contents) {
    return undef;
  }

  # Index 0 is a hash with file details and revision details, indexex 1+ contains the actual file content in chunks
  $file_info->{'detail'} = shift @{ $file_contents };

  my $file_content = '';
  # Join the array into a single string
  for my $chunk (@{ $file_contents }) {
    $file_content .= $chunk;
  }

  $file_info->{'content'} = $file_content;
  return $file_info;
}





# Process the xml files in cv_entries/mversion and combine them into updates.xml
#   If start and/or end cv number supplied, limit the cv entries to within this range
# ARGUMENTS  - * mversion
#                start_cv_number
#                end_cv_number
#                skip_entries  array_ref (This is a single value, or multiple values of entries to skip in Update.xml HOWEVER
#                                           these will be moved into the files directory to have the choice to run separetely)
#                skip_extras   if 'on' do not load the PulseCheck files or the cvperlmods
sub process_cv_entries {
  my ($self, $mversion, $start_cv_number, $end_cv_number, $skip_entries, $skip_extras) = @_;

  my $cv_entries_directory = $self->{'_DIRECTORY'} . 'cv_entries\\' . $mversion . '\\';

  # Step 0. Open an updates.xml file  (create a new one;)
  open my $updates_xml, '>', $self->{'_DIRECTORY'} . 'update.xml';
  print $updates_xml "<CV>\r\n";


  opendir my $cv_entries_directory_handle, $cv_entries_directory or $self->log("Error opening cv directory: $!"); 

  my @cv_files = readdir $cv_entries_directory_handle;




  my $last_cv_entry = 0;
  for my $cv_version (@cv_files) {
    $cv_version =~ m/^([\d]+)\.xml$/;
    if ($last_cv_entry < $1){
      $last_cv_entry = $1;
    }
  }


   # Print the EXTRAS section of the Update.xml
  my $extras;
  if ($skip_extras) {
    $extras = qq^
      <EXTRAS PERLMODS="N" SKIP_EXTRAS="$skip_extras">
        <SQL>UPDATE ORG SET VERSION='$last_cv_entry'</SQL>
      </EXTRAS>
      ^;
  }
  else {
    $extras = qq^
      <EXTRAS PERLMODS="Y" SKIP_EXTRAS="$skip_extras">
        <MOVEFILES>
          <FILE>\$ROOT\\pcng\\deploy_war.pl</FILE>
          <FILE>\$ROOT\\pcng\\deploy\\pcng.war</FILE>
        </MOVEFILES>
        <MOVEFOLDER>
          <FOLDER>\$ROOT\\link</FOLDER>
          <FOLDER>\$ROOT\\root</FOLDER>
          <FOLDER>\$ROOT\\dev</FOLDER>
          <FOLDER>\$ROOT\\idx</FOLDER>
          <FOLDER>\$ROOT\\utils</FOLDER>
          <FOLDER>\$ROOT\\sql</FOLDER>
          <FOLDER>\$ROOT\\ServiceBroker\\XferPulseCheckTriggersToHSF\\bin\\Release</FOLDER>
          <FOLDER>\$ROOT\\ServiceBroker\\XferPulseCheckTriggersToHSF\\logs</FOLDER>
          <FOLDER>\$ROOT\\ServiceBroker\\XferPulseCheckTriggersToHSF\\templates</FOLDER>
        </MOVEFOLDER>
        <SQL>UPDATE ORG SET VERSION='$last_cv_entry'</SQL>
      </EXTRAS>
     ^;
  }
  print $updates_xml $extras;



  for my $cv_file (@cv_files) {
    # Skip . and .. entries
    if($cv_file =~ /^[\.]{1,2}$/) {
      next;
    }

    # Check if cv_file is within the CV FILE RANGE
    unless ($self->_check_cv_range($cv_file, $start_cv_number, $end_cv_number) == 0){
      next;
    }

    # Get the last cv entry number
    $cv_file =~ m/^([\d]+)/;
    if ($last_cv_entry < $1) {
      $last_cv_entry = $1;
    }




    # 1. Check if this file is a script (.txt)
    if ($cv_file =~ m/\.txt$/) {
       move($cv_entries_directory . $cv_file,   $self->{'_DIRECTORY'} . 'files\\' . $cv_file);
    }
    else {
    # 2. File is a cv entry (.xml), append to updates.xml
      
      my $contents = '';
      # Only append the xml to the updates.xml file IF explicitly not skipped
      # If skipped move the file to the files/ directory to have the option of running later
      if ($self->_should_skip_cv_entry ($cv_file, $skip_entries)) {
        move($cv_entries_directory . $cv_file,   $self->{'_DIRECTORY'} . 'files\\' . $cv_file);
        my $version = $cv_file;
        $version =~ s/\.xml$//;
        $contents = '<UPDATE VERSION="'.$version.'"></UPDATE>';
      }
      else {
        my $file;
        unless (open $file, '<', $cv_entries_directory . $cv_file) {
          $self->log("Could not open $cv_file: $!");
          next;
        }

        while (my $line = <$file>) {
          $contents .= $line;
        }
      }

      print $updates_xml $contents;
    }

  }



  print $updates_xml '</CV>';

  close $updates_xml;
}





# Process the package verifier script and include it into zip
# ARGUMENTS  - None
sub process_verifier {
  my ($self) = @_;

  unless (-e $self->get_directory() . 'verifier\\package_verifier.pl') {
    $self->log("Package verifier script DNE");
    die "Package verifier script does not exist";
  }

  print $self->get_directory() .'verifier\\package_verifier.pl' . "<br /><br />";

  my $result = move($self->get_directory() . 'verifier\\package_verifier.pl', $self->get_directory() . 'package_verifier.pl')
  or die "Could not move package verifier: $!";

}





# Determine which cv_perl_mod.zip to grab for package. Default is to just
#    grab the highest numbered perl mod cvperlmods_516 > cvperlmods58 for example   
# ARGUMENTS  - None
sub process_perl_mods {
  my ($self) = @_;

  my $root = $self->{'_DIRECTORY'};
  my $files_path = $root.'files\\';
  my $source = $files_path.'modules\\cvperlmods\\';
  my $dest_zip = $files_path.'cvperlmods.zip';

  # Move the correct cv_perl_mod to the files directory 
  if (-e $dest_zip) {
    unlink $dest_zip;
  }

  if (-d $source) {
    my $zip = Archive::Zip->new();
    my $status = $zip->addTree($source, '');
    if ($status == AZ_OK) {
      $status = $zip->writeToFileNamed($dest_zip);
    }
    if ($status != AZ_OK) {
      $self->log('Zip error: '.$status);
    }
  }
  else {
    my $source_zip = $root.'cv_perl_mods\\cvperlmods_516.zip';
    
    if (-e $source_zip) {
      move($source_zip, $dest_zip) || $self->log("Could not move $source_zip to $dest_zip : $!");
    }
  }
  return;
}




# Resolve files in changelist and prepare for submit
# ARGUMENTS  - Changelist Number
#              Auto revert and delete changelist on conflict [Default 1]
sub resolve_files_in_changelist {
  my ($self, $changelist_number, $autoRevert) = @_;

  unless (defined $autoRevert) {
    $autoRevert = 1;
  }

  my $resolve = $self->get_p4()->RunResolve('-am', '-c', $changelist_number);

  # Check if resolve was successful
  if (scalar @{$resolve} == 0) {
    # Delete the changelist
    if ($autoRevert) {
      $self->delete_changelist($changelist_number);
    }
    return (0, $resolve);
  }

  # Check if resolve had any conflicts
  my ($merge_result, $diff_result, $resolve_result) = @{$resolve};

  unless (defined $diff_result) {
    if ($autoRevert) {
      $self->delete_changelist($changelist_number);
    }
    return (0, $resolve);
  }

  # Check for merging conflicts
  $diff_result =~m/([\d]+) conflicting\.?$/;
  my $number_of_conflicts = $1;
  unless ($number_of_conflicts == 0) {
    if ($autoRevert) {
      $self->delete_changelist($changelist_number);
    }
    return (0, $resolve);
  }


  return (1, $resolve);

}









# Add the .zip to perforce if user has selected save package
# ARGUMENTS  - label [name]
#            - save
#            - username
sub save_package_zip {
  my ($self, %args) = @_;

  # Only commit to perforce if user selected checkbox to save package
  unless ($args{'save'}) {
    return;
  }



  my $package_name = "//$self->{'_CLIENTNAME'}/update_package/$args{'label'}.zip";

  if ($self->exists_in_depot('full_path' => '//Updates/packages/' . $args{'label'} . '.zip') ) {
     $self->get_p4()->RunEdit('-t', 'binary', $package_name);
  } else {
     $self->get_p4()->RunAdd('-t', 'binary', $package_name);
  }
 

  my $checksum = $self->_calculate_local_package_checksum($args{'label'});

  my $description = <<EODESC;
$args{'username'} created $args{'label'}.zip
Checksum: $checksum
EODESC

  my $result = $self->get_p4()->RunSubmit('-d', $description);
  $self->log($result, 1);

  my $change = $self->get_p4()->FetchChange($result->[0]->{'change'});

  $self->log($change, DUMP_CONTENT);
  

}





# Submit the pending changelist into perforce
# ARGUMENTS  - description
sub submit_changelist {
  my ($self, $description) = @_;

  my $result = $self->get_p4()->RunSubmit('-d', $description);

  if($result) {
    return 1;
  }
  
  $self->log("Done submitting with ERROR", DUMP_CONTENT);
  return 0;



}






# Submit a changelist that was already created
# ARGUMENTS  - changelist number
#              [optional] description
sub submit_specific_changelist {
  my ($self, $changeset, $description) = @_;
  my $result;

  # Changelist was created without a description
  if (defined $description) {
    $result = $self->get_p4()->RunSubmit('-c', $changeset, '-d', $description);
  } else {
    $result = $self->get_p4()->RunSubmit('-c', $changeset);
  }

  if ($result) {
    return 1;
  }
  return 0;

}














# ---------------------------------------------------------------------------------------
# Private Functions ---------------------------------------------------------------------
# ---------------------------------------------------------------------------------------


# Calculage local package .zip checksum using MD5
# ARGUMENTS  - label name
sub _calculate_local_package_checksum {
  my ($self, $label_name) = @_;

  my $package_name = $self->{'_DIRECTORY'} . "update_package\\$label_name.zip";

  open my $file_handle, '<', $package_name or die "Could not open $package_name. $!";
  my $digest = Digest::MD5->new;
  
  $digest->addfile($file_handle);
  
  my $md5 = $digest->hexdigest;

  close $file_handle;
  return $md5;

}





# Check if the cv file is within the supplied cv range. This is totally optional
#   Returns 0 if within bounds or 1+ if out of bounds
# ARGUMENTS  - cv_filename
#              start cv number [Can be undef]
#              end cv number  [Can be undef]
sub _check_cv_range {
  my ($self, $cv_file, $start_cv_number, $end_cv_number)  = @_;

  $cv_file =~ /([\d]+)\.[\w]{3}/;
  my $cv_number = $1;
  my $return_type = 0;

  if (defined $start_cv_number && $start_cv_number != 0) {
     if ($cv_number < $start_cv_number) {
         $return_type++;
     }
  }

  if (defined $end_cv_number && $end_cv_number != 0) {
     if ($cv_number > $end_cv_number) {
         $return_type++;
     }
  }

  return $return_type;

}






# Determine if the P4 api call returned any objects
sub _check_empty {
  my ($self, $objects, $message) = @_;

  if (!scalar @{ $objects }){
    $self->log($message);
    return undef;
  }

  return @{ $objects };
}




# Determine if owner var has been passed
# If not, return $self[OWNER]
sub _check_owner {
  my ($self, $owner) = @_;

  if (!defined $owner) {
    return $self->get_owner();
  }

  return $owner;

}







# Get P4 errors
sub _get_errors {
  my $self = shift;

  return $self->get_p4()->Errors();

}




# Init the client using root_dir + username as root
# ARGUMENTS  - None
sub _init_client {
  my ($self) = @_;

  my $client = $self->get_p4()->FetchClient( $self->{'_CLIENTNAME'} );
  if (defined $self->{'NONDEFAULT_CLIENTNAME'}){
    # Use merging workspace
     $client->_Root( MERGING_WORKSPACE_ROOT );  
  } 
  else {
     $client->_Root( $self->{'_DIRECTORY'} );
  }
  $client->_Owner( $self->{'_OWNER'} );
  $client->_Host( $self->{'_SERVER'} );
  $client->_SubmitOptions( 'SubmitUnchanged' );
  
  $self->log($client, 1);

  $self->get_p4()->SaveClient($client);


}





sub _remove_dev_dirs {
  my ($self) = @_;

  my $root_dir = $self->{'_DIRECTORY'} . 'files\\';


  remove_tree($root_dir.'root\\t',
              $root_dir.'link\\PIE\\t',
              $root_dir.'pcng\\src',
              $root_dir.'pulsecheckScanner',
              $root_dir.'modules',
              { 'verbose' => 0, 
                'error'   => \my $errors
              });

  if($errors) {
    $self->log($errors);
  }

}




# Semi Private function, really should only be used for debugging connection
sub _reveal_info {
  my ($self) = shift;
  my $info = $self->get_p4()->Run('info');

  return @{$info}[0];
}





# Check if the cv file should be skipped
# ARGUMENTS  - cv_file [version number]
#              skips   [array_ref of skipped entries]
sub _should_skip_cv_entry {
  my ($self, $cv_file, $skips) = @_;

  unless (defined $skips) {
    return 0;
  }

  # Check if any values in skip, if not return
  unless (ref $skips eq 'ARRAY') {
    return 0;
  }

  $cv_file =~ m/^([\d]+)/;
  my $cv_version_number = $1;


  for my $skip (@{ $skips }) {
    if ($skip == $cv_version_number) {
      return 1;
    }
  }




  return 0;
}











# Initialize the log file and mark a timestamp header
sub _init_log {
  open my $errors_log, '>>', WEBROOT . 'errors.log' or warn "Can't open errors.log: $!";

  my $time = localtime;
  print $errors_log "\n\n\n\n[$time] ----------------------------------------------------\n\n";
  close $errors_log;
}


# Log message to file and console if VERBOSE
# ARGUMENTS - message
#             dumper [1,0]
sub log {
  my ($self, $message, $dumper) = @_;

  if ($dumper){
    $message = Dumper $message;
  }

  if ($self->get_verbose) {
    print $message . "\n";
  }

  open my $errors_log, '>>', WEBROOT.'errors.log' or warn "Can't open errors.log: $!";
  
  my $filesize = -s $errors_log;
  if ($filesize > 1000000) {
    # If errors file is greater than 1mb, truncate it
    truncate $errors_log, 0;
  }
  my $p4_errors = $self->_get_errors();
  if (defined $p4_errors) {
    print $errors_log $message .  "\n\t" . $p4_errors . "\n"; 

  }



  close $errors_log;



}










# Before ending script, cleanly disconnect from perforce server
sub DESTROY {
  my $self = shift;
  $self->get_p4->Disconnect();
 


  
}


1;
