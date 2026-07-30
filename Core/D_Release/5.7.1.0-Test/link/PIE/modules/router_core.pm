package router_core;

use strict;
use LWP;
use POE;
use corelib;
use Net::FTP;
use File::Copy;
use File::Path;
use ATNA::Channel;
use HTTP::Request;
use IO::Socket::SSL;
use outbound::DBUpdates;
use Storable qw(lock_store lock_retrieve);
use Archive::Zip qw( :ERROR_CODES :CONSTANTS );
use Win32::File qw/GetAttributes SetAttributes/;

use constant {
	'FAIL'    => 0,
	'SUCCESS' => 1,
	'HTTP_OK' => 200,
};

sub new {
	my $class = shift;
	my $self = {};

	bless( $self, $class );

	ref $self ? $self : undef;
}

sub process_message {
	my $self     = shift;
	my $heap     = shift;
	my $alias    = shift;
	my $zipfile;
	my $protocol = $heap->{options}->{protocol}->{val};

	$self->{now}               = localtime();
	$self->{root}              = $heap->{paths}->{root};
	$self->{trace}             = $heap->{msgtrace};
	$self->{queue}             = $heap->{queuelist}->{sourcequeue};
	$self->{logger}            = $heap->{logger};
	$self->{options}           = $heap->{options};
	$self->{protocol}          = $protocol;
	$self->{'dbupdate'}        = DBUpdates->new();
	$self->{message_id}        = ($heap->{'message id'} ? $heap->{'message id'} : $heap->{'message_id'});
	$self->{outbound_globals}  = $heap->{config_global};
	$self->{supportedformats}  = $heap->{options}->{supportedformats}->{val};
	$self->{queue_files_temp}  = [];
	$self->{destination_rules} = $heap->{destination_rules};

	## file queue should always be there ##
	##
	if (-d "$self->{queue}") {
		$self->{queue_files} = $self->_get_queue_files( $heap );
		if (scalar(@{$self->{queue_files}})) {
			$self->check_connections();
			if($self->{error}) {
				for my $filename (@{$self->{queue_files}}) {
					$self->{filename} = $filename;
					my $tmp = $self->_flush_queue();
					$heap->{files}->{$filename}->{ack} = $self->{errorcode}.'^'.$self->{error};
					$self->{logger}->add_info($self->{message_id},$self->{errorcode},$self->{error});
				}
			}
			else {
				if ($heap->{msgtrace}) {
					if ($heap->{msgtrace}->{trace_on}) {
						$heap->{msgtrace}->{add}->("protocol $protocol");
					}
				}
				$self->_route_queue_files($heap, $alias, $protocol);
				if ($heap->{msgtrace}->{trace_on}) {
					$heap->{msgtrace}->{write}->((caller(0))[1..3]);
				}				
			}
		}
		else {
			$self->{error} = 'No queue files';			
		}
	}
	else {
		$self->{error} = "Error critical no source queue defined for routing $self->{queue}";
		print STDERR "[$self->{now}] $self->{error}\n";
	}
	
	## if routing failed
	##
	if($self->{error}) {
		## if zip was used then restore files
		if ($self->{options}->{zipqueuefiles}->{val} eq 'Y') {
			my $zipfile = $self->{filename};
			unless($self->_unzip_restore($zipfile, $heap->{queuelist}->{sourcequeue})) {
				print STDERR "[$self->{now}] Error failed to restore zip file $zipfile\n";
			}
			corelib::remove_file("$heap->{queuelist}->{sourcequeue}\\$zipfile");
		}
		## requeue messages
		$self->_requeue_messages($heap);
		print STDERR "[$self->{now}] Error failed to restore zip file $zipfile\n";
		
		return 0;		
	}
	
	## routing succeeded, delete router recovery file
	my $router_recovery_file = $heap->{'queuelist'}->{'tempdir'}."\\\\".$heap->{'instance_id'}.'_router_recover';
	if (-e "$router_recovery_file") {
		corelib::remove_file("$router_recovery_file");
	}
	
	return 1;
}

