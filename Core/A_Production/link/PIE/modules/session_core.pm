## This is a common library module used by all 
## PIE core modules
##

package PIE::SESSIONINFO;

use strict;
use Cwd;
use DBI;
use Socket;
use Win32::Service qw/GetStatus/;
use Win32::File qw/GetAttributes SetAttributes/;
use Storable qw(lock_store lock_retrieve retrieve);

sub new {
	my $class  = shift;
	my $self   = {};

	bless($self,$class);

	ref($self) ? $self: undef;
}

## messages are in HL7 format
## start and end blocks are the same
##
## SUPPORTED COMMANDS ## can always add more ##
## CMD is segment header
##
## stop  - stop a session      ex: stop|adt
## start - start a session     ex: start|adt
## info  - return information about session ex: cmd|info|adt
##
## Example send:
##
##	my $hash = $object->send_request('n|info|all');
##		OR
##	my $hash = $object->send_request('n|info|adt');
##		OR
##	my $hash = $object->send_request('loading|(n = 1 or 2 or 3...)');
##		OR
##	my $hash = $object->send_request('n|stop|adt');
##		OR
##	my $hash = $object->send_request('n|start|adt');
##		OR
##	my $hash = $object->send_request('n|update|adt|inbound_port=1');
##		OR
##	my $hash = $object->send_request('n|update|adt^client|hostport=1000^hostip=192.168.0.1');
##
## Example return message:
## Return Message Format pipe | and carrot ^ delimited ##
##
## adt|type^outbound|running^1|id^3
##
## n               = Instanace Number (1,2,3 ...)
## adt             = "Parent name of session"
## type^outbound   = "Type of session (inbound || outbound)"
## active^(1|0)    = "If session is active", from XML config"
## state^(1|0)     = "If session is started or not" boolean (1|0)"
## alias^alias     = "Alias name of session"
## starttime^epoch = "The start time in seconds when the session initiated"
## client          = "Active client associated with session (1|0)"
##

sub send_request {
	my $self     = shift;
	$self->{cmd} = shift;

	$self->{host} = (exists $ENV{IBEX_INTERFACE} && $ENV{IBEX_INTERFACE} =~ /^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) ? $ENV{IBEX_INTERFACE} : 'localhost';
	$self->{path} = $self->_get_cmd_path();

	my ($instance,$type,$path) = (split/\|/,$self->{cmd})[0..2];

	if ($path =~ /\^/) {
		($path,undef) = split/\^/,$path,2;
	}

	my $method = '_'.($type =~ /(stop|start|enable|disable)/i ? 'stopstart' : $type).'_session';
	my $result = $self->${method}($instance,$path,$type);

	my %results;
	for my $pathname (keys %{$self->{info}}) {
		$results{$pathname} = $self->{info}->{$pathname};
	}

	if ($type =~ /info|stop|start|update/i && exists $results{$path}) {
		return {$path => $results{$path}};
	} else {
		return \%results;
	  }	
}

sub _get_cmd_path {
  my $self = shift;

  my $dbh = DBI->connect("dbi:ODBC:ibex");
  die "Cannot connect to database: $!" unless $dbh;
  $dbh->{ChopBlanks} = 1;

  my $sql = "select root from org where site='1'";
  my $sth = $dbh->prepare($sql);
  $sth->execute;

  my $href = $sth->fetchrow_hashref;
  $sth->finish;
  $dbh->disconnect;

  unless( $DBI::errstr ) {
    my $root = $href->{ 'root' };
    return "$root\\\\link\\\\pie\\\\cmdqueue";
  }

  return;
}

sub _info_session {
	my $self     = shift;
	my $instance = shift;
	my $path     = shift;

	my $inst = ($instance =~ /\S/ ? $instance : '');	

	$self->{info} = {};
	my $sessions = $self->_get_info_files($path,$inst);

	my $results = {};
	for my $file (keys %{$sessions}) {
		my $filepath = $sessions->{$file};
		my $tmp = lock_retrieve($filepath);
		for my $pathname (keys %{$tmp}) {
			$self->{info}->{$pathname} = $tmp->{$pathname};
		}
	}

	return;
}

