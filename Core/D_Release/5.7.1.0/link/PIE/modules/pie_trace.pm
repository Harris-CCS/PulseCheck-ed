package Pie_Trace;

use strict;
use FileHandle;
use File::Path;
use File::Copy;
use Data::Dumper;

sub new {
	my $class = shift;
	my $heap  = shift;
	my $self  = {};

	bless($self, $class);
	ref($self) ? $self : undef;
}

sub message_trace {
	my $self = shift;
	my $heap = shift;
	my $now  = localtime();

	my $modulename = 'CALLED --> MODULE: '.(split /\\+/,shift(@_))[-1];
	my $sourcefile = 'SOURCE FILE: '.shift(@_);
	my $sourceline = 'SOURCE LINE: '.shift(@_);
	my $subroutine = 'SUB ROUTINE: '.$1 if (shift(@_) =~ /\:+(.*)$/);

	$sourcefile  =~ s/\\+$//;
	$sourcefile .= ' used in --> ( pie.ibx )' if ($sourcefile =~ /(\\poe|\/poe)/ig);
	my $spacer   = "\t" if ($sourceline =~ /\\/g);

	my @tmp = ($spacer.$sourcefile,$sourceline,"\t$modulename --> $subroutine");

	for my $info (@{$self->{trace_info}}) { 
		push(@tmp,"$spacer\t".$info);
	}

	push(@tmp,('-' x 20));

	for my $item (@tmp) {
		my $ctr = ( $item =~ /(poe|pie\.ibx)/i ? 0 : 1);

		if (exists $heap->{preappendflag} && $heap->{preappendflag}) {
			push(@{$self->{pre_trace_info}},($ctr ? "\t$item\n" : "$item\n"));
		}

		if (exists $self->{tracefilehandle}) {
			if (! $self->{tracefilehandle}->print(($ctr ? "\t$item\n" : "$item\n"))) {
				print STDERR "[$now] PIE TRACE FILE Error write: $!\n";
			}
		}

		$ctr++;
	}

	@{$self->{trace_info}} = ();
}

sub dump_opts_fields {
	my $self = shift;
	my $heap = shift;

	if (exists $heap->{message}->{raw} && $heap->{message}->{raw}) {
		push(@{$self->{trace_info}}, "\n** RAW MESSAGE **\n\n".$heap->{message}{raw}."\n\n** END RAW MESSAGE **\n\n",
				"HASH \$opts which is \$heap->{options}"
		);
	}

	for (keys %{$heap->{options}}) {
		if (ref($heap->{options}->{$_}) eq 'HASH') {
			push(@{$self->{trace_info}},"\tKEY: $_\tVALUE: ".$heap->{options}->{$_}{'val'});
		} else {
			push(@{$self->{trace_info}},"\tKEY: $_\tVALUE: ".$heap->{options}->{$_});
		  }
	}

	push(@{$self->{trace_info}},"HASH \$fields which is \$heap->{message}{mapped}");

	for (keys %{$heap->{message}->{mapped}}) {
		push(@{$self->{trace_info}},"\tKEY: $_\tVALUE: ".$heap->{message}{mapped}->{$_});
		if (ref($heap->{message}{mapped}->{$_}) eq 'HASH') {
			for my $subkey (keys %{$heap->{message}{mapped}->{$_}}) {
				if ( ( defined $subkey ) && ( exists $heap->{message}{mapped}->{$_}->{$subkey} ) ) {
					push(@{$self->{trace_info}},"\t\t\t\tKEY: $subkey\tVALUE: $heap->{message}{mapped}->{$_}->{$subkey}");
				}
			}
		} else {
			for my $subkey (@{$heap->{message}{mapped}->{$_}}) {
				push(@{$self->{trace_info}},"\t\t\t\t\tSCALAR: $subkey");
				if (ref($subkey) eq 'HASH') {
					for my $key2 (keys %$subkey) {
						if ( ( defined $key2 ) && ( exists $subkey->{$key2} ) ) {
							push(@{$self->{trace_info}},"\t\t\t\t\t\tKEY: $key2\tVALUE: $subkey->{$key2}");
						}
					}
				} else {
					if ($subkey) {
						push(@{$self->{trace_info}},"\t\t\t\tVALUE: $subkey");
		  		  	}
		  		  }
		  	}
		  }
	}
}

