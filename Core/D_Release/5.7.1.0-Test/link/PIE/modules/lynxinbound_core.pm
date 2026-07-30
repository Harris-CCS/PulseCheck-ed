package lynxinbound_core;

use lib41;
use Config;
use corelib;
use liblynx;
use TPED::DB;
use libcore01;
use Time::Local;
use base qw(PIE::CORELIBS PIE::LIBLYNX);

sub new {
  my $class = shift;
  my $paths = shift;
  my $self  = {};
  bless( $self, $class );

  require $paths->{ 'local_root' } . "root\\" . 'lib02.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib05.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib34.ibx';

  return $self;

}

sub process_message {
	my $self = shift;
	my $heap = shift;

	$self->{__PACKAGE__} = __PACKAGE__;

	## SET GLOBALS FOR OBJECT USED IN MODULE AND LIBCORE
	##
	$self->{'db'}       = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{root}       = $heap->{'paths'}->{'root'};
	$self->{trace}      = $heap->{msgtrace};
	$self->{fields}     = $heap->{message}->{mapped};
	$self->{logger}     = $heap->{logger};
	$self->{options}    = $heap->{options};
	$self->{'msh_site'} = $heap->{'msh_site'};
	$self->{message_id} = $heap->{'message id'};

	$self->{site_match} = 'N';
	$self->{systime}    = corelib::timestamp_no_secs();
	$self->{ackdate}    = corelib::timestamp();

	## LOCAL GLOBALS
	##
	$self->{pid_medrec}  = $self->{fields}->{'billing'}->{'medrec'};
	$self->{pid_acctnum} = $self->{fields}->{'billing'}->{'account number'};
	$self->{status}  = $self->{fields}->{'billing'}->{'status'};
	$self->{statusdate}  = $self->{fields}->{'billing'}->{'statusdate'};
	$self->{type}  = $self->{fields}->{'billing'}->{'type'};
	$self->{comment}  = $self->{fields}->{'billing'}->{'comment'};
	$self->{source}  = $self->{fields}->{'billing'}->{'source'};
	$self->{patname} = $self->{fields}->{'billing'}->{'firstname'} . ' ' . $self->{fields}->{'billing'}->{'lastname'};
	my %other_data  = (
		'patient_fname'   => $self->{fields}->{'billing'}->{'firstname'},
		'patient_lname'   => $self->{fields}->{'billing'}->{'lastname'},
		'patient_medrec'  => $self->{fields}->{'billing'}->{'medrec'},
		'patient_acctnum' => $self->{fields}->{'billing'}->{'account number'},
		'message_type'    => $self->{fields}->{'billing'}->{'message type'},
		'message_event'   => $self->{fields}->{'event'}->{'type'},
	);

	$self->{logger}->update_hl7( $self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options();

	if ( $self->{fields}->{'billing'}->{'account number'} le ' ' ) {
		$self->{logger}->add_info($self->{message_id},'PE_40');
		$self->{logger}->add_info($self->{message_id},'PE_36');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_NO_ACCOUNT_NUM',
					   	'PIE_ERROR_MESSAGE_NOT_PROCESSED'
			);

			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return;
	}

	if ( $self->{site_match} eq 'N' ) {
		$self->{logger}->add_info($self->{message_id},
					  'PE_31',
					  $self->{fields}->{'message'}->{'facility'}
		);

		$self->{logger}->add_info($self->{message_id},
					  'PE_20',
					  $self->{siteconf}->{'name'}
		);

		$self->{trace}->{add}->( 'PIE_ERROR_INVALID_SITE: '.$self->{fields}->{'message'}->{'facility'},
					 'PIE_ERROR_DEFAULT_SITE: '.$self->{siteconf}->{'name'}
		) if $self->{trace}->{trace_on};
	}

	## UPDATING HST RESULT FOR ARCHIVE PATIENTS ##

	$self->{trace}->{add}->("\t".'VAR $self->{pid_acctnum}: '.$self->{pid_acctnum},
				"\t".'VAR $self->{msh_site}: '.$self->{msh_site}
	) if ($self->{trace}->{trace_on});

	my $ibex1;

	eval {
		$ibex1 = $self->{'db'}->exec_sql(
			"SELECT ibex ".
			"FROM hst ".
			"WHERE acctnum = '$self->{pid_acctnum}' ".
			"AND site = $self->{msh_site}")->[0]->{ibex};
		$ibex1 = $self->{'db'}->exec_sql(
			"SELECT ibex ".
			"FROM pat ".
			"WHERE acctnum = '$self->{pid_acctnum}' ".
			"AND site = $self->{msh_site}")->[0]->{ibex} unless ($ibex1);
	};
	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
	}

	$self->{trace}->{add}->("\t".'VAR $ibex: '.$ibex1) if ($self->{trace}->{trace_on});
	$self->{ibex} = $ibex1;
	
	if ( $ibex1 gt ' ' ) {
		my $bilibex;
		my $results = [];
		my $statuscode = $self->{status};
		$self->{status} = $self->{statusdesc}->{ $self->{status} } || $self->{status};
		if($self->{statusdate} =~ /\D/ || length($self->{statusdate}) < 12)
		{
			 $self->{statusdate} = $self->{ackdate}; 
		}	
		my $sql = "SELECT ibex FROM bilstatus WHERE ibex='$ibex1' AND site=$self->{msh_site} AND type='$self->{type}'"; 
		$self->{trace}->{add}->($sql) if ($self->{trace}->{trace_on});
		eval {$bilibex = $self->{'db'}->exec_sql( $sql )->[0]->{ibex};};
		if ($@) {
			print STDERR (caller(0))[3]." - $@\r\n";
		}

		if($bilibex gt ' '){
			my $sql = "UPDATE bilstatus SET status='$self->{status}',statusdate='$self->{statusdate}',comment='$self->{comment}',type='$self->{type}' WHERE ibex='$bilibex' AND site=$self->{msh_site} AND type='$self->{type}'";	
	    		if ( $sql gt ' ' ) {
	    			eval {$results = $self->{'db'}->exec_sql( $sql );};
				if ($@) {
					print STDERR (caller(0))[3]." - $@\r\n";
				}
			}

	    		$self->{trace}->{add}->($sql) if ($self->{trace}->{trace_on});
	    		if ( $self->{'db'}->Error() ) {
	    			$self->{logger}->add_info($self->{message_id},'PE_81',$self->{patname},$self->{status},$self->{pid_acctnum},$self->{pid_medrec},$self->{type});
				$self->{trace}->{add}->('PIE_ERROR_UPDATING_BILLING_STATUS') if ($self->{trace}->{trace_on});
			}else{
				$self->{logger}->add_info($self->{message_id},'PM_41',$self->{patname}.' '.$self->{status}.' '.$self->{type}.' '.$self->{statusdate});
				if ($self->{options}->{'pulsemail'}->{'val'} eq 'Y')
				{	
					$self->mail_status() ;	
				}
			}	
	    		if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->(
						'VAR $bilibex: '.$bilibex,
						'VAR $dber: '.$self->{'db'}->Error(),
						'VAR msh_site: '.$self->{msh_site},
						'VAR comment: '.$self->{comment},
						'VAR type: '.$self->{type},
						'VAR statusdate: '.$self->{statusdate},
						'VAR status: '.$self->{status}
				);
				$self->{trace}->{write}->((caller(0))[1..3]);
			}
		}else{
			## FOR DEMO PURPOSES ONLY - INSERT
			##
			my $sql = "INSERT INTO bilstatus 
				(ibex,site,status,type,comment,statusdate) 
				VALUES 
			('$ibex1',$self->{msh_site},'$self->{status}','$self->{type}','$self->{comment}','$self->{statusdate}')";
			$self->{trace}->{add}->($sql) if ($self->{trace}->{trace_on});
			if ( $sql gt ' ' ) {
				eval {$results = $self->{'db'}->exec_sql( $sql );};
				if ($@) {
					print STDERR (caller(0))[3]." - $@\r\n";
				}
			}
	    	if ( $self->{'db'}->Error() ) {
	    		$self->{logger}->add_info($self->{message_id},'PE_82',$self->{patname},$self->{status},$self->{pid_acctnum},$self->{pid_medrec},$self->{type});
				$self->{trace}->{add}->('PIE_ERROR_INSERTING_BILLING_STATUS') if ($self->{trace}->{trace_on});
			}else{
				$self->{logger}->add_info($self->{message_id},'PM_42',$self->{patname}.' '.$self->{status}.' '.$self->{type}.' '.$self->{statusdate});
				if ($self->{options}->{'pulsemail'}->{'val'} eq 'Y')
				{	
					$self->mail_status() ;	
				}
			}		
			####################################################
			#$self->{logger}->add_info($self->{message_id},'PE_83');
			#$self->{trace}->{add}->('PIE_ERROR_BILLING_STATUS_NOT_FOUND') if ($self->{trace}->{trace_on});	
		}			
	} else {
		$self->{logger}->add_info($self->{message_id},'PE_46');
		$self->{trace}->{add}->('PIE_ERROR_PATIENT_NOT_FOUND') if ($self->{trace}->{trace_on});
	}


	$self->{trace}->{add}->('VAR $ROOT: '.$self->{root},
				'VAR $self->{status}: '.$self->{status},
				'VAR $self->{pid_acctnum}: '.$self->{pid_acctnum},
				'VAR $self->{pid_medrec}: '.$self->{pid_medrec},
				'VAR $ibex1: '.$ibex1
	) if ($self->{trace}->{trace_on} );
	

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
}

1;