sub _route_queue_files {
	my ($self, $heap, $alias, $protocol) = @_;

	## CHECK SUPPORTED FORMATS
	## Applies to Outbound
	##
	for my $filename (@{$self->{queue_files}}) {
		my $suppflag  = 0;
		my $extension = $1 if ($filename =~ /^.*\.(.*)$/);
		for my $supptype (split/\:/,$self->{supportedformats}) {
			if (lc($extension) eq lc($supptype)) {
				$suppflag = 1;
				last;
			}
		}

		if (! $suppflag) {
			$heap->{files}->{$filename}->{ack} = 'PE_69^'.$filename;
		}
	}

	## What am I routing ? Where to ?? ##
	## Types  are: FTP:FTP || SERVER:MAP DRIVE
	## Values are: ftp     || server
	##
	my $delete_file_flag  = 0;

	## ZIP FILES BEFORE ROUTING
	##
	if ($self->{options}->{zipqueuefiles}->{val} eq 'Y') {
		if ($heap->{msgtrace}->{trace_on}) {
			$heap->{msgtrace}->{add}->("Zip files enabled");
		}
		if ($self->_zip_queue()) {
			if ($heap->{msgtrace}->{trace_on}) {
				$heap->{msgtrace}->{add}->("Zip file name $self->{filename}");
			}
			$delete_file_flag = 1;
			@{$self->{queue_files_temp}} = @{$self->{queue_files}};
			@{$self->{queue_files}} = ();
			push @{$self->{queue_files}}, $self->{filename};
		}
	}

	## Begin routing either FTP or MAP DRIVE
	##		
	if (lc($protocol) eq 'ftp') {
		$self->_ftp($heap,$alias);
	} elsif (lc($protocol) eq 'server') {
		$self->_mapdrive($heap,$alias);

		if ($self->{error}) {
			print STDERR "[$self->{now}] Router error code: $self->{error}\n";
		}
	} else {
		$self->{error}   = 'PE_71^'.$protocol;
	}
		
	## THIS WILL APPLY SUCCESS TO ALL OR 
	## FAILURE TO ALL FILES IN ZIP FILE
	## 
	if ( $delete_file_flag ) {
		@ { $self->{ 'queue_files' } } = @ { $self->{ 'queue_files_temp' } };

		if ( ! $self->_flush_queue( $delete_file_flag ) ) {
			$self->{ 'results' }->{ $self->{ 'filename' } } = 'PE_72^' . $self->{ 'flush_message' };
		}
		delete $self->{ 'queue_files_temp' };
	}			
}

sub _db_update {
	my $self = shift;
	my $file = shift;
	my $heap = shift;

	if ($file =~ /\.zip$/) {
		## Loop through all files and update
		##
		for my $file (@{$self->{queue_files_temp}}) {
			if (exists $heap->{files}->{$file}) {
				$heap->{files}->{$file}->{ack} = ( $self->{error} ? $self->{error}.' - '.$file : '' );
				$self->{'dbupdate'}->process_dbupdates($heap,$file);
			}
		}
	} else {
		## Single update
		##
		$heap->{files}->{$file}->{ack} = ( $self->{error} ? $self->{error}.' - '.$file : '' );
		$self->{'dbupdate'}->process_dbupdates($heap,$file);
	  }

	corelib::remove_file($heap->{queuelist}->{sourcequeue}.$IBEX::DIR.$file);
}

sub _zip_queue {
	my $self          = shift;
	$self->{filename} = $self->{options}->{zipfileprefix}->{val}.'_'.time().'.zip';

	my $zipobj      = Archive::Zip->new();
	my $zipfilepath = $self->{queue}."\\".$self->{filename};
	
	for my $file (@{$self->{queue_files}}) {
		next if ($file =~ /\.zip$/i);
		my $filepath = $self->{queue}."\\".$file;
		$zipobj->addFileOrDirectory($filepath);
	}

	unless($zipobj->writeToFileNamed( "$zipfilepath" ) == AZ_OK) {
		if (-e "$zipfilepath" ) {
			unless(unlink("$zipfilepath")) {
				print STDERR "[$self->{now}] Error failed to remove zip file $self->{filename}\n";
			}
		} else {
			print STDERR "[$self->{now}] Error failed to create $zipfilepath\n";
		  }

		$self->{filename} = '';
		return 0;
	}

	## Remove files from queue leaving zip file only
	##
	for my $file (@{$self->{queue_files}}) {
		corelib::remove_file($self->{queue}."\\".$file);
	}

	return 1;
}