sub add_item {
	my $self = shift;
	my $heap = shift;
	for my $val (@_) {
		push(@{$self->{trace_info}},$val);
	}

	return;
}

sub reset_trace {
	my $self = shift;
	my $heap = shift;

	if ($heap->{print_heap}) {
		my $heapdump = Data::Dumper->Dump([$heap],['heap']);
		$self->{tracefilehandle}->print($heapdump) if (defined $self->{tracefilehandle});
	}

	if (defined $self->{tracefilehandle}) {
		$self->{tracefilehandle}->close;
		delete $self->{tracefilehandle};
	}

	return;
}

sub reset_unlink {
	my $self = shift;
	my $now = localtime();

	if (defined $self->{tracefilehandle}) {
		$self->{tracefilehandle}->close;
		delete $self->{tracefilehandle};
	}

	unless(unlink($self->{tracefile})) {
		print STDERR "[$now] Error tracing rename_tracefile failed to delete old tracefile $self->{tracefile}\r\n";
		return 0;		
	}

	return 1;
}

sub set_tracefile {
	my $self   = shift;
	my $heap   = shift;
	my $retval = 1;
	my $now    = localtime();
	return $retval if (defined($self->{tracefilehandle}) && -e $self->{tracefile} );

	my $tracelogdir = $heap->{paths}->{logs}.'tracelogs\\\\';

	if (! -d $tracelogdir) {
		if (! mkpath($tracelogdir) ) {
			print STDERR '[ '.$now.' ] - FAILED TO CREATE TRACE LOG DIRECTORY'."\n";	
		}
	}

	my $messageid = $heap->{'message id'} || $heap->{'message_id'};

	$self->{tracelogdir}  = $tracelogdir;
	my $name = $heap->{path}.'_'.$messageid;
	unless(exists $heap->{path} && $heap->{path}) {
		$name = 'tmp'.$heap->{sessionalias};
	}

	$self->{tracefile}    = $tracelogdir.$name.'_'.$heap->{'instance_id'}.'_trace.log';
	$self->{tracefilehandle} = FileHandle->new(">$self->{tracefile}");

	if (exists $heap->{preappendflag} && ! $heap->{preappendflag}) {
		if (scalar(@{$self->{pre_trace_info}})) {
			for my $info (@{$self->{pre_trace_info}}) {
				$self->{tracefilehandle}->print("$info");
			}
		}
	}

	if (! defined($self->{tracefilehandle}) ) {
		print STDERR "Unable to open trace file: $self->{tracefile}\n";
		$retval = 0;		
	} else {
		$heap->{logger}->{msgtrace}->{trace_on} = 1;
	  }

	return $retval;
}

## used to set tracefile name other than standard
##
sub set_custom {
	my $self = shift;
	my $heap = shift;
	my $name = shift;

	my $retval = 1;
	my $now    = localtime();
	return $retval if (defined($self->{tracefilehandle}) && -e $self->{tracefile} );

	my $tracelogdir = $heap->{paths}->{logs}.'tracelogs\\\\';

	if (! -d $tracelogdir) {
		if (! mkpath($tracelogdir) ) {
			print STDERR '[ '.$now.' ] - FAILED TO CREATE TRACE LOG DIRECTORY'."\n";	
		}
	}

	$self->{tracelogdir}  = $tracelogdir;

	my $messageid = $heap->{'message id'} || $heap->{'message_id'};
	$self->{tracefile}       = $tracelogdir.$name.'_'.$heap->{path}.'_'.$messageid.'_'.$heap->{'instance_id'}.'_trace.log';
	$self->{tracefilehandle} = FileHandle->new(">$self->{tracefile}");

	if (! defined($self->{tracefilehandle}) ) {
		print STDERR "Unable to open trace file: $self->{tracefile}\n";
		$retval = 0;		
	}

	return $retval;
}

