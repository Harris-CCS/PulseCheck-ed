package order_num_core;

use strict;
use corelib;
use TPED::DB;
use libcore01;
use base qw(PIE::CORELIBS);

use constant {ORDER_SENT   => 'S',
              ORDER_ERROR  => 'A',
              ORDER_UPDATE => 'ORR',
};

sub new {
	my $class = shift;
	my $paths = shift;
	my $self  = {};
	bless( $self, $class );

	require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';

	return $self;
}

sub process_message {
	my $self = shift;
	my $heap = shift;

	$self->{__PACKAGE__} = __PACKAGE__;

	## SET GLOBALS FOR OBJECT USED IN MODULE AND LIBCORE ##

	$self->{db}         = (defined $heap->{dbh} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{root}       = $heap->{paths}->{root};
	$self->{trace}      = $heap->{msgtrace};
	$self->{fields}     = $heap->{message}->{mapped};
	$self->{logger}     = $heap->{logger};
	$self->{options}    = $heap->{options};
	$self->{msh_site}   = $heap->{'msh_site'};
	$self->{message_id} = $heap->{'message id'};
	$self->{rawmsg}     = $heap->{message}->{parsed};	

	$self->{site_match} = 'N';
	$self->{systime}    = corelib::timestamp_no_secs();

	my %other_data = (
	        'message_type'  => $self->{fields}->{'message'}->{'type'},
	        'message_event' => $self->{fields}->{'message'}->{'event'},
	);

	$self->{logger}->update_hl7($self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options();

	if ( $self->{site_match} eq 'N' ) {
		$self->{logger}->add_info($self->{message_id},
					  'PE_31',
					  $self->{fields}->{'message'}->{'facility'}
		);

		$self->{logger}->add_info($self->{message_id},
					  'PE_20',
					  $self->{siteconf}->{'name'}
		);

		$self->{trace}->{add}->( 'PIE_ERROR_INVALID_SITE',
					"\t".'$self->{fields}->{message}->{facility}: '.$self->{fields}->{message}->{facility},
					'PIE_ERROR_DEFAULT_SITE',
					"\t".'$self->{siteconf}->{name}: '.$self->{siteconf}->{'name'}
		) if ($self->{trace}->{trace_on});
	}

	my ( $ibx, $los, $results, $face, $pat);
	my $ordtable = (substr( $self->{siteconf}->{'orderentry'}, 1, 1 ) eq 'Y' ? 'ord_details' : 'ord');

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('HASH VAR $self->{options}->{ordernumber}->{val}: '.$self->{options}->{'ordernumber'}->{val});
	};

	if ( $self->{options}->{'ordernumber'}->{'val'} eq 'ibexlosecs' ) {
		$ibx = substr( $self->{fields}->{'order'}->{'ibexordernumber'}, 0, 14 );
		my $los1 = substr( $self->{fields}->{'order'}->{'ibexordernumber'}, 14 );
		
		my $sql = "SELECT ibex,losecs, face, department FROM $ordtable ".
		          "WHERE ibex = ? AND losecs = ? AND site = ?";
		my $sqlvalues = [$ibx,$los1,$self->{msh_site}];
		
		eval {$results  = $self->{'db'}->select_rows( $sql,$sqlvalues);};				
    if ( $@ ) { 
    	print STDERR (caller())[3]." - $@\r\n"; 
    }
		$ibx = $results->[0]->{'ibex'} || $ibx;
		$los = $results->[0]->{'losecs'};
	} elsif ( $self->{options}->{'ordernumber'}->{'val'} eq 'order_number' ) {
		if($self->{fields}->{'order'}->{'acctnum'} =~ /\S/){
			$pat = $self->pat_lookup('acctnum', $self->{fields}->{'order'}->{'acctnum'});
			if($pat->[0]->{'ibex'} =~ /\S/) { 
				$ibx = $pat->[0]->{'ibex'};
			} else {
				# get patient information for HL7 message for log file, since patient found in PulseCheck
				my $PID = $self->{rawmsg}->{'PID'};
				my $hl7medrec = $PID->[0]->[3]->[1];
				my $hl7lname = $PID->[0]->[5]->[1];
				my $hl7fname = $PID->[0]->[5]->[2];
				my $hl7acctnum = $PID->[0]->[18]->[1];
				my %other_data = (
				  'patient_fname'   => $hl7fname,
				  'patient_lname'   => $hl7lname,
				  'patient_medrec'  => $hl7medrec,
				  'patient_acctnum' => $hl7acctnum,
				);
				$self->{logger}->update_hl7($self->{message_id}, $heap->{'path'}, \%other_data );		
				$self->{logger}->add_info($self->{message_id},
				    'PE_46',"acctnum $self->{fields}->{'order'}->{'acctnum'}");
				$self->{logger}->add_info($self->{message_id},
				    'PE_36',"$self->{fields}->{'order'}->{'ibexordernumber'}/$self->{fields}->{'order'}->{'HISordernumber'}");
				if ($self->{trace}->{trace_on}) {
					$self->{trace}->{add}->( 'PIE_ERROR_INVALID_PATIENT',
					   "\t"."self->{fields}->{'order'}->{'acctnum'}: ".$self->{fields}->{'order'}->{'acctnum'},
					   'PIE_ERROR_INVALID_PATIENT',"\t".'$self->{siteconf}->{name}: '.$self->{siteconf}->{'name'} );
				}
				return;
			}
		}		  
		$self->{fields}->{'order'}->{'ibexordernumber'} =~ s/^IBEX0*//g;
		
		my $sqlvalues = ();
		my $sql = "SELECT ibex, losecs, face, department FROM $ordtable ".
		          "WHERE order_number = ? ".
		          "AND site = ?";
        
		push (@{$sqlvalues},$self->{fields}->{'order'}->{'ibexordernumber'});
		push (@{$sqlvalues},$self->{msh_site});
		
		if ($ibx =~ /\S/) {
			$sql .= " AND ibex = ?";
			push (@{$sqlvalues},$ibx);
		}		
		
		eval {$results  = $self->{'db'}->select_rows( $sql,$sqlvalues);};	
				
   	if ( $@ ) { 
    	print STDERR (caller())[3]." - $@\r\n"; 
    }		

		$ibx = $results->[0]->{'ibex'};
		$los = $results->[0]->{'losecs'};
	}

	$face = $results->[0]->{'face'};	
	$self->{obr_dept} = $results->[0]->{'department'};
	
	unless($pat){
		$pat = $self->pat_lookup('ibex', $ibx);		
	}
	my %other_data = (
    		'patient_fname'   => $pat->[0]->{'fname'},
    		'patient_lname'   => $pat->[0]->{'lname'},
    		'patient_medrec'  => $pat->[0]->{'medrec'},
    		'patient_acctnum' => $pat->[0]->{'acctnum'},
	);
	$self->{logger}->update_hl7($self->{message_id}, $heap->{'path'}, \%other_data );


	$self->{pid_acctnum} = $pat->[0]->{'acctnum'};

	$self->{trace}->{add}->('VAR $ibx: '.$ibx,
			    	'VAR $lname: '.$pat->[0]->{'lname'},
			    	'VAR $fname: '.$pat->[0]->{'fname'},
			    	'VAR $acctnum: '.$pat->[0]->{'acctnum'},
			    	'VAR $ibx: '.$ibx,
			    	'VAR $los: '.$los,
			    	'HASH VAR $self->{fields}->{order}->{ibexordernumber}: '.$self->{fields}->{order}->{ibexordernumber},
			    	'HASH VAR $self->{fields}->{order}->{HISordernumber}: '.$self->{fields}->{order}->{HISordernumber}
	) if ($self->{trace}->{trace_on});

	if ( $ibx gt ' ' && $los gt ' ' ) {
		## UPDATE ORDER
		##
		
		my $sql = "UPDATE $ordtable SET unit = ? ".
		          "WHERE ibex = ? AND losecs = ? AND site = ?";
		my $sqlvalues = [$self->{fields}->{'order'}->{'HISordernumber'},$ibx,$los,$self->{msh_site}];
		
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
	
    if ( $@ ) { 
    	print STDERR (caller())[3]." - $@\r\n"; 
    }

		if ( $self->{options}->{'meditecherror'}->{'val'} eq 'Y' ) {
			my $sql = "UPDATE $ordtable SET error = ? ".
			          "WHERE ibex = ? AND losecs = ? AND site = ?";
			
			my $sqlvalues = [$self->{fields}->{'order'}->{'errormessage'},$ibx,$los,$self->{msh_site}];	
		
			eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
      if ( $@ ) { 
    		print STDERR (caller())[3]." - $@\r\n"; 
      }			
			# set flag color to orange for errors
			if ($self->{fields}->{'order'}->{'errormessage'} =~ /\S/) {
			  $self->pat_update(ORDER_ERROR,$face);
			}
		}

		$self->{logger}->add_info($self->{message_id},
					  'PM_19',
					  "$self->{fields}->{'order'}->{'ibexordernumber'}/$self->{fields}->{'order'}->{'HISordernumber'}"
		);

		$self->{trace}->{add}->('PIE_ORDER_UPDATE_SUCCEEDED') if ($self->{trace}->{trace_on});
		
		if ( $self->{options}->{'updateblue'}->{'val'} eq 'Y' ) {	
			## set statustype and obr_inv_no so order update works
			##
			$self->{stattype} = ORDER_UPDATE; 
			$self->{stats}->{$self->{stattype}} = ORDER_SENT;	
			$self->{obr_inv_no} = 	$self->{fields}->{'order'}->{'HISordernumber'};
			my ($los,$trxface) = $self->update_order($ibx);
			$self->pat_update(ORDER_SENT,$trxface);
		}		
	} else {
		$self->{logger}->add_info($self->{message_id},
					  'PE_45',
					  "$self->{fields}->{'order'}->{'ibexordernumber'}/$self->{fields}->{'order'}->{'HISordernumber'}"
		);

		$self->{trace}->{add}->('PIE_ERROR_ORDER_UPDATE_FAILED',
				   	"\t".'REASON',   
				   	"\t\t".'VAR $ibx: '.$ibx,   
				   	"\t\t".'VAR $los: '.$los   
		) if ($self->{trace}->{trace_on});
	}
	  
	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

sub pat_lookup{
	my $self = shift;
	my $lookupfld = shift;
	my $lookupval = shift;
	my $results;
	
	my $sql = 	"SELECT ibex, fname, lname, acctnum, medrec FROM hst WHERE $lookupfld = ? AND site = ?";
	my $sqlvalues = [$lookupval,$self->{msh_site}];
		
	eval {$results  = $self->{'db'}->select_rows( $sql,$sqlvalues);};		
  if ( $@ ) { 
    print STDERR (caller())[3]." - $@\r\n"; 
  }	

	unless ($results->[0]->{'ibex'}) {
		$sql = 	"SELECT ibex, fname, lname, acctnum, medrec FROM pat WHERE $lookupfld = ? AND site = ?";
		$sqlvalues = [$lookupval,$self->{msh_site}];
		
		eval {$results  = $self->{'db'}->select_rows( $sql,$sqlvalues);};		
    if ( $@ ) { 
    	print STDERR (caller())[3]." - $@\r\n"; 
    }
	}
	return $results;
}

1;
