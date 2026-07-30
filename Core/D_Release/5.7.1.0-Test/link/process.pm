## Package: Process
##
## Purpose: Provide methods for common startup and use with the Process Monitor Tool (PMT)
##
## Methods: new
##          begin
##          do_exit
##          end
##          get_patient_info
##          get_user_info
##          ibex_db_check
##          lock
##          logit
##          notify_pulsemail
##          notify_email
##          pmt_handshake
##          sql_connect
##          sql_exec
##          sql_get_info
##          sql_get_list
##
## Tests:
package Process;
use strict;

use DBI;

use Win32::Process;
use Win32::Service;
use Win32::TieRegistry( TiedHash => '%reg' );
use Win32::File qw/SetAttributes/;
use Fcntl qw/:DEFAULT :flock/;


## Method: new
##
## Purpose: Create the object for use by any PulseCheck service to provide
##          common operations and functionality.
##
## Parameters: 0 - Name of the service in the Windows Registry
##             1 - Filename of the Perl script without the suffix
##             2 - name/format used to generate the logfile name
##
## Returns: None
sub new {
  my ($class, $process_name, $process_filename, $log_file) = @_;

  my $self = {};
  bless $self, $class;

  $self->{'process_name'}     = $process_name;
  $self->{'process_filename'} = $process_filename;
  $self->{'log_file'}         = $log_file;
  
  return $self;
}


## Method: begin
##
## Purpose: The use of this method must be in a 'BEGIN {...}' block of the base code
##
##          Perform initialization that must occur before the the normal processing
##          of the script begins.  This allows local perl execution and normal
##          library access of Ibex core libraries.
##
## Parameters: 0 - Name of the service in the Windows Registry
##             1 - Filename of the Perl script without the suffix
##             2 - name/format used to generate the logfile name
##
## Returns: None
sub begin {
  my $self = shift;
  
  Win32::Process::Open( my $p, $$, undef );
  $p->SetPriorityClass( IDLE_PRIORITY_CLASS );
  # get the local root
  # this allows the local ibex root to be visible in the path for execution
  my $key = 'HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Services\\';
  
  my $local_root = $reg{$key.$self->{'process_name'}.'\\Parameters\\AppParameters'};
  $local_root =~ s{(\\|/)+}{\\}g; # All / and \ multiples converted to 1 \
  $local_root =~ s{^\\}{\\\\};    # conversion for UNC path
  $local_root =~ s{(root\\)?link\\$self->{'process_filename'}.*}{}; # local version of 'root' in the org table
  my $time = scalar localtime;
  my ($d, $m, $y) = (localtime)[3 .. 5];
  my $timestamp = sprintf '%4d%02d%02d', $y + 1900, $m + 1, $d;
  $self->{'err_file'} = $local_root . 'link\\' . $self->{'process_filename'} . '.err';

  unless ( $reg{$key.$self->{'process_name'}.'\\Parameters'} ) {
    open my $logfh, '>>', $self->{'err_file'};
    print $logfh "[$time] '$self->{'process_name'}' service is not installed\n";
    close $logfh;
    exit 1;
  }
  
  unshift @INC, $local_root . 'root\\'; # Make sure PulseCheck directories are in @INC
  $self->{'local_root'} = $local_root;
  return $local_root;
}


## Method: do_exit
##
## Purpose: Handle an exit from the service
##
## Parameters: 0 - message to log and notify.
##             1.. - list of users to be notified.
##
## Returns: None
sub do_exit {
  my ( $self, $message, @notify_users ) = @_;
  
  my %org;
  for my $org_info ( @{$self->sql_get_list ( 'SELECT * FROM ibex..org' )} ) {
    $org{$org_info->{'site'}} = $org_info;
  }
  $self->logit( $message );
  my $subject = $self->{'process_name'} . " - Unexpected termination";
  for my $user ( @notify_users ) {
    my $user_info = $self->get_user_info( $user );
    $self->notify_pulsemail( $org{$user_info->{'site'}}, $user, $subject, $message );
  }
  exit 1;
}