sub set_tracefile_append { ## used in 4.0
	my $self   = shift;
	my $heap   = shift;
	my $retval = 1;
	my $now    = localtime();
	return $retval if (defined($self->{tracefilehandle}) && -e $self->{tracefile} );

	my $tracelogdir = $heap->{paths}->{logs}.'tracelogs\\\\';

	if (! -d $tracelogdir) {
		if (! mkpath($tracelogdir) ) {
			print STDERR '[ '.$now.' ] - FAILED TO CREATE TRACE LOG DIRECTORY'."\n";	
		}
	}

	$self->{tracelogdir}     = $tracelogdir;
	my $messageid = $heap->{'message id'} || $heap->{'message_id'};
	$self->{tracefile}       = $tracelogdir.$heap->{path}.'_'.$messageid.'_'.$heap->{'instance_id'}.'_trace.log';
	$self->{tracefilehandle} = FileHandle->new(">>$self->{tracefile}");

	if (! defined($self->{tracefilehandle}) ) {
		print STDERR "Unable to open trace file: $self->{tracefile} $!\n";
		$retval = 0;		
	}

	return $retval;
}

## this is a method in the event that redirection
## occurs while tracing is on.  It will change the 
## trace file to reflect the new path
##
sub rename_tracefile { 
	my $self    = shift;
	my $heap    = shift;
	my $newname = shift;
	my $now     = localtime();
	my $oldpath;

	if (-e $self->{tracefile}) {
		my $tmp = (split/\_/,$self->{tracefile})[0] if -e $self->{tracefile};
		$tmp =~ /^.*\\(.*)$/;
		$oldpath = $1;
	}

	return 0 unless(defined($self->{tracefilehandle}));
	$self->{tracefilehandle}->close;

	my $messageid = $heap->{'message id'} || $heap->{'message_id'};
	if ($newname) {
		$self->{newtracefile} = $self->{tracelogdir}.$newname.'_trace.log' if $newname;
	} else {
		$self->{newtracefile} = $self->{tracelogdir}.$heap->{path}.'_'.$messageid.'_'.$heap->{'instance_id'}.'_trace.log';
	  }

	unless(copy($self->{tracefile},$self->{newtracefile})) {
		print STDERR "[$now] Error tracing rename_tracefile failed to reset trace file name to $self->{newtracefile}\r\n";
		return 0;		
	}

	if (-e $self->{tracefile}) {
		unless(unlink($self->{tracefile})) {
			print STDERR "[$now] Error tracing rename_tracefile failed to delete old tracefile $self->{tracefile}\r\n";
			return 0;		
		}
	}

	$self->{tracefile} = $self->{newtracefile};
	delete $self->{newtracefile};
	$self->{tracefilehandle} = FileHandle->new(">>$self->{tracefile}");

	if (! defined($self->{tracefilehandle}) ) {
		print STDERR "Unable to open trace file: $self->{tracefile}\n";
		return 0;		
	}

	return 1;
}

sub load_tracing {
	my $self        = shift;
	my $heap        = shift;
	my $instance_id = shift;

	$heap->{msgtrace}->{trace_on} = 1;

	if (-e "$heap->{paths}->{'config'}$instance_id.heap") {
		$heap->{print_heap} = 1;
	}

	$heap->{msgtrace}->{write} = sub {
		my $module_name = (split /\\+/,(caller())[1])[-1];
		unshift(@_,$heap,$module_name);
		$self->message_trace(@_); 
	};

	$heap->{msgtrace}->{reset_trace} = sub {
		unshift(@_,$heap);
		$self->reset_trace(@_);
	};

	$heap->{msgtrace}->{dump_opts_fields} = sub {
		$self->dump_opts_fields($heap);
	};

	$heap->{msgtrace}->{add} = sub {
		unshift(@_,$heap);
		$self->add_item(@_);
	};

	$heap->{logger}->{msgtrace} = $heap->{msgtrace};

	return;
}

1;