sub _mapdrive {
	my $self   = shift;
	my $heap   = shift;
	my $alias  = shift;

	if ($self->check_drive()) {
		## If source and destination the same then skip copy
		##
		if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("source drive: $self->{queue}");
				$self->{trace}->{add}->("target drive: $self->{drive}");
		}

		if ($self->{queue} ne $self->{drive}) {
			for my $filename (@{$self->{queue_files}}) {
				if (! copy("$self->{queue}\\\\$filename","$self->{drive}\\\\$filename") ) {
					$self->{error} = 'PE_73^';
					$self->{results}->{$filename} = 'PE_73^'."$filename - $!";

					if ($self->{trace}->{trace_on}) {
						$self->{trace}->{add}->("copy failed file: $filename - $!");
					}
				} else {
					## update db
					##
					$self->_db_update($filename,$heap);
				  }
			}
		} else {
			## Loop through and do all updates
			##	
			for my $filename (@{$self->{queue_files}}) {
				$self->_db_update($filename,$heap);
			}
		}
	} else {
		$self->{error} = 'PE_73^'.$self->{drive_error};
	  }

	return;
}

## note: need to capture this error check prior to routing
## public method
##
sub check_drive {
	my $self   = shift;
	my $drive  = $self->{options}->{mapdrive}->{val};
	my $retval = 1;

	## Must have a value
	##
	unless ($drive && $drive =~ /\S/) {
		$self->{drive_error} = "Empty mapdrive option value";
		return 0;
	}

	$drive =~ s/\$+root\$+/$self->{root}/ig if ($drive =~ /\$root\$/ig);

	if ($drive =~ /^[a-z]\:/ig) { ## letter mapping
		$drive =~ s/\\+/\\/;
		$drive =~ s/\\/\\\\/;
	} elsif($drive =~ /^\\/) {    ## unc mapping
		$drive =~ s/^\\+//;
		$drive =~ s/\\+/\\/;
		$drive =~ s/\\/\\\\/;

		$drive = "\\\\".$drive;
	}

	if (! -d "$drive") {
		if ($drive !~ /^\\/) {
			## Does the letter mount point exist locally
			##
			$drive =~ /^([a-zA-Z]\:)/;
			my $driveletter = $1;
			if ($driveletter && -d "$driveletter\\") {
				eval {mkpath("$drive");};
				if ($@) {
					$self->{drive_error} = "$drive ".'Failed to create directory path';
					$retval = 0;
				} else {
					$self->{drive} = $drive;
				  }
			} else {
				## No drive letter present in option
				## Do default dynamic build and recheck
				## Default path \ibex\link\pie\link\ + mapdrive OPTION value
				##
				my $dynamic_drive_path = $self->{outbound_globals}->{sourcequeue}->{name}."\\\\".$drive;
				if (-d "$dynamic_drive_path") {
					$self->{drive} = $dynamic_drive_path;
				} else {
					eval {mkpath("$dynamic_drive_path");};
					if ($@) {
						$self->{drive_error} = "$dynamic_drive_path ".'Failed to create directory path';
						$retval = 0;
					} else {
						$self->{drive} = $dynamic_drive_path;
					  }
			  	  }
			  }
		} else {
			$self->{drive_error} = "UNC share does not exist - $drive";
			$retval = 0;
		  }
	} else {
		$self->{drive} = $drive;
	  }

	return $retval;
}