## Method: end
##
## Purpose: Handle the shutdown of the service
##
## Parameters: 0 - Name of the service in the Windows Registry
##             1 - Status flag identifying that the Service completed its initialization
##
## Returns: None
sub end {
  my $self = shift;
  
  if ( $self->{'service_started'} ) {
    my %services;

    eval{ Win32::Service::GetServices('',\%services); };
    if ($@) {
      $self->logit( 'FAIL getting services:', $@ );
    }
    else {
      if ($services{ $self->{'process_name'} }) {
        my %status;
        eval{ Win32::Service::GetStatus('', $self->{'process_name'}, \%status); };
        if ($@) {
          $self->logit( 'FAIL getting status of service:' . $self->{'process_name'}, $@ );
        }
        elsif ($status{'CurrentState'} == Win32::Service::SERVICE_RUNNING()) {
          $self->logit( 'Asking Windows service (' . $self->{'process_name'} . ') to stop' );
          eval{ Win32::Service::StopService('', $self->{'process_name'} ); };
          if ($@) {
            $self->logit( "FAIL stopping Windows service '" . $self->{'process_name'} . "': $@");
          }
        }
        else {
          $self->logit( "The Windows service '" . $self->{'process_name'} . "' was not started" );
        }
      }
      else {
        $self->logit( "'" . $self->{'process_name'} . "' is not installed as a Windows service");
      }
    }
  }
  
  # The error file is created on startup and will contain any STDERR output
  # identifying why the process is exiting.
  open ( my $fp, $self->{'err_file'} );
  my  @msgs = ( <$fp> );
  unshift @msgs, 'STDERR output:' if @msgs;
  $self->logit ( 'Service exiting',  @msgs );
  close $fp;
  print "err file '$self->{'err_file'}'\n";
  unlink $self->{'err_file'}
}


##  Method: get_patient_info
##      retrieve patient info from the pat/hst tables
##
##  Inputs:
##      ibex number of the patient
##
##  Outputs:
##      hash of patient data
##
sub get_patient_info {
  my ( $self, $site, $ibex ) = @_;

  my $pat = $self->sql_get_info ( 'SELECT * FROM pat WHERE site=? AND ibex=?', $site, $ibex );
  unless ( $pat->{'ibex'} ) {
    $pat = $self->sql_get_info ( 'SELECT * FROM hst WHERE site=? AND ibex=?', $site, $ibex );
  }
  $pat->{'name'} = $pat->{'lname'} . ', ' . $pat->{'fname'} . ( $pat->{'mname'} ? " $pat->{'mname'}" : '' );
  return $pat;
}
  
##  Method: get_user_info
##      return data for the requested user
##      use cache for user information
##      if data is not in cache, get it from the database
##
##  Inputs:
##      user - user number in drs table or nothing to load all active org/drs info
##      site - only used if these is no user number to only re-load  users for the specified site
##
##  Outputs:
##      hash of user data for a specified user
##
sub get_user_info {
  my ( $self, $user, $site ) = @_;
  
  unless ( $user ) {
    if ( $site ) {
      for my $info ( @{$self->sql_get_list ( 'SELECT * FROM drs WHERE site=? AND status=?', $site, 'A' )} ) {
        $info->{'full'} = $info->{'first'} . ' ' . $info->{'last'};
        $self->{'user_info'}->{$info->{'num'}} = $info;
      }
    } else {
      my $junk = $self->sql_get_list ( 'SELECT * FROM drs WHERE status=?', 'A' );
      for my $info ( @{$self->sql_get_list ( 'SELECT * FROM drs WHERE status=?', 'A' )} ) {
        $info->{'full'} = $info->{'first'} . ' ' . $info->{'last'};
        $self->{'user_info'}->{$info->{'num'}} = $info;
      }
    }
    return;
  }

  unless (exists $self->{'user_info'}->{$user}) {
    # User info doesn't exist in cache - get it from DB
    # Note that we are purposely ignoring status
    if ( my $info = $self->sql_get_info ( 'SELECT * FROM drs WHERE num=?', $user )) {
      # Cache new user information
      $info->{'full'} = $info->{'first'} . ' ' . $info->{'last'};
      $self->{'user_info'}->{$info->{'num'}} = $info;
    } else {
      $self->logit( "No user information for user $user." );
      return (
        'num'   => $user,
        'first' => 'UNKNOWN',
        'last'  => 'UNKNOWN',
        'email' => 'UNKNOWN',
        'full'  => 'UNKNOWN',
      );
    }
  }
  return $self->{'user_info'}->{$user};
}