sub _stopstart_session {
	my $self = shift;
	my $inst = shift;
	my $path = shift;
	my $type = shift;

	my $cmdfile = "$self->{path}\\\\$inst".'_cmd_'.$path.'_'.$type;

	unless(open(FO,">$cmdfile")) {
		$self->{error} = "Failed to open $cmdfile $!";
		return 0;
	}
	print FO " ";
	close FO;

	unless($self->_update_sessioninfo($path,$type)) {
		$self->{error} = "Failed to update session info for $path";
		return 0;
	}

	return 1;
}

sub _update_session {
	my $self = shift;
	my $path = shift;
	my $type = shift;

	my $cmdfile = "$self->{path}\\\\cmd".'_'.$path.'_'.$type;
	unless(open(FO,">$cmdfile")) {
		$self->{error} = "Failed to open $cmdfile $!";
		return 0;
	}
	print FO "$self->{cmd}";
	close FO;

	unless($self->_update_sessioninfo($path,$type)) {
		$self->{error} = "Failed to update session info for $path";
		return 0;
	}

	return 1;	
}

sub _update_sessioninfo {
	my $self = shift;
	my $path = shift;
	my $type = shift;
	
	my @args;
	if ($self->{cmd} =~ /^update/i) {
		@args = split/\|/,$self->{cmd};
	}

	my $sessions = $self->_get_info_files($path);
	for my $file (keys %{$sessions}) {
		my $sessionfile = $sessions->{$file};
		$self->{info} = {};
		return 0 unless(-e "$sessionfile");
		open(FI,"$sessionfile");
		$self->{info} = retrieve($sessionfile);
		if (exists $self->{info}->{$path}) {
			flock(FI,2);
			if ($type =~ /(stop|start)/i) {
				$self->{info}->{$path}->{state} = ($type eq 'stop' ? 0 : 1);
			} else {
				if ($args[1] !~ /\^/) {
					my ($key,$value) = split/\=/,$args[2],2;
					$self->{info}->{$path}->{$key} = $value;
				}
			  }
			flock(FI,8);
			close FI;

			lock_store($self->{info},"$sessionfile");
		}
	}

	return 1;
}

sub _get_info_files {
	my $self = shift;
	my $path = shift;
	my $inst = shift;

	unless(opendir(DIR,"$self->{path}")) {
		$self->{error} = "Error unable to open $self->{path} directory $!";
		return {};
	}

	my %files;
	for my $file (grep /$inst\_session_info/, readdir(DIR)) {
		my $status = {};
		my $filepath = "$self->{path}\\\\$file";
		my $svc = 'ibex pie '.(split/\_/,$file)[0];
		my $hostname = ($self->{host} =~ /localhost/ ? '' : $self->_get_hostname());

		## checking to see if touchpoint service is running
		##
		Win32::Service::GetStatus($hostname,$svc,$status);

		if ($status->{CurrentState} == 4) {
			if ($path) {
				my $tmp = lock_retrieve($filepath);
				$files{$file} = $filepath;
			}
		}
	}

	closedir DIR;

	return \%files;
}

sub _get_hostname {
	my $self  = shift;

	my @bytes = split(/\./, $self->{host});
	my $packedaddr = pack("C4",@bytes);
	my $host_name = (gethostbyaddr($packedaddr, 2))[0];

	return($host_name);
}

sub _format_path {
	my $self = shift;
	my $path = shift;
	$path =~ s/\//\\/g;
	$path =~ s/\\/\\\\/g;
	return $path;
}

sub _format_uncpath {
	my $self = shift;
	my $path = shift;
	$path =~ s/\//\\/g;
	$path =~ s/\\+/\\/g;
	$path =~ s/\\/\\\\/g;
	return $path;
}

sub remove_attributes {
	my $self = shift;
	my $file = shift;
	my $attribs;
	GetAttributes("$file", $attribs);
	if ($attribs % 2 != 0) { ## is ro set ? ##
		SetAttributes("$file",0); ## removes all ##
		$attribs = 0;
		GetAttributes("$file", $attribs);
		return ($attribs % 2 == 0);
	} else {
		return 1;
	  }
}

1;