sub _ftp {
	my $self  = shift;
	my $heap  = shift;
	my $alias = shift;

	my $error;
	my $result = 1;

	my $ftp = $self->_set_ftp();
	return 0 unless(ref($ftp));

	my $ftp_user     = $self->{options}->{username}->{val};
	my $ftp_drive    = $self->{options}->{ftpdrive}->{val} || '.';
	my $ftp_password = $self->{options}->{password}->{val};

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("user: $ftp_user");
		$self->{trace}->{add}->("drive: $ftp_drive");
		$self->{trace}->{add}->("password: $ftp_password");
	}

	if (! $ftp->login("$ftp_user","$ftp_password")) {
		$self->{error} = 'PE_74^'.$ftp->message;
		return 0;
	};

	if (! $ftp->binary()) {
		$self->{error} = 'PE_75^'.$ftp->message;
		return 0;
	}

	if ($ftp_drive && ! $ftp->cwd("$ftp_drive")) {
		$self->{error} = 'PE_76^'.$ftp->message;
		return 0;
	}

	for my $filename (@{$self->{queue_files}}) {
		if ( $self->{options}->{security}->{val} ne 'none' ) {
			if ($self->_apply_encryption($filename) ) {
				$filename = $self->{newfilename} if $self->{newfilename};
			} else {
				$self->{results}->{$filename} = 'PE_77^'.$filename;
				$result = 0;
				next;
			  }
		}

		eval {my $retval = $ftp->put("$self->{queue}\\\\$filename");};

		if ( $ftp->code !~ /^22/ || $@ ) {
			$self->{results}->{$filename} = 'PE_78^'.$filename.' - '.$ftp->message;
			$self->{error} = 'PE_78^';
			$result = 0;
		} else {
			## DB Update
			##
			$self->_db_update($filename,$heap);
		}
	}

	$ftp->quit;

	return $result;
}

## This will delete the queue file.
##
sub _flush_queue {
	my $self             = shift;
	my $delete_file_flag = shift;

	my $filename = $self->{filename};

	if (corelib::remove_attributes("$filename")) {
		if ($self->{error} && $filename =~ /\.zip$/i ) {
			if (! unlink("$self->{queue}\\\\$filename")) {
				$self->{flush_message} = "$filename - $!";
				return 0;
			}
		}
			
		unless( ( lc($self->{protocol}) eq 'server'  && 
			($self->{queue} eq $self->{drive}) && $delete_file_flag) ||
			($self->{error} && $self->{options}->{intervaltype}->{val} =~ /batch/i) ) { 
				if (! unlink("$self->{queue}\\\\$filename")) {
					$self->{flush_message} = "$filename - $!";
					return 0;
				}
		}
	} else {
		return 0;
	  }

	return 1;
}

sub _get_queue_files {
  my $self = shift;
  my $heap = shift;
  
  # Open directory
  if (! opendir(DIR,"$self->{queue}") ) {
    $self->{logger}->add_info($self->{message_id},'PE_10',sprintf ("%s: %s", $self->{queue}, $! ) );
    return [];
  }
  
  my @files;
  while (defined (my $filename = readdir(DIR) ) ) {
    next if $filename =~ /^\.\.?$/; # skip . and ..
    
    push @files,$filename;
  }
  
  return \@files;
}


## This whole security part should really be in a module by itself
## other programs/modules may need some form of protection that can
## be applied from PIE at the root level
##
## still need to test this part
##
sub _apply_encryption {
	my $self         = shift;
	my $filename     = shift;
	my $type         = $self->{options}->{security}->{val};
	my $filepath     = "$self->{queue}\\\\$filename";
	my $return_value = 0;

	##
	## current supported types
	## PGP
	##	2 distribution types supported
	##	GNU distribution and Network Associates
	##	GNU executable 		      : gpg.exe
	##	Network Associates executable : pgp.exe
	##
	## <val>$$pgppath$$ -e $$file$$ $$pgpkey$$</val>

	## this should go in xml file ##
	my %response = (
			'pgp' => 'ciphertext file',
			'gpg' => ''
	);

	if (lc($type) eq 'pgp') { ## applys to pgp or gpg types ##

		my $pgpkey    = $self->{options}->{pgpkey}->{val};
		my $pgppath   = $self->{options}->{pgppath}->{val};
		my $pgpformat = $self->{options}->{pgpformat}->{val};

		my $dist_type = ($pgppath =~ /gpg\.exe$/i ? 'gpg' : 'pgp');
 
		$pgpformat =~ s/\$+pgppath\$+/$pgppath/;
		$pgpformat =~ s/\$+file\$+/$filepath/;
		$pgpformat =~ s/\$+pgpkey\$+/$pgpkey/;
		my $results;
		open(FH,"$pgpformat |");
			while(<FH>) {
				chomp;
				$results .= $_;
			}
		close FH;
	
		my $newfilename = $filename.'.'.$dist_type;	
		if ($response{$dist_type} =~ /$results/ig && -e "$self->{queue}\\\\$newfilename") {
			## MOVE ORIGINAL FILE TO BACKUP
			##
			if (! $self->_flush_queue($filename)) {
				print STDERR "[$self->{now}] $0 Failed to delete $filename $!\n";
				$self->{results}->{$self->{filename}} = 'PE_79^'.$self->{flush_message};
			}	

			$self->{newfilename} = $newfilename;	
			$return_value = 1;
		}
	}

	return $return_value; 
}