##  Method: ibex_db_check
##      check for a working 'ibex_db' handle
##      close and re-connect if needed
##
## Parameters: None
##
## Returns: None
sub ibex_db_check {
  my $self = shift;
  
  unless ( $self->{'ibex_db'} ) {
    while ( ! ( $self->{'ibex_db'} = IBEX::DB->create('ibex') ) ) {
      sleep 30;
    }
    my $org = $self->{'ibex_db'}->select_row( 'SELECT root FROM org WHERE site=?', 1 );
    $self->{'root'} = $org->{'root'};
    return $self->{'ibex_db'};
  }
  
  # Check to see that the $ibex_db handle can process data.
  # Re-create the handle if there is a communication failure
  unless ( $self->{'ibex_db'}->execute ( 'USE ibex' ) ) {
    $self->logit ( 'PulseCheck Database communication failed', $self->{'ibex_db'}->error() );
    $self->{'ibex_db'}->close();
    $self->{'ibex_db'} = undef; # attempt to clear any memory allocations that may leak.
    while ( ! ( $self->{'ibex_db'} = IBEX::DB->create('ibex') ) ) {
      sleep 30;
    }
    $self->logit ( 'PulseCheck Database communication restored' );
  }
  return $self->{'ibex_db'};
}


## Method: lock
##
## Purpose: lock the local lockfile to prevent multiple executions of the service
##
## Parameters: 0 .. n - a list of users to be notified
##
## Returns: None
sub lock {
  my ( $self, @notify_users ) = @_;
  
  # Only allow the service to run on the interface server
  # The environment variable contains the IP of the interface server
  # and is assigned on all servers other than the interface server
  if ( $ENV{'IBEX_INTERFACE'} ) {
    $self->do_exit( $self->{'process_name'} . ' Service can only be executed on an interface server', @notify_users );
  }

  my $lockfile = $self->{'local_root'} . 'root/' . $self->{'process_filename'} . '.lock';
  unless ( open $self->{'dslfh'}, '>>', $lockfile ) {
    $self->do_exit( "$self->{'process_name'}: Cannot open log lock file $lockfile:", @notify_users );
  }
  unless ( flock $self->{'dslfh'}, LOCK_EX | LOCK_NB ) {
    $self->do_exit( "$self->{'process_name'}: Cannot get lock on lock file $lockfile - it is already running:\n--  $!", @notify_users );
  }
  $self->{'service_started'} = 1;
  
  if ( open STDERR, '>', $self->{'err_file'} ) {
    STDERR->autoflush( 1 );
  } else {
    # if the errors can't be captured, the service can still run.
    $self->logit ( 'Cannot open error file: '.$self->{'err_file'}, $! );
  }

}


