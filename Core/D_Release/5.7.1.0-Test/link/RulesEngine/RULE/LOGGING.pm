# Rules Logging
#
# Any entity can create a logging object.
#
# There are 2 ways of creating an object;
#  1) supply a log file 'root' path (log_root) where the logfile will reside
#     and a filename segment (log_suffix) to be prepended with the date.
#     Typically done once per engine instance
#  2) supply a logging ID (logging_id) to use to select an open logfile.
#     Typically used for creating an object that shares the log file but uses additional parms for output control
#
# If a filename is supplied, a unique logging ID will be created, and the file will be opened for that ID
#
# Additional names can also be supplied
#
#  1) a rules config set name (config_set) which will modify the format of the header to include the information.
#  2) a debug level (debug) that will be used when the various debug logging methods are called.

package RULE::LOGGING;

	our $STDERR = STDERR;
	use strict;
	our $AUTOLOAD;

	our $logging_ID = 1;
	our %logfile_handles;
	our %logfile_name;
	our %logfile_usage;
	our %logfile_debug;
	our %logfile_trace;

	our @monitor_port; # Only ADMIN requests will place IO port handles on this to output the log via a port;

	sub new {
		my ( $class, $config ) = @_;
		my $self = bless {}, $class;
		if ( $config->{'log_root'} ) {
			my $logroot = $config->{'log_root'};
			$logroot =~ s/^\\+/\/\//; # change the UNC header keys to the '//'
			$logroot =~ s/\\+/\//g;   # convert any remaining '\' groupings to single '/'
			$logroot =~ s/^\.\///;    # remove the './' if it is at the start of the name
			$logroot =~ s/\/+$//;     # remove the trailing '/' if one exists (they may not even be there)
			$logroot .= '/';          # add the '/' to the end to separate this from the path/filename to be appended
			$self->{'log_root'}   = $logroot;
			$self->{'log_suffix'} = $config->{'log_suffix'};
			$self->{'log_id'}     = $logging_ID;
			$self->{'debug'}      = $config->{'debug'} || 0;
			$self->{'trace'}      = $config->{'trace'} || 0;
			my $rc = $self->set_log_file();
			return ( undef ) if $rc == -1;
			$logfile_debug{$logging_ID}   = $self->{'debug'};
			$logfile_trace{$logging_ID}   = $self->{'trace'};
			$logging_ID++;
		} elsif ( $config->{'log_id'} ) {
			$self->{'debug'}      = $config->{'debug'} ? $config->{'debug'} : $logfile_debug{$config->{'log_id'}} || 0;
			$self->{'trace'}      = $config->{'trace'} ? $config->{'trace'} : $logfile_trace{$config->{'log_id'}} || 0;
			$self->{'config_set'} = $config->{'config_set'} if $config->{'config_set'};
			$self->{'log_id'}     = $config->{'log_id'};
		} else {
			return ( undef );
		}
		$logfile_usage{$self->{'log_id'}}++;
		$config->{'log'} = $self if ! $config->{'log'};
		$self;
	}

	# this method will be used to create a logfile handle for new entries or to roll over logfiles by the engines
	sub set_log_file {
		my $self = shift;
		# Start a new log file or flip the log when the day flips
		my ( $year, $month, $day ) = (localtime())[5,4,3];
		my $date = sprintf '%d%02d%02d', $year+1900, $month+1, $day;
		if ( $self->{'logfile_date'} ne $date ) {
			close $logfile_handles{$self->{'log_id'}} if $logfile_handles{$self->{'log_id'}};
			$self->{'logfile_date'} = $date;
			my $logsuffix = $self->{'log_suffix'} || 'rul';
			my $logfile = $self->{'log_root'} . $date . $logsuffix . '.txt';
			open $logfile_handles{$self->{'log_id'}}, '>>', $logfile;
			return -1 if ! $logfile_handles{$self->{'log_id'}};
			$self->print ( "Log file switched" ) if $self->{'logfile'};	# Only output when the engine is running
			$logfile_name{$self->{'log_id'}} = $self->{'logfile'} = $logfile;
			my $prev = select( $logfile_handles{$self->{'log_id'}} );
			$| = 1; # non-buffered log file
			select $prev;
			return 1;
		}
		return 0;
	}

	sub print {
		my $self = shift;
		my $log_handle = $logfile_handles{$self->{'log_id'}};
		my $log_filename = $logfile_name{$self->{'log_id'}};
		unless ( $log_handle ) {
			# Attempt to re-open the log handle
			if ( open $log_handle, '>>', $log_filename ) {
				$logfile_handles{$self->{'log_id'}} = $log_handle;
				print $log_handle  '[' . localtime() . "] - Logging for ID $self->{'log_id'} restored\n";
			}
		}
		if ( $log_handle && -s "logging_backup_$self->{'log_id'}.log" ) {
			if ( open my $tmp_fp, "logging_backup_$self->{'log_id'}.log" ) {
				my @lines = <$tmp_fp>;
				close $tmp_fp;
				while ( @lines ) {
					my $line = $lines[0];
					unless ( print $log_handle '+ '.$lines[0] ) { # log lines starting with + are recovered from local.
						open my $tmp_fp, '>', "logging_backup_$self->{'log_id'}.log";
						print $tmp_fp '[' . localtime() . "] - Logging for ID $self->{'log_id'} failed\n";
						print $tmp_fp @lines;
						close $tmp_fp;
						$log_handle = undef;
						$logfile_handles{$self->{'log_id'}} = undef;
						last;
					}
					shift @lines;
				}
				unlink "logging_backup_$self->{'log_id'}.log" unless @lines;
			}
		}
		my $info = '[' . localtime() . '] ';
		$info .= "Debug$self->{'debug_flag'} : " if $self->{'debug_flag'};
		$self->{'debug_flag'} = 0;
		$info .= "$self->{'config_set'} : " if $self->{'config_set'};
		$info .=  "$self->{'ruleset_info'} : " if $self->{'ruleset_info'};
		$info .= "\n -- " if scalar @_ > 1;
		$info .= join ( "\n -- ", @_ ) . "\n";
		push @_, "Logging: 'print' called with no value" if ! @_;
		my $extra_msg;
		if ( $log_handle ) {
			unless ( print $log_handle $info ) {
				close $log_handle;
				$log_handle = undef;
				$logfile_handles{$self->{'log_id'}} = undef;
				$extra_msg = '[' . localtime() . "] - Logging for ID $self->{'log_id'} failed\n";
			}
		}
		unless ( $log_handle ) {
			open my $tmp_fp, '>>', "logging_backup_$self->{'log_id'}.log";
			print $tmp_fp $extra_msg if $extra_msg;
			print $tmp_fp $info;
			close $tmp_fp;
		}
		print $info if $self->{'trace'};
		if ( @monitor_port ) {
			foreach ( @monitor_port ) {
				my $msg;
				# Check for a shutdown request. Any message received is a shutdown request.
				$_->timeout(0);
				if ( $_->recv ( $msg, 1024 ) ) {
					$_->close();
					$_ = undef;
				}
				# output the
				$_->send ( $info );
			}
			@monitor_port = grep { defined } @monitor_port;
		}
		1;
	}

	sub debug {
		my $self = shift;
		if ( $self->{'debug'} > 0 ) {
			$self->{'debug_flag'} = 1;
			$self->print(@_);
			$self->{'debug_flag'} = undef;
		}
		1;
	}
	sub debug2 {
		my $self = shift;
		if ( $self->{'debug'} > 1 ) {
			$self->{'debug_flag'} = 2;
			$self->print(@_);
			$self->{'debug_flag'} = undef;
		}
		1;
	}

	sub AUTOLOAD {
		my $self = shift;
		$self->print("use AUTOLOAD in RULE::LOGGING - " . $AUTOLOAD . ' -- ',@_);
		1;
	}

	# The destroy is defined to avoid doing an AUTOLOAD call when the DESTROY is performed.
	sub DESTROY {
		my $self = shift;
		$logfile_usage{$self->{'log_id'}}--;
		close $logfile_handles{$self->{'log_id'}} if ! $logfile_usage{$self->{'log_id'}};
	}

1;