## verify connectivity prior to attempting transport
##
sub check_connections {
	my $self = shift;

	my $retval   = 1;
	my $protocol = $self->{ 'options' }->{ 'protocol' }->{ 'val' };

	if ( $protocol eq 'FTP' ) {
		unless( ref $self->_set_ftp() ) {
			$retval = 0;
			$self->{ 'errorcode' } = 'PE_80';
		}
	} elsif ( $protocol eq 'SERVER' ) {
		unless( $self->check_drive() ) {
			$retval = 0;
			$self->{ 'error' }     = $self->{ 'drive_error' };
			$self->{ 'errorcode' } = 'PE_73';
		}
	} else {
		return $retval;
	}

	return $retval;
}

sub _set_ftp {
	my $self = shift;
	
	my $ftp_port = ($self->{options}->{ftpport}->{val} =~ /\d+/ ? $self->{options}->{ftpport}->{val} : 21);
	my $ftp_host = $self->{options}->{ftphost}->{val};

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("host: $ftp_host");
		$self->{trace}->{add}->("port: $ftp_port");
	}

	my $ftp = Net::FTP->new($ftp_host, Port => $ftp_port) || undef;

	unless(ref($ftp)) {
		$ftp = undef;
		$self->{error} = 'HOST: '.$self->{options}->{ftphost}->{val}.' : '.$self->{options}->{ftpport}->{val} || 21;
		print STDERR "[$self->{now}] Error router FTP failed connection for host: $ftp_host and port: $ftp_port\r\n";
	}

	return $ftp;
}