## Method: logit
##
## Purpose:
##  - if the service attempts to log before the $service_dir can be established, the logging is local
##
##  - writes a message to a log file
##  - will create a new log file on date change
##
## Parameters: 0 .. n - message(s) to print to log (1st line gets timestamp, remainder prepended with ' -- ')
##
## Returns: None
sub logit {
  my $self = shift;

  my $msg = join "\n -- ", @_;
  my $time = scalar localtime;
  my $timestamp = IBEX::Time::datestamp();
  my $logfile = $self->{'root'} . 'link/' . sprintf ( $self->{'log_file'}, $timestamp );

  $msg = $msg eq "\n" ? "\n" : "[$time] $msg\n" if $msg;
  my $log_msg;
  if ($timestamp ne $self->{'cur_timestamp'}) {
    my $state = $self->{'cur_timestamp'} ? 'Continuation' : 'Start';
    $log_msg = "[$time] PID: $$\n";  # Write process ID when creating new log file.
    $log_msg .= "[$time] $state of $self->{'process_name'} log\n";
    $log_msg .= $msg;
    close $self->{'logfh'} if defined $self->{'logfh'};
    $self->{'cur_timestamp'} = $timestamp;
    SetAttributes($logfile,0);
    unless ( open $self->{'logfh'}, '>>', $logfile ) {
      $log_msg =  "[$time] Cannot open logfile $logfile: $!\n" . $log_msg;
      while ( ! open $self->{'logfh'}, '>>', $logfile ) {
        sleep 10;
      }
      $time = scalar localtime;
      $log_msg .= "[$time] open of logfile $logfile succesful\n";
    }
    $self->{'logfh'}->autoflush( 1 );
  } else {
    $log_msg = $msg;
  }
  # only attempt the print and possible re-connect if there is content in the message
  my $logfh = $self->{'logfh'};
  while ( $log_msg && ! print $logfh $log_msg ) {
    $log_msg = "[$time] Failure writing to logfile\n" . $log_msg;
    while ( ! ( open $self->{'logfh'}, '>>', $logfile ) ) {
      sleep 10;
    }
	  $logfh = $self->{'logfh'};
    $time = scalar localtime;
    $log_msg .= "[$time] re-open of logfile $logfile succesful\n";
    $self->{'logfh'}->autoflush( 1 );
  }
  print $log_msg;
}


##  Subroutine notify_email
##
##  - Notifies appropriate users using e-mail
##
##  Inputs:
##      site_info - hash reference containing site information
##      email     - user number who submitted the signature request
##      subject   - The email subject line
##      msg       - The boody of the message
##
##  Outputs:
##      None
##
sub notify_email {
  my ($self, $site_info, $email, $subject, $msg ) = @_;

  $self->logit( "e-Mail notification" );
  my %mail_init = (
                    db         => $self->{'ibex_db'},
                    site       => $site_info->{'site'},
                    smtpserver => $site_info->{'smtpserver'},
                    smtpport   => $site_info->{'smtpport'},
                  );
  my $mail;
  eval { $mail = IBEX::Mail::External->new( \%mail_init ); };
  if ($mail) {
    my %send_info = (
                      recipient  => $email,
                      subject    => $subject,
                      message    => $msg,
                      sender     => $email,
                    );
    unless ($mail->sendmsg( %send_info )) {
      $self->logit( "Error sending e-mail to $email", @{$mail->{'errors'}} );
    }
    else {
      $self->logit( "Sending e-mail to $email" );
    }
  }
  else {
    $self->logit( 'Unable to create e-mail object', $@ );
  }
}


##  Subroutine notify_pulsemail
##
##  - Notifies appropriate users
##  - All notification parameters are site settings
##
##  Inputs:
##  site_info - hash reference containing site information
##      site_info - hash reference containing site information
##      email     - user number who submitted the signature request
##      subject   - The email subject line
##      msg       - The boody of the message
##
##  Outputs:
##      None
##
sub notify_pulsemail {
  my ($self, $site_info, $user, $subject, $msg ) = @_;
  
  $self->ibex_db_check();

  my $user_info = $self->get_user_info( $user );
  my %mail_init = (
                    'db'       => $self->{'ibex_db'},
                    'site'     => $site_info->{'site'},
                    'mailroot' => $site_info->{'mailroot'},
                  );
  my $mail;
  eval { $mail = IBEX::Mail::Internal->new( \%mail_init ); };
  if ($mail) {
    # Construct message to user
    my %send_info = (
                   'recipient'  => $user,
                   'subject'    => $subject,
                   'message'    => $msg,
                   'sender'     => 0,
                   'othersite'  => $site_info->{'site'},
                 );
    unless ($mail->sendmsg( %send_info )) {
      $self->logit( "Error sending PulseMail to $user_info->{'full'} ($user)", @{$mail->{'errors'}} );
    }
    else {
      $self->logit( "Sending PulseMail to $user_info->{'full'} ($user)" );
    }
  }
  else {
    $self->logit( 'Unable to create PulseMail object', $@ );
  }
}


