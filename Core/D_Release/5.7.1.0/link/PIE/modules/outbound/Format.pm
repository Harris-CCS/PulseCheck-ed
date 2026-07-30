package Format;

use strict;
use POE;
use corelib;
use base qw(corelib);
use Storable qw(lock_store);
use outbound::PrintFormat;

sub new {
	my $class = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my $self = {};
	bless($self,$class);

	unless( ref $self && $self->_init($heap) ) {
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("FORMAT COMPLETE \n-- END MESSAGE TRACE --");
			$self->{trace}->{write}->((caller(0))[1..3]);
			$self->{trace}->{reset_trace}->();
		}
		$kernel->post($alias,'schedule');
	}

	return $self;	
}

sub _init {
	my $self = shift;
	my $heap = shift;
	$self->{trace} = $heap->{msgtrace};
	return 1 if ($heap->{'code'} =~ /hie/i);

	if ($heap->{options}->{'daylog'}->{'val'} eq 'Y' &&
	    $heap->{options}->{'protocol'}->{'val'} ne 'SOCKET') {
		eval {
			require "$heap->{paths}->{'output'}\\$heap->{options}->{'daylogfmt'}->{'val'}_24hourlog.pm";
		};

		if ($@) {
			print STDERR "[".corelib::errortime()."] Error module failed to load $@\r\n";
		} else {
			$self->{hourlog_package} = uc($heap->{options}->{'daylogfmt'}->{'val'}.'_24hourlog');
		}
	}

	if ($heap->{options}->{'adtbillcpy'}->{'val'} eq 'Y') {
		eval {
			my $module = lc($heap->{options}->{'adtbilllogfmt'}->{'val'}."_adtbilllog.pm");
			require "$heap->{paths}->{'output'}\\$module";
		};

		if ($@) {
			print STDERR "[".corelib::errortime()."] Error module failed to load $@\r\n";
		}
	}

	return ($@ ? 0 : 1);
}

## This module will be yielded to by either the outbound
## validate or transform layer
##
sub format_message {
	my $self = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my $ibexkey     = $heap->{data}->{temp}->{currentibex};
	my $custom_type = $heap->{custom_type}; ## Example: 24hourlog
	$self->{daylogflag} = 0;

	## all custom method types methods are dynamic. The
	## key will have 'format_' concantinated onto the front
	## of it to form the method.  Example is a custom key for
	## 24hourlog, the method name is 'format_24hourlog'
	##

	## first find custom type
	## processing check 
	##
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Outbound Format format_message start\n");
	}

	## HIE Process 
	##
	if ($heap->{'code'} =~ /hie/i) {
		my $print_format_object = PrintFormat->new($heap);
 
		if ( exists $heap->{'options'}->{'usealternateengine'} && 
		     $heap->{'options'}->{'usealternateengine'}->{'val'} eq 'YES' ) {
			$print_format_object->process_hie_alternate( { 'heap' => $heap } );
		} else {
			$print_format_object->process_hie($heap);
		  }
	
		## cleanup heap
		##
		for my $key (qw(personid acctnum document_results directory provider_metadata provider_content_type)) {
			delete $heap->{$key} if (exists $heap->{$key});
		}

		## IF ATNA Logging failed stop processing reschedule
		## event for processing
		##
		if ( exists $print_format_object->{'atna_error'} &&
		     $print_format_object->{'atna_error'} ) {
			## Critical ATNA failure will stop processing
			##
			if ( exists $print_format_object->{'atna_error_code'} &&
			     $print_format_object->{'atna_error_code'} ) {
				$kernel->post($alias,'schedule');
				return;
			}
		}

		## Are there still files to process
		## if not back to schedule
		##
		unless(scalar(@{$heap->{queuefiles}})) {
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("FORMAT COMPLETE \n-- END MESSAGE TRACE --");
				$self->{trace}->{write}->((caller(0))[1..3]);
				$self->{trace}->{reset_trace}->();
			}
			$kernel->post($alias,'schedule');
			return;
		}

		$kernel->post($alias,'process outbound');
		return;
	}

	if ($custom_type && exists $heap->{custom_process}->{$custom_type} &&
	    $heap->{custom_process}->{$custom_type}) {
		for my $ibex (keys %{$heap->{data}->{'temp'}->{uniqueibex}}) {
			$self->process_special($heap,$ibex);
		}

		$self->{daylogflag} = 1;
		$heap->{custom_process}->{$custom_type} = 0;
		$heap->{'data'}->{'temp'}->{'uniqueibex'} = {};
		delete $heap->{'process_info'} if (exists $heap->{'process_info'});
	} else {
		## single process like lynx_outbound emr_text
		## adtbill is skipped and handled as the final process
		##
		$self->process_format($heap,$ibexkey) unless $heap->{'process_adtbill'};
	  }

	## note: the last message id will be used by
	##	 the router for updates currently
	##
	unless(scalar(@{$heap->{queuefiles}})) {
		## Do all final processing here
		## anything run only once and at the end 
		## before routing like adtbilllog
		##
		unless($self->final_process($heap)) {
			print STDERR "[".corelib::errortime()."] Error: outbound format final process method for $heap->{path}\r\n";
		}	
	
		## needs ref reassignment for dbupdate processing
		## need to change heap->{data} hash in future
		##
		$heap->{files} = $heap->{data}->{files};

		## clear temp key/vals
		## go to router
		## router will execute dbupdates
		##
		delete $heap->{data}->{temp};
		delete $heap->{data}->{fields};
		delete $heap->{ibex5lobjects};
		delete $heap->{xmlsimple};

		$heap->{'close_message_id'} = '';

		## Make sure there are files to route
		##
		my $routeflag = 0;
		if (opendir(DIR,"$heap->{queuelist}->{sourcequeue}")) {
			$routeflag = ((scalar(grep ! /^\./, readdir(DIR))) ? 1 : 0);
			closedir(DIR);
		}

		$kernel->post($alias,($routeflag ? 'route message' : 'schedule'));

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("FORMAT COMPLETE \n-- END MESSAGE TRACE --");
			$self->{trace}->{write}->((caller(0))[1..3]);
			$self->{trace}->{reset_trace}->();
		}

		return;
	}

	## Event Loop Process
	##
	$heap->{'message_id'} = '';
	$heap->{data}->{temp} = {};

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("FORMAT COMPLETE \n-- END MESSAGE TRACE --");
		$self->{trace}->{write}->((caller(0))[1..3]);
		$self->{trace}->{reset_trace}->();
	}
	
	## store data/files hash in case of recovery
	##
	## Store all hash information in event of error or shutdown, for recovery
	##			
	if ( exists $heap->{'data'}->{'files'}        &&
                exists $heap->{'queuelist'}->{'tempdir'} &&
                exists $heap->{'instance_id'} ) {
			lock_store( $heap->{'data'}->{'files'},
                        $heap->{'queuelist'}->{'tempdir'}."\\\\".$heap->{'instance_id'}.'_router_recover'
                );
	}

	$kernel->post($alias,'process outbound');

	return;
}

