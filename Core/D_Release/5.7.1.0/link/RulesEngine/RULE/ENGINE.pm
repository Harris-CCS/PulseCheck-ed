###Picis Rules Engine 4.1
### Copyright Picis 2006
###
### Component based version of the ibex rules engine that use dynamic class loading (plugins)
###

use strict;

package RULE::ENGINE;

  use Fcntl qw(:DEFAULT :flock);
  use Digest::SHA1 qw(sha1_hex);
  use IO::Socket;
  use Time::HiRes qw ( time );
  use XML::Simple;

  require 'RULE/ADMIN.pm';
  require 'RULE/RULE.pm';
  require 'RULE/RULESET.pm';
  require 'RULE/CONFIG.pm';

  use constant APP_NAME          => 'Picis Rules Engine';
  use constant APP_VERSION       => '4.1';

  use constant LCK_EXT           => '.rlck';

  use constant MIN_INTERVAL      => 60;
  use constant IO_TIMEOUT        => 1;
  use constant MAXLEN            => 100000;
  use constant MIN_SEL           => 1;
  use constant HOUR_SEL          => 2;
  use constant DAY_SEL           => 3;

  use constant SHUTDOWN_REQUEST  => 1;
  use constant SHUTDOWN_COMPLETE => 2;

  use constant PROCESS_BLOCKING  => 1;
  use constant PROCESS_SINGLE    => 2;
  use constant PROCESS_WAIT      => 3;

  use constant FALSE => ( '0', 'off', 'false', 'no' );

  sub new {
    my ( $class, $config_file ) = @_;
    my $self = bless {}, $class;

    $self->{'start_time'} = time();
    ( $self->{'log_mins'}, $self->{'log_hour'}, $self->{'log_day'} ) = (localtime())[MIN_SEL,HOUR_SEL,DAY_SEL];
		$self->{'log_mins'} = substr( '0'.$self->{'log_mins'},-2 );

    my ( $setup, @errors ) = RULE::CONFIG::load_config ( $config_file );
    my $log = $self->{'log'} = $setup->{'log'};
    return ( $self, "Settings/Configuration Error(s):", @errors ) if @errors;
    my $settings = $self->{'settings'} = $setup->{'settings'};
    my $config = $self->{'config'} = $setup->{'config_set'};

    my @info;
    foreach my $configset ( @{$config} ) {
      push @info, ( $configset->{'load'} ? 'Load' : 'Skip' ) . " config_set '$configset->{'name'}'";
    }

    $log->print ( @info ) if @info;
    @info = ();

    # Log the status information
    $log->print(
      $self->runtime($settings),
      "CONFIGURATION SETTINGS:",
      map { "$_ ='$setup->{'settings'}->{$_}'" } grep { $_ ne 'log' } keys %{$setup->{'settings'}}
    );
    $ENV{'INSIGHT_ED_LOCAL_ROOT'} = $settings->{'local_root'} if $settings->{'local_root'};

    # cleanup old lock files, current valid locked files will not delete
    my $handle;
    opendir $handle, '.';
    unlink( grep { index( $_, LCK_EXT ) > -1 } readdir($handle) );
    closedir $handle;

    # Only one engine can be running using the same configuration at a time.
    # So, make a digest string from content of configuration, create a file of that name, exclusive lock the file
    # We want to keep the lockfile open for the duration of the execution of the engine.

    my $lck;
    my $config_digest = sha1_hex($config);
    return ( $self, "Can not open current directory for writing. Exiting." ) unless open $lck, '>'.$config_digest.LCK_EXT;
    return ( $self, "An instance of this Rules Engine is already running using this configuration: $config" ) unless flock ( $lck, LOCK_NB | LOCK_EX );

    # Gather the names of the Grammar files for processing and check the require file syntax and Grammar Class usage

    my %grammar_file;
    my %require_file;
    my %class_file; # used to avoid a class being requested from more than 1 require file
    foreach my $configset ( @{$config} ) {
      if ( $configset->{'load'} ) {
        if ( ! exists $configset->{'interval_handler'} ) {
          if ( $configset->{'process'}->{'type'} eq 'mixed' ) {
            push @errors, 'Mixed process type requires the specification of an interval handler class';
          } else {
            $configset->{'interval_handler'}->{'class'} = 'RULE::DEFAULT::INTERVAL_HANDLER';
          }
        }
        # a required file can contain any number of the needed classes
        foreach ( 'interval_handler', 'data_handler', 'grammar_handler', 'ruleset_handler', 'rule_evaluator', 'action_handler' ) {
          if ( $configset->{$_} ) {
            my $file = $configset->{$_}->{'require_file'};
            if ( $file ) {
              $require_file{$file} = 1;
              my $class = $configset->{$_}->{'class'};
              $class_file{$class} = $file;
            }
          }
        }
        if ( $configset->{'grammar_file'} ) {
          $grammar_file{$configset->{'grammar_file'}} = $configset->{'grammar_handler'}->{'class'}
        }
      }
    }
    foreach ( keys %require_file ) {
      if ( ! -e $_ ) {
        push @errors, "require file '$_' not found\n";
        next;
      }
      if ( $require_file{$_} ) { # Perl file, check syntax
        eval { require $_; };
        push @errors, "Syntax error in require file '$_'\n --- '$@'" if $@;
      }
    }
    return ( $self, 'Grammar file/class error(s):', @errors ) if @errors;

    # Classes must comply with interface specs.
    # These checks need to be done after the require files are processed.
    # Since Perl doesn't have interfaces, we have to check if a using $class->can()
    my %classes;
    foreach my $configset ( @{$config} ) {
      if ( $configset->{'load'} ) {
        # This needs to be created here since additional entries may be added based on the configset definition
        my %REQUIRED_CLASS_METHODS = (
          'ruleset_handler'  => [ 'new', 'get_applicable_ruleset', 'get_all_rulesets' ],
          'data_handler'     => [ 'new', 'notify' ],
          'rule_evaluator'   => [ 'new', 'compare' ],
          'action_handler'   => [ 'new', 'notify' ],
          'grammar_handler'  => [ 'new', 'compile' ],
          'interval_handler' => [ 'new', 'notify' ]
        );
        if ( $configset->{'process'}->{'fire_on_false'} ) {
          # notify_false required method for action handler when the process->fire_on_false flag is set
          push( @{ $REQUIRED_CLASS_METHODS{'action_handler'} }, 'notify_false' );
        }
        foreach my $handler ( keys %REQUIRED_CLASS_METHODS ) {
          next unless exists $configset->{$handler};
          my $class = $configset->{$handler}->{'class'};
          if ( ! $class ) {
            push @errors, "$configset->{'name'}: Missing required 'class' for: $handler";
            next;
          }
          $classes{$handler}{$class} = 1;
          # delay checking for required methods if .NET becuase it is too difficult to use System.Reflection to that on an un-initialized class
          foreach my $method ( @{$REQUIRED_CLASS_METHODS{$handler}} ) {
            my $tmpobj = bless( [], $class );
            push @errors, "$configset->{'name'}: Class '$class' missing required method '$method'" unless $tmpobj->can($method);
          }
        }
      }
    }
    return ( $self, 'Class/method Error(s):', @errors ) if @errors;

    # Create the Admin object for processing commands received on the Admin port.
    eval { ( $self->{'admin'}, @errors ) = RULE::ADMIN->new ( $self, $config ); };
    @errors = ( $@ ) if $@;
    @errors = ( "Could not start Administration. <unknown error>" ) if ! $self->{'admin'} && ! @errors;
    $self->{'admin'}->{'admin_port'} = $settings->{'admin_port'};
    my $error = $self->tcp_socket_init ( 'admin_port', $self->{'admin'} );
    @errors = ( $error ) if $error =~ /\S/;
    return ( $self, "ADMIN FAIL: Error initializing the 'admin' class", @errors ) if @errors;
    $log->print ( "RULE::ADMIN loaded" );

    # create an XML parser object that will be shared across all configuration sets for checking queued data
    my $xml_parser;
    eval { $xml_parser = RULE::XMLCHECK->new(); };
    return ( $self, 'Failed to init XML::Parser: ', $@ ) if $@ || !$xml_parser;

    # Create the Rulesets from the config information
    $self->{'config_select'} = 0;
    foreach my $configset ( @{$config} ) {
      next if ! $configset->{'load'};

      $log->print ( "$configset->{'name'}: load configset" );

      # create the logging object that will output the configset name.
      $configset->{'log'} = RULE::LOGGING->new (
          { 'config_set' => $configset->{'name'},
            'debug'      => $configset->{'debug'} || $log->{'debug'} || 0,
            'log_id'     => $log->{'log_id'},
            'trace'      => $log->{'trace'}
          } );

      $configset->{'settings'} = $settings;

      # Prepare execution statistics that should be output on an hourly basis.
      #
      # When a configset is being processed, it can add items for use and add them to the array of reported items
      #
      # First, create the items to be output
      my @stats_log = (
        'Intervals Processed',
        'Queue Interval Overflows',
        'Items Queued',
        'Items Processed',
        'Avg. Queue Cycle Time',
        'Max. Queue Cycle Time',
        'Avg. Queue Process Time',
        'Data Queue Operations',
        'Syntax Checks',
        'Avg. Interval Processing Time',
        'Max. Interval Processing Time',
        'Data Object Create Count',
        'Avg. Data Object Create Time',
        'Max. Data Object Create Time',
        'Rule Execute Count',
        'Avg. Rule Execute Time',
        'Max. Rule Execute Time',
        'Notify Execute Count',
        'Avg. Notify Execute Time',
        'Max. Notify Execute Time'
      );
      $configset->{'stats_log'} = \@stats_log;
      my %stats = map { $_ => 0 } @stats_log;
      # Next, create any data items that will be used in the statistics reporting but not logged
      $stats{'Total Cycle Time'} = 0;
      $stats{'Queue Process Time'}   = 0;
      $stats{'Last Interval'}    = 0;
      $stats{'Total Interval Processing Time'} = 0;
      $stats{'Data Object Create Count'} = 0;
      $stats{'Total Data Object Create Time'} = 0;
      $stats{'Rule Execute Count'} = 0;
      $stats{'Total Rule Execute Time'} = 0;
      $stats{'Notify Execute Count'} = 0;
      $stats{'Total Notify Execute Time'} = 0;
      # Last, attach the information to the object
      $configset->{'stats'} = \%stats;

      # Configure the 'dataport' and 'testport' for 'tcp' operation if they are specified

      $error = $self->tcp_socket_init ( 'testport', $configset->{'process'} );
      return ( $self, $error ) if $error;
      $error = $self->tcp_socket_init ( 'dataport', $configset->{'process'} );
      return ( $self, $error ) if $error;

      my @queue;
      $configset->{'process_queue'} = \@queue;

      # load the parser object to the configuration set
      $configset->{'xml_parser'} = $xml_parser;

      # Adjust the interval if needed
      $configset->{'process'}->{'interval'} = MIN_INTERVAL if $configset->{'process'}->{'interval'} < MIN_INTERVAL;
      $log->print ( "Interval: '$configset->{'process'}->{'interval'}'" );

      # initialize to process the configset at startup
      $configset->{'last_process'} = time() - $configset->{'process'}->{'interval'};

      # Create the objects for processing.
      foreach my $sel ( 'data_handler', 'interval_handler', 'ruleset_handler', 'grammar_handler', 'action_handler', 'rule_evaluator' ) {
        $log->debug ( "Configure '$configset->{$sel}->{'class'}'" );
        eval { ( $configset->{$sel}->{'object'}, $error ) = $configset->{$sel}->{'class'}->new ( $configset ); };
        return ( $self, "Error initializing the '$configset->{$sel}->{'class'}' class", $@ ) if $@;
        $configset->{$sel}->{'object'}->{'log'} = $configset->{'log'}; # Provide every package with a log object to use.
      }

      # Used while the engine is running for 'reload' control and RULE::ADMIN status information
      $configset->{'ruleset'}->{'status'} = 'running';
    }
    my @stats_log = (
      "Avg. 'port' read time",
      "Avg. Step time",
      'Engine Steps',
    	"Total 'port' read time",
    	"Step time"
    );
    $self->{'stats_log'} = \@stats_log;
    my %stats = map { $_ => 0 } @stats_log;
    $stats{'Engine Steps'} = 0;
    $stats{"Total 'port' read time"} = 0;
    $stats{"Step time"} = 0;
    $self->{'stats'} = \%stats;

    # Creation of the engine is complete. Log the system status information before any processing is done
    $log->print ( $self->mem_usage(), "ENGINE INITIALIZATION COMPLETE" );
    $self;
  }

  # Request the Engine to shutdown and cease the process() command.
  # This is generally invoked by the creator of the engine when the execution is to be terminated
  # due to an interrupt or higher level programming decision.
  sub shutdown {
    my $self = shift;
    $self->{'shutdown'} = SHUTDOWN_REQUEST;
    sleep 1;
  }

  sub mem_usage {
    my $self = shift;
		my @info;
		my $runtime = time() - $self->{'start_time'};
	  $runtime = substr ( $runtime, 0, ( index ( $runtime, '.' ) + 3 ) )+1;
		my @config_info;
		my $result = `powershell ps`;
		for ( split /\n/, $result ) {
			$_ =~ /^\s*\w+\s+\w+\s*(\w+)\s+\w+\s+\w+\s+(\w+.\w+)\s+(\w+)/;
			next unless $3 == $$;
			$self->{'maxmem'} = $1 if $1 > $self->{'maxmem'};
			return (
				"Process memory (Kb): " . $1 . ' -- max: ' . $self->{'maxmem'},
				"Runtime CPU (S)    : $2 / $runtime",
				"CPU usage          : " . sprintf ( '%0.2f%%', ( $2 / ( $runtime || 1 ) ) * 100 )
			);
		}
		"Warning: memory / cpu information is not available";
  }

  sub runtime {
    my ( $self, $settings ) = @_;
    return (
      APP_NAME . ' ' . APP_VERSION,
      "runtime_pid: " . $$,
      "runtime_uptime: " . int( ( time() - $self->{'start_time'} ) / 60 ) . ' min. ',
      $self->mem_usage()
    );
  }

  # Instruct the Engine instance to process one loop at a time.
  # This is meant to be called inside a while(){} type loop by the calling program
  sub process_next {
    my $self = shift;
    my $start_state = shift;
    $self->process ( PROCESS_SINGLE, $start_state );
  }

  # Instruct the Engine instance to process one loop at a time, but block until actual data has been processed
  # Syntax checking and Admin does not count as actual data for this call
  sub process_next_wait {
    my $self = shift;
    $self->process ( PROCESS_WAIT );

  }

  sub process {
    my $self = shift;
    my $process_type = shift;
    my $start_state = shift;

    my $log = $self->{'log'};

    $process_type = PROCESS_BLOCKING unless $process_type;

    my $did_process = 0;
    do {

      my $reload;
      my $step_start = time();
      $self->{'stats'}->{'Engine Steps'}++;

      # log the hourly report
      my ( $mins, $hour, $day ) = (localtime())[MIN_SEL,HOUR_SEL,DAY_SEL];
			$mins = substr( '0'.$mins,-2 );
			if ( $day ne $self->{'log_day'} ) {
        $self->{'log_day'} = $day;        
        $reload = 'Daily' if lc $self->{'settings'}->{'reload'} eq 'daily';
      }
      if ( $hour ne $self->{'log_hour'} or $self->{'shutdown'} == SHUTDOWN_REQUEST ) {
        $self->{'log_hour'} = $hour;
        $reload = 'Hourly' if lc $self->{'settings'}->{'reload'} eq 'hourly';
        my @log_report = $self->mem_usage() if $self->{'shutdown'} != SHUTDOWN_REQUEST;
        unshift @log_report, "SHUTDOWN Statistics" if $self->{'shutdown'} == SHUTDOWN_REQUEST;
        push @log_report, "ENGINE", map { " ^ $_: $self->{'stats'}->{$_}" } @{$self->{'stats_log'}};
        foreach my $cfg ( @{$self->{'config'}} ) {
          push @log_report, uc $cfg->{'name'}, map { " ^ $_: $cfg->{'stats'}->{$_}" } @{$cfg->{'stats_log'}} if $cfg->{'load'};
        }
        $log->print ( @log_report );
      }
			if ( substr( $mins, 0, 1 ) ne substr( $self->{'log_mins'}, 0, 1 ) ) { # every 10 minutes
				$self->{'log_mins'} = $mins;
				$reload = '10 Minute' if $self->{'settings'}->{'reload'} eq '10_min';
      # }
			# if ( $mins ne $self->{'log_mins'} ) { # every minute
				# attempt to perform a complete reload when the memory is too large
				$self->mem_usage();
				if ( $self->{'maxmem'} > ( $self->{'settings'}->{'max_mem'} || 1900000 ) ) { # max_mem is in KBytes
				  if ( $start_state eq 'reload' ) {
						$log->print ("Engine cannot run safely due to excess memmoty usage.");
						$self->{'shutdown'} == SHUTDOWN_REQUEST;
					}
					else {
						$reload = "Memory overflow ($self->{'maxmem'})";
					}
				}
			}

      # The 'shutdown' flag is set by interrupt handling code in the system dependent start-up code.
      if ( $self->{'shutdown'} == SHUTDOWN_REQUEST ) {
        $log->print ( "Shutdown initiated" );
        if ( $self->{'admin'} ) {
          $self->{'admin'}->shutdown();
          $self->{'admin'} = undef;
        }
        $self->{'xml_configuration'} = ''; # to make debugging easier
        $self->{'shutdown'} = SHUTDOWN_COMPLETE;

        $log->print ("Engine halted");
        return 'shutdown';
      }
			
			if ( $reload ) {
				$log->print ("$reload reload of Rules Engine initiated.");
				$self->{'log'}->print( "close admin port socket '$self->{'admin'}->{'admin_port'}'");
				close $self->{'admin'}->{'admin_port_socket'};
				foreach my $cfg ( @{$self->{'config'}} ) {
					foreach my $sel ( 'data', 'test' ) {
						if ( exists $cfg->{'process'}->{$sel.'port_socket'} ) {
							$self->{'log'}->print( "close ${sel}port socket '$cfg->{'process'}->{$sel.'port'}'");
							close $cfg->{'process'}->{$sel.'port_socket'};
						}
					}
				}
				return 'reload';
			}
			
      # This call will close the current log file and open a new one when the day changes.
      $log->set_log_file();

      # Admin commands received are processed and the output immediately returned to the requestor

      # Processing Configset 'testport' input is the next type of input that must be handled as received.
      # This input is a request for a syntax check.
      foreach my $cfg ( @{$self->{'config'}} ) {
        next unless $cfg->{'load'};
        next unless $cfg->{'process'}->{'testport_socket'};
        while ( my $test_socket = $cfg->{'process'}->{'testport_socket'}->accept() ) {
          my $msg;
          my ( $response, @extra );
          if ( $test_socket->recv ( $msg, MAXLEN ) ) {
            chomp $msg;
            $log->debug ( "SYNTAX CHECK: '$msg'" );
            next unless $msg;
            ( $response, @extra ) = $self->process_syntax_check ( $cfg, $msg )
          } else {
            $response = 'no message received';
          }
          # The subroutine either returns error information or the string 'OK'
          if ( $response ne 'OK' ) {
            $log->debug ( $response, @extra );
            $response = "FAIL: $response" . join ( ', ', @extra );
          } elsif ( @extra ) {
            $response = 'WARNING: ' . join ( "\n", @extra );
            $log->print ( "SYNTAX CHECK: $msg", @extra );
          }

          $test_socket->send ( $response );
          $test_socket->close();
          $did_process = 1;
        }
      }
      # if any syntax checks were performed, skip the other operations to re-do Admin input checks
      next if $did_process;

      # Processing Configset 'dataport' input is the next type of input that must be handled as received.
      # The input is to be in XML. The info is parsed for format and an error/OK response is returned.
      # This input queues an entry into the 'process_queue' at the front of the queue to be ahead of any
      # entries from the interval_handler.
      foreach my $cfg ( @{$self->{'config'}} ) {
        next unless $cfg->{'load'};
        next unless $cfg->{'process'}->{'dataport_socket'};
        while ( my $socket = $cfg->{'process'}->{'dataport_socket'}->accept() ) {
          my $msg;
          my $response = 'OK';
          if ( $socket->recv ( $msg, MAXLEN ) ) {
            if ( $cfg->{'xml_parser'}->check_xml ( $msg ) ) {
              $cfg->{'stats'}->{'Data Queue Operations'}++;
              unshift @{$cfg->{'process_queue'}}, $msg;
            } else {
              $response = "FAIL: XML is not valid: $cfg->{'xml_parser'}->{'last_error'}";
            }
            $did_process = 1;
          } else {
            $response = 'FAIL: no message received';
          }
          # The subroutine either returns error information or the string 'OK'
          $log->debug ( $response, $msg ) if $response ne 'OK';
          $socket->send ( $response );
          $socket->close();
        }
      }
      # if any dataport info was processed, skip the other operations to re-do Admin input checks
      next if $did_process;

      $self->{'stats'}->{"Total 'port' read time"} += time() - $step_start;
      $self->{'stats'}->{"Avg. 'port' read time"} = sprintf ( '%0.2f', $self->{'stats'}->{"Total 'port' read time"} / $self->{'stats'}->{'Engine Steps'} );

      # Process the 'interval_handler' operations at the appropriate time interval
      foreach my $cfg ( @{$self->{'config'}} ) {
        next unless $cfg->{'load'};
        next unless ( time() - $cfg->{'last_process'} ) >= $cfg->{'process'}->{'interval'};
        if ( @{$cfg->{'process_queue'}} ) {
          unless ( $cfg->{'overflow_reported'} ) {
            $log->debug ( "Interval for '$cfg->{'name'}' elapsed with items still in queue" );
            $cfg->{'stats'}->{'Queue Interval Overflows'}++;
            $cfg->{'overflow_reported'} = 1;
          }
        } else {
          $cfg->{'overflow_reported'} = undef;
          $log->debug ( "Interval fired for '$cfg->{'name'}'" );
          my $start_time = time();
          $cfg->{'interval_handler'}->{'object'}->notify();
          $cfg->{'stats'}->{'Items Queued'} += @{$cfg->{'process_queue'}};
          my $run_time = time() - $start_time;
          $cfg->{'stats'}->{'Intervals Processed'}++;
          $cfg->{'stats'}->{'Total Interval Processing Time'} += $run_time;
          $cfg->{'stats'}->{'Avg. Interval Processing Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Total Interval Processing Time'} / $cfg->{'stats'}->{'Intervals Processed'} );
          $cfg->{'stats'}->{'Max. Interval Processing Time'} = sprintf ( '%0.2f', $run_time ) if $run_time > $cfg->{'stats'}->{'Max. Interval Processing Time'} ;
          $cfg->{'last_process'} = time(); # updates the internal time when interval processing last occurred
        }
      }

      # Processing the Configset 'process_queue' elements are handled 1 entry per loop.
      # The code cycles through the configsets until some work is done or we have tried all configsets.
      # Low 'priority' will reduce the impact on other processes when the server is not dedicated to the Rules Engine
      my $configset_time = time();
      my $base_config = $self->{'config_select'};
			my $config_action = 'none';
      do {
        my $cfg = @{$self->{'config'}}[$self->{'config_select'}];
        # Only process a configuration if it is set to be loaded and the run status is set.

        if ( $cfg->{'process_queue'} && @{$cfg->{'process_queue'}} ) {
          $config_action = "$cfg->{'name'} - ".(@{$cfg->{'process_queue'}})[0];
        }

        $did_process = $self->process_config_set ( $cfg ) if $cfg->{'load'} && $cfg->{'status'};
        $self->{'config_select'}++;
        $self->{'config_select'} = 0 if $self->{'config_select'} >= @{$self->{'config'}};
      } while ( ! $did_process && $self->{'config_select'} != $base_config );
      $configset_time = time() - $configset_time;

      # Calculate step time to not include the priority based delay
      my $step_time = time() - $step_start;
      print "$self->{'stats'}->{'Engine Steps'} - time = ", sprintf ( '%0.5f', $configset_time ), '/', sprintf ( '%0.5f', $step_time ), " - $config_action\n" if $log->{'trace'} > 1;

      $self->{'stats'}->{'Step time'} += $step_time;
      $self->{'stats'}->{'Avg. Step time'} = sprintf ( '%0.2f', $self->{'stats'}->{"Step time"} / $self->{'stats'}->{'Engine Steps'} );
      $self->{'stats'}->{'Max. Step Time'} = sprintf ( '%0.2f', $step_time ) if $step_time > $self->{'stats'}->{'Max. Step Time'};

      # The only way this point of code is reached is when all Admin, Syntax and Data port requests were empty.
      # The $did_process value will be 1 if a ruleset was processed.
      # Set the Admin port timeout to provide a delay between the processing of the configsets as appropriate.
      $self->process_admin_port( ( $self->{'settings'}->{'priority'} eq 'low' || ! $did_process ) ? IO_TIMEOUT : 0  );

    } while ( $process_type == PROCESS_BLOCKING || ( $process_type == PROCESS_WAIT && ! $did_process ) );

    return 1;
  }

  # initialize a TCP socket for a port
  #  $id is the name of the hash element containing the port #
  #  $cfg is the hash where the port number us expected to be and where the socket handle will be created.
  sub tcp_socket_init {
    my ( $self, $id, $cfg ) = @_;

    return undef unless $cfg->{$id};
    if ( $cfg->{$id.'_socket'} = IO::Socket::INET->new(
      LocalHost => $self->{'settings'}->{'server_ip'},
      LocalPort => $cfg->{$id},
      Proto     => 'tcp',
      Listen    => 10,
      ReUse     => 1 )
    ) {
      $cfg->{$id.'_socket'}->timeout ( 0 );
      $self->{'log'}->print ( "Socket created for '$id' = $cfg->{$id}" );
    } else {
      return "Error initializing the '$id' socket - $cfg->{$id}";
    }
    undef
  }

  # Determine if there is input on the Admin port.
  #
  # The timeout sets the port for non-blocking for subsequent checks within the current 'process' loop.
  sub process_admin_port {
    my $self = shift;
    my $timeout = shift;
    $self->{'admin'}->{'admin_port_socket'}->timeout ( $timeout );
    while ( my $socket = $self->{'admin'}->{'admin_port_socket'}->accept() ) {
      my ( $msg, $response );
      if ( $socket->recv ( $msg, MAXLEN ) ) {
        $self->{'log'}->debug ( "ADMIN COMMAND: '$msg'" );
        $response = $self->{'admin'}->process_admin ( $msg );
      } else {
        $response = 'FAIL: no message received';
      }
      $socket->send ( $response );
      $socket->close();
    }
  }


  # The Syntax Check performed here is due to a request from the 'testport'
  sub process_syntax_check {
    my ( $self, $cfg, $rule ) = @_;
    $cfg->{'stats'}->{'Syntax Checks'}++;

    # create debug data in the data object
    my $xml_info;
    eval { $xml_info = XMLin ( $rule ) };
    $self->{'log'}->debug ( "Firing data handler for Syntax Check" );
    my $data_obj = $cfg->{'data_handler'}->{'object'};
    $data_obj->notify ( $xml_info->{'rule'} ? $rule : undef );
    $rule = $xml_info->{'rule'} if exists $xml_info->{'rule'};

    # test data (syntax checking) requires the creation of a temporary ruleset and and temporary rule
    my $ruleset;
    eval { $ruleset = RULE::RULESET->new(); };
    return ( 'Can not create dynamic ruleset for test:', ( $@ || '<unknown>' ) ) if ( ! $ruleset || $@ );
    my $n = rand(10000);
    my %tmp_rule = ( 'name' => "tmprule$n", 'rule' => $rule, 'type' => 'tmp_rule' );
    my $r;
    eval { $r = RULE::RULE->new ( \%tmp_rule ); };
    return ( 'Failed to create dynamic rule to perform syntax check of rule:', split ( "\n", $r ), '---------', 'ERROR: ' . ( $@  || '<unknown>' ) ) if ( !$r || $@ );
    return ( 'Failed to add dynamic rule to ruleset for syntax check of rule:', split ( "\n", $r ) ) unless $ruleset->add_rule ( $r );

    # get the ruleset for the current configset/data object to allow the 'test' rule to be able to interract with them
    eval { $r->{'parent'} = $cfg->{'ruleset_handler'}->{'object'}->get_applicable_ruleset($data_obj); };
    return ( $@, undef ) if ( $@ );   # Failed to get the ruleset

    # Check for general Syntax errors.
    my $code;
    eval { $code = $cfg->{'grammar_handler'}->{'object'}->compile( $r, $data_obj ); };
    return ( $@, undef ) if ( $@ );   # Return the compile error. This error indicates a 'grammar' definition error.
    return ( "No code to evaluate on rule '$r->{'name'}'" ) unless $code;
    
    if ( my $error = $cfg->{'grammar_handler'}->{'object'}->{'error'} ) {
      $error =~ s/\\/\\\\/g; # escape any back slashes for transmission
      return $error;
    }

    # Check for Context errors where the generated evaluator 'code' cannot work for the current 'data object'.
    eval { $cfg->{'rule_evaluator'}->{'object'}->compare( $data_obj, $code, $r ); };
    return ( "Context error on rule '$r->{'name'}'", $@ ) if $@;
    $self->{'log'}->debug ( "Code: '$code'" );

    if ( $cfg->{'grammar_handler'}->{'object'}->{'warning'} ) {
      return ( 'OK', $cfg->{'grammar_handler'}->{'object'}->{'warning'} );
    } else {
      return ( 'OK' );
    }
  }

  # process a configuration set
  sub process_config_set {
    my $self        = shift;
    my $cfg         = shift;

    my $log = $cfg->{'log'};
    my $did_process = 0;

    if ( $cfg->{'ruleset'}->{'status'} eq 'reload' ) {
      # This is done by a request from an RULE::ADMIN command after a rule is saved.
      my $error;
      $log->print ( "Reload '$cfg->{'ruleset_handler'}->{'class'}'" );
      require "$cfg->{'ruleset_handler'}->{'require_file'}";
      eval { ( $cfg->{'ruleset_handler'}->{'object'}, $error ) = $cfg->{'ruleset_handler'}->{'class'}->new ( $cfg ); };
      if ( $@ ) {
        $self->print ( "Error initializing the '$cfg->{'ruleset_handler'}->{'class'}' class", $@ );
        $cfg->{'ruleset'}->{'status'} = 'not running';
      } else {
        $cfg->{'ruleset'}->{'status'} = 'running';
      }
    }
    return 0 if $cfg->{'status'} eq 'not running';

    # NOTE: do not use 'return' to exit this method from here. The statistics code at the end must be processed.

    # Do not include the time used to reload a configset.
    my $step_start = time();
    $cfg->{'debug_save'} = $cfg->{'log'}->{'debug'};

    # determine if there are any queued entries to process
    if ( @{$cfg->{'process_queue'}} ) {
      $log->debug ( "Processing 'process queue' for $cfg->{'name'}" );
      my $xml_data  = shift @{$cfg->{'process_queue'}};
      $cfg->{'stats'}->{'Items Processed'}++;

      $did_process = 1;
      my @errors;
      my ( $data_obj, $ruleset );

      print '         Start: ', $self->mem_usage(1), "\n" if $log->{'trace'} > 1;
      my $xml_ok = $cfg->{'xml_parser'}->check_xml ( $xml_data );
      print '        XML OK: ', $self->mem_usage(1), "\n" if $log->{'trace'} > 1;

      unless ( $xml_ok ) {
        push @errors, "Queue did not recieve valid XML document: $cfg->{'xml_parser'}->{'last_error'}", $xml_data;
      } else {
        if ( $cfg->{'trace'} ) {
          my $xml_data;
          eval { $xml_data = XMLin ( $xml_data ); };
          my $do_trace = 1;
          foreach ( keys %{$cfg->{'trace'}} ) {
            $do_trace = 0 unless $xml_data->{$_} eq $cfg->{'trace'}->{$_};
          }
          # if doing a trace on this queue item, use a minimum debug level of 1
          $cfg->{'log'}->{'debug'} = $do_trace ? ( $cfg->{'debug_save'} || 1 ) : 0;
        }
        # Process the queued information in the data handler
        $log->debug ( "Firing data handler with data: '$xml_data'" );
        $data_obj = $cfg->{'data_handler'}->{'object'};
        my $start_time = time();
        print '   Do data_obj: ', $self->mem_usage(1), "\n" if $log->{'trace'} > 1;
        eval { $data_obj->notify ( $xml_data ) };
        print 'After data_obj: ', $self->mem_usage(1), "\n" if $log->{'trace'} > 1;
        my $run_time = time() - $start_time;
        $cfg->{'stats'}->{'Data Object Create Count'}++;
        $cfg->{'stats'}->{'Total Data Object Create Time'} += $run_time;
        $cfg->{'stats'}->{'Avg. Data Object Create Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Total Data Object Create Time'} / $cfg->{'stats'}->{'Data Object Create Count'} );
        $cfg->{'stats'}->{'Max. Data Object Create Time'} = sprintf ( '%0.2f', $run_time ) if $run_time > $cfg->{'stats'}->{'Max. Data Object Create Time'};
        if ( $@ ) {
          push @errors,  "Error initializing the '$cfg->{'data_handler'}->{'class'}' class", $@;
        } else {
          # The data_handler can be time intensive. Check for admin port input before processing the rules.
        }
      }

      # get the appropriate ruleset from the given data object
      if ( ! @errors ) {
        eval { $ruleset = $cfg->{'ruleset_handler'}->{'object'}->get_applicable_ruleset($data_obj); };
        push @errors, "FAIL obtaining valid ruleset: $@" if $@;
      }
      print 'After  ruleset: ', $self->mem_usage(1), "\n" if $log->{'trace'} > 1;

      if ( $ruleset && ! @errors ) {
        $log->debug ( scalar @{$ruleset->{'ruleset'}} . " rule(s) in ruleset" );

        my $start_time = time();
        foreach my $arule ( $ruleset->get_all_rules() ) {
          
          my $rule_result = undef;
          # Only execute rules that are marked as 'A'ctive
          # This skips 'C'onditions and 'I'nactive rules
          next unless $arule->{'status'} eq 'A';
          
          # get the code of the rule or just-in-time-compile it
          my $FAIL = 0;

          # If the code was already compiled and the code was saved, use the code to avoid compile tim
          # Otherwise, compile the code.
          if ( ! $arule->{'code'} ) {

            my $code;
            eval { $code = $cfg->{'grammar_handler'}->{'object'}->compile( $arule, $data_obj ); };
            if ( $@ || $cfg->{'grammar_handler'}->{'object'}->{'error'} || ! $code ) {
              # avoid repeated logging of the same error for this rule
              unless ( $arule->{'syntax_error'}->{$xml_data} ) {
                $log->{'ruleset_info'} = $cfg->{'grammar_handler'}->{'object'}->{'ruleset_info'};
                if ( my $err_msg = ( $cfg->{'grammar_handler'}->{'object'}->{'error'} || $@ )  ) {
                  $log->print( "FATAL error on compile of rule '$arule->{'name'}'", $err_msg );
                }
                $log->print( "No code to evaluate on rule '" . $arule->{'name'} . "'" )if ! $code && !$@;
                $log->{'ruleset_info'} = '';
                $arule->{'syntax_error'}->{$xml_data} = 1;
              }
              eval { $cfg->{'action_handler'}->{'object'}->notify( $arule, $data_obj, 'E' ); };
              next;
            }
            if ( $cfg->{'grammar_handler'}->{'object'}->{'warning'} ) {
              $log->{'ruleset_info'} = $cfg->{'grammar_handler'}->{'object'}->{'ruleset_info'};
              $log->print( "WARNING on compile of rule '$arule->{'name'}'", split ( /\n/, $cfg->{'grammar_handler'}->{'object'}->{'warning'} ) );
              $log->{'ruleset_info'} = '';
            }

            # Store compiled code so we won't have to recompile again. Code is only stored in memory.
            # A reload of the rule, will cause a recompile.
            $arule->{'code'} = $code;

            # Compiles are time intensive. Check for admin port input before performing evaluations.

          }
          $log->debug2 ( "Rule: $arule->{'name'}", "Code: $arule->{'code'}" );

          # Get the instance of the evaluator class stored in this configuration set
          my $evaluator_result;
          my $start_time = time();

          eval { $evaluator_result = $cfg->{'rule_evaluator'}->{'object'}->compare( $data_obj, $arule->{'code'}, $arule ); };

          if ( $@ ) {
            # An error occurred during rule evaluation
            chomp $@;
            # avoid repeated logging of the same error for this rule
            unless ( $arule->{'context_error'}->{$xml_data} ) {             
              $log->{'ruleset_info'} = $cfg->{'grammar_handler'}->{'object'}->{'ruleset_info'};
              $log->print( "Context error on rule '$arule->{'name'}'", $@ );
              $log->{'ruleset_info'} = '';
              $arule->{'context_error'}->{$xml_data} = 1;
            }
            # mark the rule as failed on context.
            eval { $cfg->{'action_handler'}->{'object'}->notify( $arule, $data_obj, 'C' ); };
          } else {
            $cfg->{'stats'}->{'Rule Execute Count'}++;
            my $run_time = time() - $start_time;
            $cfg->{'stats'}->{'Total Rule Execute Time'} += $run_time;
            $cfg->{'stats'}->{'Avg. Rule Execute Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Total Rule Execute Time'} / $cfg->{'stats'}->{'Rule Execute Count'} );
            $cfg->{'stats'}->{'Max. Rule Execute Time'} = sprintf ( '%0.2f', $run_time ) if $run_time > $cfg->{'stats'}->{'Max. Rule Execute Time'};
            
            # Clear the flags used to avoid repeated logging of errors on the same ruleset conditions
            $arule->{'syntax_error'}->{$xml_data}  = 0;
            $arule->{'context_error'}->{$xml_data} = 0;

            # The 'notify' method is called whenever a restult of the evaluation is true.
            # The 'notify_false' method requires a configuration setting and is called whenever the result is 'false'.
            # The 'notify_false' method is used to reset states that were set by the 'notify' method.
            if ( $evaluator_result  ) {
              # TRUE rule result
              $cfg->{'log'}->debug( "Rule '$arule->{'name'}' is TRUE" );
              my $start_time = time();
              $cfg->{'stats'}->{'Notify Execute Count'}++;
              eval { $cfg->{'action_handler'}->{'object'}->notify( $arule, $data_obj, 'A' ); };
              my $run_time = time() - $start_time;
              $cfg->{'stats'}->{'Total Notify Execute Time'} += $run_time;
              $cfg->{'stats'}->{'Avg. Notify Execute Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Total Notify Execute Time'} / $cfg->{'stats'}->{'Notify Execute Count'} );
              $cfg->{'stats'}->{'Max. Notify Execute Time'} = sprintf ( '%0.2f', $run_time ) if $run_time > $cfg->{'stats'}->{'Max. Notify Execute Time'};
              $cfg->{'log'}->print( "Caught exception on action (rule: $arule->{'name'})", $@ ) if $@;
            } else {
              # FALSE rule result
              if ( $cfg->{'process'}->{'fire_on_false'} || $cfg->{'action_handler'}->{'object'}->can('notify_false')) {
                $cfg->{'log'}->debug( "notify_false for rule '$arule->{'name'}'" );
                my $start_time = time();
                $cfg->{'stats'}->{'Notify Execute Count'}++;
                eval { $cfg->{'action_handler'}->{'object'}->notify_false( $arule, $data_obj, 'I' ); };
                my $run_time = time() - $start_time;
                $cfg->{'stats'}->{'Total Notify Execute Time'} += $run_time;
                $cfg->{'stats'}->{'Avg. Notify Execute Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Total Notify Execute Time'} / $cfg->{'stats'}->{'Notify Execute Count'} );
                $cfg->{'stats'}->{'Max. Notify Execute Time'} = sprintf ( '%0.2f', $run_time ) if $run_time > $cfg->{'stats'}->{'Max. Notify Execute Time'};
                $cfg->{'log'}->print( "Caught exception on action (notify_false, rule: $arule->{'name'}):", $@ ) if $@;
              }
              $cfg->{'log'}->debug( "Rule '$arule->{'name'}' is FALSE" );
            }
            # 'notify' actions operations can be time intensive. Check for admin port input before continuing.
          }
        }
      } else {
        # Ruleset is empty
        push @errors, "No rules to process or data object had no applicable ruleset associated", "Relevant error: " . $RULE::RULESET::ERROR;
      }
      print 'Done:           ', $self->mem_usage(1), "\n" if $log->{'trace'} > 1;
      $log->print( @errors ) if @errors;
    }
    $cfg->{'log'}->{'debug'} = $cfg->{'debug_save'} if $cfg->{'debug_save'};

    $cfg->{'stats'}->{'Queue Process Time'} += time() - $step_start;
    if ( @{$cfg->{'process_queue'}} == 0 and $did_process ) {
      $cfg->{'stats'}->{'Last Interval'} = $cfg->{'stats'}->{'Intervals Processed'};
      # perform the statistics reporting calculations when the all interval queued items have been processed
      my $queue_time = time() - $cfg->{'last_process'}; # updates the internal time when data processing last occurred
      $cfg->{'stats'}->{'Total Cycle Time'} += $queue_time;
      $cfg->{'stats'}->{'Avg. Queue Cycle Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Total Cycle Time'} / $cfg->{'stats'}->{'Intervals Processed'} );
      $cfg->{'stats'}->{'Max. Queue Cycle Time'} = sprintf ( '%0.2f', $queue_time ) if $queue_time > $cfg->{'stats'}->{'Max. Queue Cycle Time'};
      $cfg->{'stats'}->{'Avg. Queue Process Time'} = sprintf ( '%0.2f', $cfg->{'stats'}->{'Queue Process Time'} / $cfg->{'stats'}->{'Intervals Processed'} );
    }

    return $did_process;
  }

  sub DESTROY {
  	my $self = $_[0];
		$self->{'log'}->print( "close admin port socket '$self->{'admin'}->{'admin_port'}'");
   	close $self->{'admin'}->{'admin_port_socket'};
    foreach my $cfg ( @{$self->{'config'}} ) {
    	foreach my $sel ( 'data', 'test' ) {
	    	if ( exists $cfg->{'process'}->{$sel.'port_socket'} ) {
			    $self->{'log'}->print( "close ${sel}port socket '$cfg->{'process'}->{$sel.'port'}'");
		    	close $cfg->{'process'}->{$sel.'port_socket'};
		    }
		  }
    }
    $self->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }




# this is a package that is only used to look for well formed XML
# It can be used as either a static object or instance object
package RULE::XMLCHECK;
  use XML::Parser;
  use strict;

  sub new {
    my ($class) = @_;
    my $self = bless( {}, $class );
    $self->{'parser'} = new XML::Parser( Style => 'Tree' ) || die("Can not create XML::Parser");
    $self;
  }

  #static method for checking XML
  #returns true if XML is well formed
  sub check_xml {
    my ( $self, $data ) = @_;
    return 0 unless $self->{'parser'};
    my $valid = eval { $self->{'parser'}->parse($data); };
    $self->{'err'} = $@ || '';
    return ( !$@ && $valid );
  }

  #return the last error encountered
  sub get_last_error{
    my $self = shift;
    $self->{'err'};
  }



package RULE::DEFAULT::DATA_HANDLER;

  sub new {
    my ( $class, $settings ) = @_;

    my $self = bless {}, $class;
    $self->{'log'} = $settings->{'log'};
    $self;
  }

  sub notify {
    1;
  }

  sub DESTROY {
    $_[0]->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }


package RULE::DEFAULT::RULESET_HANDLER;

  sub new {
    my ( $class, $settings ) = @_;

    my $self = bless {}, $class;
    my $file = $settings->{'grammar_file'};
    die ( "Rule file '$file' missing or invalid" ) if ! $file || ! -e $file;
    $self->{'ruleset'} = new RULE::RULESET($file);
    die($RULE::RULESET::ERROR) unless $self->{'ruleset'};
    $self->{'log'} = $settings->{'log'};
    $self;
  }

  sub get_applicable_ruleset {
    my $self = shift;
    $self->{'ruleset'};
  }

  sub get_all_rulesets {
    my $self = shift;
    ( $self->{'ruleset'} );
  }

  sub DESTROY {
    $_[0]->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }



package RULE::DEFAULT::ACTION_HANDLER;

  sub new {
    my ( $class, $args ) = @_;
    my $self = bless {}, $class;
    $self->{'log'}  = $args->{'log'};
    $self->{'args'} = $args;
    $self;
  }

  sub DESTROY {
    $_[0]->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }



package RULE::DEFAULT::GRAMMAR_HANDLER;

  use constant PRE_EXT       => 'grammar_precompile_';
  use constant MODULE_EXT    => '.pm';
  use Digest::SHA1 qw(sha1_hex);
  use Parse::RecDescent;

  sub new {
    my ( $class, $args ) = @_;
    my $self = bless {}, $class;

    die ( "Failure opening file '$args->{'grammar_file'}'" ) unless open my $FP, $args->{'grammar_file'};
    my $grammar = join ( '', <$FP> ); # the grammar instructions is handled as a single line of text.
    close $FP;
    return ( undef, "Failure loading file" ) unless $grammar;
    my $first_rule;
    foreach ( split /\n/, $grammar ) {
      if ( $_ =~ /^\s*(\w+):\s*$/ ) {
        $first_rule = $1;
        last;
      }
    }
    die ( "$args->{'grammar_file'}: Can not find first rule" ) unless $first_rule;

    $self->{'first_rule'} = $first_rule;
    $self->{'args'}       = $args;
    $self->{'log'}        = $args->{'log'};  # instance logging object

    my $parser;
    my $fhash  = sha1_hex($args->{'grammar_file'});
    my $ghash  = sha1_hex($grammar);
    my $gclass = PRE_EXT . "${fhash}_${ghash}";
    my $gfile  = $gclass . MODULE_EXT;
    if ( -e $gfile ) {
      require $gfile;
      $parser = $gclass->new();
      if ( !$parser || !$parser->isa('Parse::RecDescent') ) {
        $self->{'log'}->print ( "Corrupt cached grammar" );
        unlink($gfile);
      } else {
        $self->{'log'}->print ( "Using cached grammar" );
      }
    } else {
      # Delete files based on the 'grammar_file'
      if ( opendir my $handle, '.' ) {
        foreach ( readdir($handle) ) {
          unlink $_ if substr ( $_, 0, length ( PRE_EXT.$fhash ) ) eq PRE_EXT.$fhash;
        }
        closedir $handle;
      }
    }
    my $new_obj = 0;
    if ( !$parser ) {
      $parser = Parse::RecDescent->new($grammar);
      $new_obj = 1;
    }
    if ( !$parser ) {
      die("Could not create Parse::RecDescent object");
    }

    if ($new_obj) {
      $self->{'log'}->print ( "Creating grammar cache" );
      Parse::RecDescent->Precompile( $grammar, $gclass );
    }
    $self->{'RD_parser'} = $parser;
    $self;
  }

  sub compile {
    my $self      = shift;
    my $parser    = $self->{'RD_parser'};
    my $perl_code = '';
    eval '$perl_code = $parser->' . $self->{'first_rule'} . '(' . $self->{'rule'} . ')';
    $perl_code;
  }

  sub DESTROY {
    $_[0]->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }



package RULE::DEFAULT::INTERVAL_HANDLER;

  sub new {
    my ( $class, $settings ) = @_;
    my $self = bless {}, $class;
    $self->{'log'}   = $settings->{'log'};
    $self->{'name'}  = $settings->{'name'};
    $self->{'process_queue'} = $settings->{'process_queue'};
    $self;
  }

  sub notify {
    my $self = shift;
    $self->{'log'}->debug ( "Queueing '$self->{'name'}'" );
    push @{$self->{'process_queue'}}, '<queue name="' . $self->{'name'} . '" />';
  }

  sub DESTROY {
    $_[0]->{'log'}->print('An instance of ' . ref($_[0]) . ' unloaded');
  }

1;