## Method: pmt_handshake
##
## Purpose: If there is no PMT entry for the service, otherwise write the 'active' status to the existing PMT entry.
##
## Parameters: None
##
## Returns: None
sub pmt_handshake {
  my $self = shift;

  # Find computer name or leave it empty so that it won't cause problem when updating pmt table
  my $hostname = $ENV{'COMPUTERNAME'} || '';
  
  my $href = $self->sql_get_info ( 'SELECT process_name FROM pmt WHERE process_name = ?', $self->{'process_name'} );
  
  # Queue PMT table to find out whether service entry exists in pmt table.
  if ( $href->{'process_name'} ) {
    # Service entry exists in PMT table
    $self->sql_exec ( 'UPDATE pmt set pid = ?, server = ?, status = ? where process_name = ? ',
        $$, $hostname, 'A', $self->{'process_name'} );
  }
  else {
    # Service entry does not exist in pmt table, insert an entry
    $self->sql_exec ( 'INSERT INTO pmt (process_name, pid, server, status, retry) VALUES (?,?,?,?,?)',
        $self->{'process_name'}, $$, $hostname, 'A', 0 );
  }
  return;
}

## Method: sql_connect
##
## Purpose: 
##  - connect to the database for DBI connection
##
## Parameters: 0 - Sql command to process
##
## Returns: handle for Sql command processing.
sub sql_connect {
  my $self = shift;
  
  while ( ! ( $self->{'dbh'} = DBI->connect( "dbi:ODBC:ibex" ) ) ) {
    sleep 30;
  }
  $self->{'dbh'}->{'ChopBlanks'}  = 1;
  $self->{'dbh'}->{'AutoCommit'}  = 1;
  $self->{'dbh'}->{'PrintError'}  = 0;
  $self->{'dbh'}->{'LongReadLen'} = 65536;
  return $self->{'dbh'};
}

## Method: sql_exec
##
## Purpose: 
##  - process an sql command
##  - re-open the handle if there is a loss of communication.
##
## Parameters: 0 - Sql command to process
##             1 .. n - Sql parameters
##
## Returns: handle for output processing.
sub sql_exec {
  my ( $self, $sql, @parms ) = @_;

  my ( $sth, $err );
  while ( ! ( $sth = $self->{'dbh'}->prepare( $sql ) ) || ! ( $sth->execute( @parms ) ) ) {
    $err = $sth ? $sth->errstr : $self->{'dbh'}->errstr;
    # determine if this is a communication failure or sql command error
    if ( $self->{'dbh'}->do ( 'USE ibex' ) ) {
      # Communication is OK, command must be bad.
      $self->logit ( "Failure execute of Sql command: $err\n ** $sql", join ( ', ', map { "'$_'" } @parms ) );
      return undef;
    } else {
      # attempt to re-connect
      $self->logit ( "Sql communication failure:", $err );
      $self->{'dbh'}->disconnect();
      $self->{'dbh'} = sql_connect();
      $self->logit ( "Sql communication restored" );
    }
  }
  return $sth;
}

## Method: sql_get_info
##
## Purpose: 
##  - process an sql command and fetch its data for a single row
##
## Parameters: 0 - Sql command to process
##             1 .. n - Sql parameters
##
## Returns: hash pointer to single fetch of data.
sub sql_get_info {
  my $self = shift;
  
  my $info;
  if ( my $sth = $self->sql_exec ( @_ ) ) {
    $info = $sth->fetchrow_hashref();
    $sth->finish();
  }
  return $info;
}

## Method: sql_get_list
##
## Purpose: 
##  -  process an sql command and fetch its data for multiple rows
##
## Parameters: 0 - Sql command to process
##             1 .. n - Sql parameters
##
## Returns: array pointer to an array of hashes of returned data.
sub sql_get_list {
  my $self = shift;
  my @info;
  if ( my $sth = $self->sql_exec ( @_ ) ) {
    while ( my $sel = $sth->fetchrow_hashref() ) {
      push @info, $sel;
    }
    $sth->finish();
  }
  return \@info;
}


1;