## Recovers failed routing from previous session 
## called from new outbound session
## 
sub router_recover {
        my ($self,$kernel,$session,$heap,$alias) = (shift(@_),@_[KERNEL, SESSION, HEAP],$_[KERNEL]->alias_list($_[SENDER]));
	my ($type,$parent,undef) = (split/\_/,$alias,3);

	my $ctr = 0;
        my $empty_file_flag = 0;
	my $now = localtime();
	my @zipqueuefiles = ();

	$self->{queue}      = $heap->{queuelist}->{sourcequeue};
	$self->{'dbupdate'} = DBUpdates->new();

        ## This is for test mode ONLY
        ##

	if ( -s $heap->{'router_recover_file'} == 0 ) {
          $empty_file_flag = 1;
	  $heap->{'files'} = {};
	  $heap->{'router_recover_file'} .= '_test';
        } else {
	    $heap->{'files'} = lock_retrieve($heap->{'router_recover_file'});
        }

	## If router queue is a zip file unzip contents
	## QBuild is skipped during recovery so rebuild
	## the queuelist here
	##
	if (! opendir(DIR,"$heap->{queuelist}->{sourcequeue}")) {
		print STDERR "[$now] Error router recovery failed to open sourcequeue $heap->{queuelist}->{sourcequeue}\r\n";
	} else {
		@zipqueuefiles = (grep{/^.*\.zip$/}readdir(DIR));
		closedir(DIR);
	  }


	if (scalar(@zipqueuefiles) > 1) {
		## CRITICAL Problem should only be 1 zip file per process run
		## leave file alone write error and shutdown session
		##
		print STDERR "
		[$now] Error router recovery MULTIPLE zip files detected\r\n
		\t Error router recovery shutting down outbound session\r\n
		\t 1. Error router recovery manually extract files and delete zip file\r\n
		\t 2. Error router recovery restart outbound interface after step 1 above\r\n";

		$kernel->post($alias,'shutdown');
		return;
	} elsif(scalar(@zipqueuefiles) == 1) {	
		my $zipfile = $heap->{queuelist}->{sourcequeue}."\\\\".$zipqueuefiles[0];
		if (corelib::remove_attributes("$zipfile")) {
			if (-e $zipfile) {
                                if ( $empty_file_flag ) {
                                  ## test mode means no updates so do not send any billing or charts
                                  ##
                                  if ( $zipfile =~ /^.*(\.hl7|\.pdf)$/i ) {
                                    next;
                                  }
                                }
				unless($self->_unzip_restore($zipfile,$heap->{queuelist}->{sourcequeue})) {
					print STDERR "[$now] Error zip file $zipfile files not extracted and restored\r\n";
					## Re-queue ibex #'s for next process and clear files
					##
					$self->_requeue_messages($heap);

					## Delete zip file
					##
					unless(unlink("$zipfile")) {
						print STDERR "[$now] Error router recovery failed to remove zip file $zipfile\r\n";
					}
					$kernel->post($alias,'schedule');
					return;
				}
			}
		}
	}

	## All files should be back in router source queue at this point
	##
	$heap->{'message_stack'} = $self->_get_queue_files( $heap );

	## Delete files from heap for updates that have already been updated
	##
	for my $file (@{$heap->{'message_stack'}}) {
		unless(exists $heap->{'files'}->{$file}) {
			delete $heap->{'message_stack'}->[$ctr];
			$ctr++;
		}
		
	}

	my $msgid_list;
	for my $file (keys %{$heap->{'files'}}) {
		for my $ibex (keys %{$heap->{'files'}->{$file}}) {
			next if $ibex eq 'ack';
			if (ref $heap->{'files'}->{$file}->{$ibex}->{'message_id'}) {
				for my $id (keys %{$heap->{'files'}->{$file}->{$ibex}->{'message_id'}}) {
					$msgid_list .= ' | '.$id;
				}
			} else {
				$msgid_list .= ' | '.$heap->{'files'}->{$file}->{$ibex}->{'message_id'};
			  }
		}
	}

        ## Used to test recovery
        ##
	if ( $empty_file_flag ) {
           $msgid_list = ' Recovery file empty';
        }

	$heap->{close_message_id} = $heap->{logger}->add_hl7('',$heap->{'path'}, {'lname' => 'BILLING', 'fname' => 'REPORTS'} );   
	$heap->{logger}->update_hl7($heap->{close_message_id}, $heap->{'path'}, {'message_type'  => 'ROUTER RECOVERY',
										 'message_event' => "PROTOCOL ($heap->{options}->{protocol}->{val})",
										 'site' => 0}
	);

	$heap->{logger}->add_info($heap->{close_message_id},'PM_39'," - RECOVERED MESSAGE IDS - $msgid_list");
	$kernel->post($alias,'route message');
}

sub _unzip_restore {
	my $self        = shift;
	my $zipfile     = shift;
	my $sourcequeue = shift;

	my $now     = localtime();
	my $result  = 1;
	my $zipobj  = Archive::Zip->new();
	my $status  = $zipobj->read($zipfile);

	if ($status == AZ_OK) {
		foreach my $file ($zipobj->memberNames()) {
                        my $filename;
			if ( $file =~ /\/|\\/ ) {
                          $file =~ /^.*(\/|\\)(.*)$/;
                          $filename = $2;
                        } else {
                            $filename = $file;
                          }

			my $filepath = $sourcequeue."\\\\".$filename;
			$zipobj->extractMember("$file", "$filepath");
		}

		unless(unlink("$zipfile")) {
			$result = 0;
			print STDERR "[$now] Error router recovery failed to remove zip file $zipfile\r\n";
		}
	} else {
		$result = 0;
		print STDERR "[$now] Error router recovery failed to remove zip file $zipfile\r\n";
	  }

	return $result;
}

sub _requeue_messages {
	my ($self, $heap) = @_;
	for my $file (keys %{$heap->{'files'}}) {
		for my $ibex (keys %{$heap->{'files'}->{$file}}) {
			next unless($ibex =~ /\d+/);
			$self->{'dbupdate'}->requeue($heap,$ibex);
		}
	}	
}


1;