sub process_special {
	my $self     = shift;
	my $heap     = shift;
	my $ibex     = shift;
	my $msg_type = $heap->{custom_type}; ## Example: 24hourlog

	## there is only one type per heap
	##
	my $method = 'format_'.$msg_type;

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Outbound Format process_special: MSG_TYPE: $msg_type");
	}

	if ($heap->{custom_process}->{$msg_type}) {
		my $results;
		eval {
			$results = $self->$method($heap,$ibex);
		};
		
		if ($@) {
			print STDERR "[".corelib::errortime()."] Error: outbound format method $method not defined\r\n";
		}
	}

	return;
}

sub format_24hourlog {
	my $self    = shift;
	my $heap    = shift;
	my $ibex    = shift;
	my $results = $heap->{data}->{temp}->{results}->{$ibex};

	if ($heap->{'options'}->{'daylog'}->{'val'} eq 'Y' &&
	    $heap->{options}->{'protocol'}->{'val'} ne 'SOCKET') {
		my $mod_obj = $self->{hourlog_package}->new($heap);
		my $result  = $mod_obj->print_message($heap,$results);
	}

	return;
}

## Main processing loop for queued files
##
sub process_format {
	my $self = shift;
	my $heap = shift;
	my $ibex = shift;
	my $path = $heap->{paths};
	my $package = $heap->{code}.'_format';

	## codes match first part 
	## of format module
	##
	eval {
		my $module = $package.'.pm';
		require "$heap->{'paths'}->{'output'}\\$module";
	};

	if ($@) {
		print STDERR "[".corelib::errortime()."] Error $package process failed $@\r\n";
	} else {
		my $lf_obj = $package->new($heap);

		unless ($lf_obj->process_message($heap,$ibex)) {
			print STDERR "[".corelib::errortime()."] Error $package process message failed for ibex $ibex\r\n";
		}
	  }

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Outbound $package finish $@");
	}
}

## All final executions 
## prior to being routed
##
sub final_process {
	my $self = shift;
	my $heap = shift;
	my $retval = 1;

	## hl7 adt_billlog
	## This is called as a final process since it is only 
	## processed once.  Unlike the 24hourlog which will process
	## each patient from the transform layer like standard processing
	##
	if (exists $heap->{'options'}->{'adtbillcpy'} &&
	    $heap->{'options'}->{'adtbillcpy'}->{'val'} eq 'Y') {
		my $module = $heap->{'options'}->{'adtbilllogfmt'}->{'val'}.'_adtbilllog';
		my $billlog_object = $module->new($heap);
		unless($billlog_object->print_message($heap)) {
			print STDERR "[".corelib::errortime()."] Error outbound format adt bill log failed\r\n";
			$retval = 0;
		}
	}

	return $retval;	
}

1;
