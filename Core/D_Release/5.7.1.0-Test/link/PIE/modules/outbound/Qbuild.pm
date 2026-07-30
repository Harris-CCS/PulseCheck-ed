package Qbuild;

use strict;
use POE;
use corelib;
use TPED::DB;
use libcore02;
use File::Path;
use File::Find;
use File::Copy;
use base qw(PIE::OUTBOUND);
use Win32::File qw/SetAttributes/;

sub new {
  my $class  = shift;
  my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
  my $self   = {};
  bless($self,$class);

  unless(ref($self)) {
    $self = undef;
    $kernel->post($alias,'schedule') unless($alias =~ /admin/i);
    return undef;
  }

  ## The admin session uses qbuild for HIE
  ##
  unless($alias =~ /admin/i) { 
    $self->{'trace'} = $heap->{msgtrace};
    $self->{'paths'} = $heap->{paths};

    if ($self->{msgtrace}->{trace_on}) {
      $self->{msgtrace}->{write}->((caller(0))[1..3]);
    }
  }

  return $self;
}

sub build_queue_list {

  my $self  = shift;
  my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
  
  my $code        = $heap->{code};
  my $config      = $heap->{config};
  my $logger      = $heap->{logger};
  my $options     = $heap->{options};
  my $error_time  = corelib::errortime();
  my $root_queue  = $heap->{config_global}->{rootqueue}->{name};
  my $source_root = $heap->{config_global}->{sourcequeue}->{name};

  $self->{'db'}   = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
  $self->{'data'} = $heap->{data};

  $heap->{'queuelist'}        = {};
  $heap->{'queuefiles'}       = [];
  $heap->{'24hrlogflag'}      = 0;
  $heap->{'process_adtbill'}  = 0;
  $heap->{data}->{temp}->{uniqueibex} = {};
  $heap->{custom_process}->{'24hourlog'} = 0;

  unless(-d "$source_root") {
   print STDERR "[$error_time] Error outbound qbuild $heap->{path} failed source root $source_root dir check $!\r\n";
   return [];
  }

  $heap->{queuelist}->{tempdir}    = $source_root.$IBEX::DIR.'tempfiles'.$IBEX::DIR.'outbound'.$IBEX::DIR.$heap->{path};
  $heap->{queuelist}->{sourceroot} = $source_root;

  $options->{queue}->{val} = $self->_check_path($options->{queue}->{val});
  my $source_directory = (-d $options->{queue}->{val} ? $options->{queue}->{val} : $root_queue.'\\\\'.$options->{queue}->{val});

  ## HIE interface trigger file queue
  ##
  if ( $heap->{'code'} =~ /hie/i ) {
    if ( $options->{'interfacetype'}->{val} =~ /t/i    || 
       ( $options->{'interfacetype'}->{val} =~ /r/i  && 
         exists $options->{'usealternateengine'}     && 
         $options->{'usealternateengine'}->{'val'} eq 'YES' ) ) {
           $heap->{'paths'}->{'hieadtqueue'} = $source_directory = $heap->{'paths'}->{'hiequeue'}. "outbound\\ccd\\hieadt";
    }
  }

  ## Source Queue for patients being processed
  ## this is where the ibex# is created to
  ##
  unless(-d "$source_directory") {
    print STDERR "[$error_time] Error outbound qbuild $heap->{path} failed queue check $source_directory $!\r\n";
    return [];
  }

  $heap->{queuelist}->{queue} = $source_directory;

  unless(-d "$heap->{queuelist}->{tempdir}") {
    unless(mkpath("$heap->{queuelist}->{tempdir}")) {
      print STDERR "[$error_time] Error failed to create $heap->{queuelist}->{tempdir} $!\r\n";
    }
  }

  ## also build a source and backup queue entry here
  ## for router sourcequeue
  ## All other prior directories should exist
  ## if either of these two do not, create them
  ##
  $options->{sourcequeue}->{val} = $self->_check_path($options->{sourcequeue}->{val});
  my $source_queue = ( $options->{sourcequeue}->{val} =~ /^\\+/ || $options->{sourcequeue}->{val} =~ /\:/ ?
                       $options->{sourcequeue}->{val} : $source_root.'\\\\'.$options->{sourcequeue}->{val} );
  
  $heap->{queuelist}->{sourcequeue} = $source_queue;

  ## Router Recover Trigger
  ##
  ## This a recovery for failed previous session
  ##
  if ($heap->{'code'} !~ /hie/i && exists $heap->{'router_recover'} && $heap->{'router_recover'}) {
    if (exists $heap->{'router_recover_file'} && -e "$heap->{'router_recover_file'}") {
      delete $heap->{'router_recover'};
      $kernel->post($alias,'router recover',$heap->{'router_recover_file'});
      return; 
    }
  }

  if (! -d "$source_queue") {
    print STDERR "[$error_time] Error outbound qbuild $heap->{path} failed source queue check $source_queue $!\r\n";
    unless( mkpath( "$source_queue" ) ) {
      print STDERR "[$error_time] Error failed to create $source_queue $!\r\n";
    }
  }

  if (lc($code) eq 'bil' || lc($code) eq 'txt') {  
    ## backupqueue
    ##
    my $backup_queue = $source_root.'\\\\'.$options->{backupqueue}->{val};
    unless(-d "$backup_queue") {
      print STDERR "[$error_time] Error outbound qbuild $heap->{path} failed backup queue check $!\r\n";
      unless( mkpath( "$backup_queue" ) ) {
        print STDERR "[$error_time] Error failed to create $backup_queue $!\r\n";
      }
    }

    $heap->{queuelist}->{backupqueue} = $backup_queue || '';

    if ( -d $heap->{ 'queuelist' }->{ 'backupqueue' }
         && exists $options->{ 'datecheck' }
         && $options->{ 'datecheck' } =~ /\d+/  ) {
           $self->_remove_older_backup_files( 'heap' => $heap, 'options' => $options );
    }
  }

  if ($self->{trace}->{trace_on}) {
    for my $key (keys %{$heap->{queuelist}}) {
      $self->{trace}->{add}->("\tQUEUE: $key\tPATH: $heap->{queuelist}->{$key}");
    }
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  my $repl = {}; 
  my $replicate_flag;

  if (lc($code) eq 'bil' || lc($code) eq 'txt') {  
    ## additional directories for queue file replication
    ## 
    for my $path (split(/\|/,$options->{'replicatequeue'}->{'val'})) {
      if (exists $config->{paths}->{$path}) {
        $replicate_flag = 1;
        $repl->{$path}  = $root_queue.'\\\\'.$config->{paths}->{$path}->{module}->{options}->{queue}->{val};
      }
    }
  }

  my $queuectr    = 0;
  my $queue_check = {};

  ## Source directory sanity check make sure the path is not \ibex\link only
  my ( $ibex_link, $check_root ) = $source_directory =~ /^(.*\\link)(.*$)/;

  if ( $check_root =~ /[a-z]|[0-9]/ig ) {
    my $dir;
    unless( opendir( $dir, "$source_directory")) {
      print STDERR "[$error_time] Error outbound qbuild $heap->{path} failed read source queue $!\r\n";
      return [];
    }

    foreach my $queuefile ( grep ! /^\./, readdir($dir) ) {
      if ( $code =~ /hie/i ) {

         ## Build list of update trigger files
         if ( exists $options->{'interfacetype'}->{'val'}    && 
             $options->{'interfacetype'}->{'val'} =~ /^u/i ) {
               ## Because of the hie directory containing sub folders the $queuefile in 
               ## this case is actually the site# being passed in
               ##
               $self->_get_hiequeue_list( { 
                 'site' => $queuefile,
                 'heap' => $heap,
                 'path' => "$source_directory\\\\$queuefile" } );
               next;

         } else { ## triage refresh
           ## Make sure it is a HIE triage formatted file
           ##
           if ( -f "$source_directory\\\\$queuefile"  ) {
             unless ( $queuefile =~ /___/ && scalar( split/___/, $queuefile ) >= 6 ) {
               print STDERR "[$error_time] Deleting queuefile - $source_directory\\$queuefile - Invalid trigger filename format $!\r\n";
               if ( ! unlink( "$source_directory\\$queuefile" ) ) {
                  print STDERR "[$error_time] Unable to delete trigger file $source_directory\\$queuefile: $!\r\n";
               }
               next;
             }
           } else { ## if not a file then could be a directory so skip
               next;
           }
         }
      } else {

          if ( $self->{trace}->{trace_on} ) {
            $self->{trace}->{add}->("INFO: NOT HIE interface type t - triage or u - update\, standard interface ( $code )");
          }

          ## Standard outbound interface i.e. ecode must be a ibex#
          ##
          next if ( -d "$source_directory\\$queuefile" );

          unless ( $queuefile !~ /\D/ && $queuefile =~ /^\d{14}$/ ) {
            print STDERR "[$error_time] Deleting trigger queuefile - $source_directory\\$queuefile - Invalid filename\r\n";
            if ( ! unlink( "$source_directory\\$queuefile" ) ) {
              print STDERR "[$error_time] Unable to delete trigger queue file $source_directory\\$queuefile: $!\r\n";
            }
            next;
          }
      }

      ## Check for duplicate queue file entries
      ##
      next if ( exists $queue_check->{ lc($queuefile) } );
      $queue_check->{ lc($queuefile) } = '';

      $queuectr++;
      my $filepath = $source_directory."\\\\".$queuefile;

      push @{ $heap->{'queuefiles'} },$queuefile;

      if (lc($code) eq 'bil' || lc($code) eq 'txt') {  
        if ($replicate_flag) {
          for my $replqueue (keys %$repl) {
            next if ( lc($replqueue) eq lc($heap->{path}) );
            my $lastmodified_time = (stat("$filepath"))[9];
            unless(-d "$repl->{$replqueue}") {
              print STDERR "[$error_time] Error outbound replicate queue directory not found $!\r\n";
              last;
            }
   
            if ($self->{trace}->{trace_on}) {
              $self->{trace}->{add}->("REPLICATION QUEUE: $repl->{$replqueue}");
            }

            my $fi; 
            unless( open ( $fi, "<$filepath" ) ) {
              print STDERR "[$error_time] Error outbound qbuild $heap->{path} failed queue file read $!\r\n";
              last;
            }
  
            my $fo; 
            unless( open( $fo, ">$repl->{$replqueue}\\\\$queuefile" ) ) {
              print STDERR "[$error_time] Error replicating queue file $queuefile to $replqueue \r\n";
              last;
            }
   
            print $fo "$lastmodified_time:";
            while( <$fi> ) {
              print $fo $_;
            }
            close $fi;
            close $fo;
          }
        }
      }
    }

    closedir $dir;
  } else {
      if ( $self->{trace}->{trace_on} ) {
        $self->{trace}->{add}->("INFO: Source directory is set to ( $source_directory ) and will not be read from.");
      }
  }

  ## HIE - sets up a list of patients from PAT table
  ## 
  if ( $code =~ /hie/i ) {
    ## HIE refresh or retrieve add patients from pat tables 
    ##
    if ( $options->{'interfacetype'}->{'val'} =~ /r/i ) {
      ## alternate engine condition to add updates to triage triggers list
      ##
      if ( exists $options->{'documentupdateinterval'} && $options->{'documentupdateinterval'}->{'val'} ne 'OFF' ) {
        ## Add tracking board patients for updating if enabled
        ##
 
        if ( exists $heap->{'patient_update_time'} && ( time() >= $heap->{'patient_update_time'} ) ) { 
          for my $queuefile ( @{ $self->get_hie_patient_list( 'site_config' => $heap->{'siteconfall'} ) } ) {
            ## Check for duplicate queue file entries
            ##
            next if ( exists $queue_check->{ lc($queuefile) } );
            $queue_check->{ lc($queuefile) } = '';
            push @{ $heap->{'queuefiles'} }, $queuefile;
          }

          ## Reset flag for pie.ibx to set for next run
          ##
          $heap->{'patient_update_time'} = 0;
        }
      } else {
          ## current method not alternate engine
          ##
          unless ( exists $options->{'documentupdateinterval'} ) {
            $heap->{'queuefiles'} = $self->get_hie_patient_list( 'site_config' => $heap->{'siteconfall'} );
          }
        }
    }
    $queuectr = scalar( @{ $heap->{'queuefiles'} } );
  }

  ## All startup, init and qbuild trace info collected 
  ## to this point for appending to later proccessing
  ##
  if ( $queuectr ) {
    if ($self->{trace}->{trace_on}) {
      $logger->add_info($heap->{outbound_title},'PM_27',"$queuectr - Runtime: ".corelib::hour_min_secs());
    }
    if ($code =~ /hie/i && $options->{'interfacetype'} =~ /^(t|r)/i) {
      $logger->add_info($heap->{outbound_title},'PM_58');
    }
  }

  if ($heap->{'code'} !~ /hie/i && $options->{'daylog'}->{'val'} eq 'Y' && $options->{'protocol'} ne 'SOCKET') {
    ## process_24hourlog populates the
    ## $heap->{'data'}->{'temp'}->{'uniqueibex'} Hash
    ##
    if ($self->process_24hourlog($heap)) {
      $heap->{'24hrlogflag'} = 1;
      ## Add pat or hst ibex#'s to queue 
      ##
      if (! exists $heap->{'options'}->{'lynx'} && lc($code) =~ /(txt|bil|chg)/i) {
        ##  if the patient is not in the queue 
        ##  then add patient to the queue
        ##       
        for my $ibex (keys %{$heap->{'data'}->{'temp'}->{'uniqueibex'}}) {
          my $filepath = $source_directory."\\\\".$ibex;
          unless ( -e $filepath ) {
            if ( $self->{trace}->{trace_on} ) {
              $self->{trace}->{add}->("Adding $ibex to queuefiles from daylog query");
            }

            my $fo;
            unless( open( $fo, ">$filepath" ) ) {
              print STDERR "[$error_time] Error failed to add $ibex to queue from 24 hourlog query\r\n";
              next;
            }
            print $fo ' ';
            close $fo;
            push @{$heap->{queuefiles}},$ibex;
          }
        }
  
        if ( $self->{trace}->{trace_on} ) {
          $self->{trace}->{write}->((caller(0))[1..3]);
        }
      }

      if ( scalar(keys %{$heap->{data}->{temp}->{uniqueibex}}) ) {
        $heap->{custom_type} = '24hourlog';
        $heap->{custom_process}->{'24hourlog'} = 1;

        if ($self->{trace}->{trace_on}) {
          $self->{trace}->{add}->("process daylog sending to transform");
          $heap->{preappendflag} = 0;
        }

        if ($self->{trace}->{trace_on}) {
          $self->{trace}->{write}->((caller(0))[1..3]);
          my $newname = '24HourLog_'.$heap->{path}.'_'.$heap->{'message id'};
          $heap->{trace_object}->rename_tracefile($heap,$newname);
        }

        $kernel->post($alias,'transform outbound');

        return;  
      }
    }
  }

  if ( $self->{trace}->{trace_on} ) {
    $self->{trace}->{write}->((caller(0))[1..3]);
    ## All startup, init and qbuild trace info collected 
    ## to this point for appending to later proccessing
    ##
    $heap->{preappendflag} = 0;
  }      

  unless ( scalar( @{ $heap->{queuefiles} } ) ) {
    ## hl7 adt_billlog at this point no 24 hour log or queue
    ## files so check for adt bill
    ##
    if ( $code !~ /hie/i && exists $heap->{'options'}->{'adtbillcpy'} &&
         $heap->{'options'}->{'adtbillcpy'}->{'val'} eq 'Y') {

      $heap->{'process_adtbill'} = 1;
      $kernel->post($alias,'transform outbound');

      if ( $self->{trace}->{trace_on} ) {
        $self->{trace}->{write}->((caller(0))[1..3]);
        my $newname = 'adtbillLog_'.$heap->{path}.'_'.$heap->{'message id'};
        $heap->{trace_object}->rename_tracefile($heap,$newname);
      }

      return;  
   }

   $kernel->post($alias, 'schedule');
   return;
  }

  $kernel->post($alias,'process outbound');

  return;
}

## Get HIE outbound queue files ibex#'s
##
## parameters 2
##   1. object
##   2. args ( hash ref 3 key/value pairs )
##     a. site / folder name should be a site#
##     b. heap / POE session heap
##     c. path / directory path
##
## returns
##   1. hash ref        - success
##   2. empty array ref - failure
##
sub _get_hiequeue_list {
  my ( $self, $args ) = @_;

  my $path = $args->{'path'};
  my $site = $args->{'site'};
  my $heap = $args->{'heap'};

  my $tmp = [];
  my $now = localtime();
 
  ## File handle variables
  ##
  my ( $dir1, $dir2 );
 
  ## remove inactive patients from the queue before processing 
  ##
  unless( opendir( $dir1, "$path" ) ) {
    print STDERR "[$now] Error HIE outbound qbuild $heap->{path} failed read source queue $path $!\r\n";
    return [];
  }
  
  my $sql = "SELECT ibex FROM hst WHERE site < 1 AND ibex IN ('".join( "','", grep ! /^\./, readdir($dir1)) ."')";
  my $results = [];
  closedir $dir1;
  
  eval { $results = $self->{'db'}->exec_sql( $sql ) };

  if ( $@ ) { 
    print STDERR __PACKAGE__."::_get_hiequeue_list() $@".(caller())[0]."\r\n";
  }

  foreach my $item ( @{$results} ) {
    my $filepath = $path."\\\\".$item->{'ibex'};
    print STDERR "Inactive patient removed from the queue: $filepath\n";     
    corelib::remove_file($filepath);
  }     

  ## process active patients
  ##
  unless( opendir( $dir2, "$path" ) ) {
    print STDERR "[$now] Error HIE outbound qbuild $heap->{path} failed read source queue $path $!\r\n";
    return [];
  }
 
  ## Loop through all sub site# directories and skip sub dirs but read
  ## all ibex files, if file format is invalid delete and log error
  foreach my $queuefile ( grep ! /^\./, readdir( $dir2 ) ) {
    next if ( -d "$path\\$queuefile" );
    unless ( $queuefile !~ /\D/ && $queuefile =~ /^\d{14}$/ ) {
      print STDERR "[$now] Deleting trigger queuefile - $path\\$queuefile - Invalid filename $!\r\n";
      if ( ! unlink( "$path\\$queuefile" ) ) {
        print STDERR "[$now] Unable to delete trigger queue file $path\\$queuefile: $!\r\n";
      }
      next;
    }

    my $tmp = {};
    $tmp->{$site} = $queuefile;
    push @{$heap->{'queuefiles'}},$tmp;
  }

  closedir $dir2;
  return $tmp;
}

## Formats $path swaps $$root$$ for true $root value from org 
##
sub _check_path {
  my $self = shift;
  my $path = shift;
  my $root = $self->{'paths'}->{'root'};

  ## substitute $$root$$
  ##
  if ($path =~ /^\$+root/i) {
    $path =~ s/^\$+root\$+/$root/i;
  }

  return corelib::format_path($path);
}

## _remove_older_backup_files() - Removes backup files greater than option setting "datecheck" days
## 
## Parameters - 2
##  1. object - QBuild instance
##  2. hash
##    a. heap    - POE Session heap hash reference
##    b. options - hash reference of all interface options
##
## no return
##
sub _remove_older_backup_files {
  my ( $self, %args ) = @_;

  my $dir;
  my $days = $args{ 'options' }->{ 'datecheck' }->{ 'val' };
  my $backup_directory = $args{ 'heap' }->{ 'queuelist' }->{ 'backupqueue' };

  unless( opendir( $dir, "$backup_directory")) {
    print STDERR "[" . corelib::errortime() . "] Error outbound qbuild $args{ 'heap'}->{ 'path' } failed read $backup_directory old backup files not removed $!\r\n";
    return;
  }

  for my $file ( grep ! /^\./, readdir( $dir ) ) {
    my $full_path = $backup_directory . "\\" . $file;

    if ( -M $full_path > $days ) {
      ## Remove file attributes and delete file
      ##
      unless ( corelib::remove_attributes( $full_path ) && unlink( $full_path ) ) {
        print STDERR "[" . corelib::errortime() . "] Error outbound qbuild failed to delete $full_path $!\r\n";
      }
    }
  }
}

1;
