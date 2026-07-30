package results_core;

use lib41;
use lib56;
use corelib;
use TPED::DB;
use IBEX::DB;
use IBEX::Results::ProcessResultsFiles;
use libcore01;
use resultlibs;
use base qw(PIE::RESULTLIBS PIE::CORELIBS);

sub new {
	my $class = shift;
	my $paths = shift;
	my $self  = {};
	bless( $self, $class );

	require $paths->{ 'local_root' } . "root\\" . 'lib02.ibx';
	require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';

	return $self;
}

sub process_message {
	my $self = shift;
	my $heap = shift;

	$self->{__PACKAGE__} = __PACKAGE__;

	## SET GLOBALS FOR OBJECT USED IN MODULE AND LIBCORE
	##

	$self->{db}         = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{ibexdb}     = IBEX::DB->allocate();
	$self->{root}       = $heap->{'paths'}->{'root'};
	$self->{trace}      = $heap->{msgtrace};
	$self->{fields}     = $heap->{message}->{mapped};
	$self->{logger}     = $heap->{logger};
	$self->{options}    = $heap->{options};
	$self->{msh_site}   = $heap->{'msh_site'};
	$self->{message_id} = $heap->{'message id'};
	$self->{'result_fields'} = $heap->{'configresults'}->{'OBR'};
	$self->{site_match} = 'N';
	$self->{systime}    = corelib::timestamp_no_secs();

	## LOCAL GLOABALS
	##
	$self->{lns}		= [split( /\x0D\s*/, $heap->{'message'}->{'raw'} )];
	$self->{delim}          = $heap->{'message'}->{'delimiters'}->{'field'};
	$self->{subdelim}       = $heap->{'message'}->{'delimiters'}->{'component'};
	$self->{pid_medrec}     = $self->{fields}->{'result'}->{'medrec'};
	$self->{pid_acctnum}    = $self->{fields}->{'result'}->{'account number'};

	$self->{delim1}     	= '\\' . $self->{delim};
	$self->{subdelim1}  	= '\\' . $self->{subdelim};
	$self->{ord27flag}      = 'G';
	$self->{repetition}     = $heap->{'message'}->{'delimiters'}->{'repetition'};
	$self->{repetition1}    = '\\'.$heap->{'message'}->{'delimiters'}->{'repetition'};
	$self->{resultsegment}  = 'OBR';
	$self->{testsegment}    = 'OBX';
	$self->{testnamefld}    = 3;
	$self->{testnamesubfld} = 1;
	$self->{commentsegment} = 'NTE';
	$self->{commentfld}     = 3;
	$self->{commentsubfld}  = 0;


	#$self->{comment_value_types} = {'TX' => 1};

	$self->{flags}          = {};
	$self->{labrads}        = {};

	## USED IN LIBCORE01
	$self->{obr_dept}       = '';
	$self->{obr_test}       = '';
	$self->{stattype}       = '';
	$self->{msh_source}     = '';
	$self->{obr_inv_no}     = '';
	$self->{obxcommentflag} = '';

	my %other_data = (
		'patient_fname'   => $self->{fields}->{'result'}->{'firstname'},
		'patient_lname'   => $self->{fields}->{'result'}->{'lastname'},
		'patient_medrec'  => $self->{fields}->{'result'}->{'medrec'},
		'patient_acctnum' => $self->{fields}->{'result'}->{'account number'},
		'message_type'    => $self->{fields}->{'result'}->{'message type'},
		'message_event'   => $self->{fields}->{'message'}->{'event'},
	);

	$self->{logger}->update_hl7($self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options();

	my $error;

	## REQUIRED FIELDS
	## this may be redundant, validate can check this
	##
	if ( $self->{fields}->{'result'}->{'account number'} le ' ' ) {
		$self->{logger}->add_info($self->{message_id},'PE_40');
		$self->{logger}->add_info($self->{message_id},'PE_36');
		if ($self->{trace}->{trace_on} ) {
			$self->{trace}->{add}->('PIE_ERROR_NO_ACCOUNT_NUM',
						'PIE_ERROR_MESSAGE_NOT_PROCESSED',
						"\t".'HASH VAR: $self->{fields}->{result}->{account number}: '.
						$self->{fields}->{'result'}->{'account number'}
			);

			$self->{trace}->((caller(0))[1..3]);
		}
	}

	if ( $self->{site_match} eq 'N' ) {
		$self->{logger}->add_info($self->{message_id},'PE_31',
					  $self->{fields}->{'result'}->{'facility'} );
		$self->{logger}->add_info($self->{message_id},'PE_20',
					  $self->{siteconf}->{'name'} );
		if ($self->{trace}->{trace_on} ) {
			$self->{trace}->{add}->('PIE_ERROR_INVALID_SITE',
						'PIE_ERROR_DEFAULT_SITE: '.$self->{siteconf}->{'name'}
			);
		}
	}

	$self->{trace}->{add}->('VAR $self->{pid_acctnum}: '.$self->{pid_acctnum},
				'VAR $self->{pid_medrec}: '.$self->{pid_medrec}
	) if ($self->{trace}->{trace_on});

	# verify and or create directory structure for account numbers containing single forward slash
	if ( $self->{fields}->{'result'}->{'account number'} =~ /\// ) {
		unless( $self->create_acctnum_sub_directories( $self->{fields}->{'result'}->{'account number'}, $self->{'root'}, $self->{'msh_site'} ) ) {
			$self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', sprintf ( SUBDIR_CREATE_ERROR(), $self->{fields}->{'patient'}->{'account number'} ) );
			if ($self->{trace}->{trace_on} ) {
				$self->{trace}->{add}->('SUB DIRECTORIES NOT CREATED',
						"\t".'HASH VAR: $self->{fields}->{result}->{account number}: '.
						$self->{fields}->{'result'}->{'account number'}
				);
				$self->{trace}->((caller(0))[1..3]);
			}
		}
	}

	## UPDATING HISTORY "HST TABLE" RESULT FOR ARCHIVE PATIENTS ##

	my ($ibex1, $ibex2, $results );
	my $sql;
	my $sqlvalues = ();

	$sql = "SELECT ibex FROM hst ".
	       "WHERE acctnum = ? AND site = ?";
	$sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];
	eval {$ibex1 = $self->{'db'}->select_rows($sql,$sqlvalues)->[0]->{ibex};};
	$error .= $@."\r\n" if ($@);

	if ($ibex1) {
		$sqlvalues = ();
		$sql = "UPDATE hst SET hstresult = ? ".
	         "WHERE ibex = ? AND site = ?";
		$sqlvalues = ['Y',$ibex1,$self->{msh_site}];

		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
		$error .= $@."\r\n" if ($@);
	} else {
		##
		## if patient's new result flag was abnormal
		## we don't change it to normal
		##
		my $sql;
		my $sqlvalues = ();

		$sql = "SELECT ord27, ibex FROM pat ".
	         "WHERE acctnum = ? AND site = ?";
		$sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];
		eval { $results = $self->{'db'}->select_rows($sql,$sqlvalues);};
		$error .= $@."\r\n" if ($@);

		$ibex2 = $results->[0]->{'ibex'};
		## 'C'ritical > Abno'R'mal > anything else
		if ($results->[0]->{'ord27'} eq 'C' || ($results->[0]->{'ord27'} eq 'R' && $self->{'ord27flag'} ne 'C')) {
			$self->{'ord27flag'} = $results->[0]->{'ord27'};
		}
	}

	$self->{trace}->{add}->( 'VAR $ibex1: '.$ibex1,
			'VAR $ibex2: '.$ibex2,
			'VAR $self->{ord27flag}: '.$self->{ord27flag}
	) if ($self->{trace}->{trace_on});

	my $ibx = $ibex2 || $ibex1;
	$self->{ibex} = $ibx;
	$self->{trace}->{add}->('VAR $ibx: '.$self->{ibex}) if ($self->{trace}->{trace_on});
	## IS THERE A NEED TO PULSEMAIL ? ##
	$self->mail_results() if ( $self->{options}->{'pulsemail'}->{'val'} eq 'Y' );

	foreach my $result ( @{ $self->{fields}->{'results'} } ) {
		$self->{msh_source} = $result->{'source'};
		$self->{obr_dept}   = $result->{'department'};
		$self->{obr_code}   = $result->{'code'};
		$self->{obr_test}   = $result->{'name'};
		$self->{obr_inv_no} = $result->{'order number'};
		$self->{stattype}   = $result->{'status'};

		#################################
		## PAT/HST INDICATOR UPDATE    ##
		## FIND VALUE FOR STATUS CODES ##
		#################################

		## Note: in earlier version $self->{obxcommentflag} was commented out
		##

		#if (   $self->{obxcommentflag} eq 'Y'
		#	&& $self->{msh_source} eq $self->{options}->{'LABORATORY'}->{'val'} ) {
		#		$self->{msh_source} = $self->{options}->{'MICROBIOLOGY'}->{'val'};
		#}

		##
		## IF PATIENT IS NOT IN ARCHIVE,
		## WE DO PAT ORD UPDATES
		##

		$self->pat_update(0) if ( $ibex2 gt ' ' );

		## ORDER UPDATE ##
		if ( $ibx gt ' ' ) {
			if ( (exists $self->{obr_inv_no} && $self->{obr_inv_no} gt ' ') &&
			     (  $self->{siteconf}->{'gotrad'} eq 'S' ||
				$self->{siteconf}->{'gotord'} eq 'S' ||
				$self->{siteconf}->{'inboundorders'} eq 'Y' ) ) {
					my ($ert,undef) = $self->update_order( $ibx );
			}
		} else {
			$self->{logger}->add_info($self->{message_id},'PE_46');
			$self->{trace}->{add}->('PIE_ERROR_PATIENT_NOT_FOUND',"\t".'VAR $ibx: '.$ibx) if ($self->{trace}->{trace_on});
		  }
	}

	## WRITE MESSAGE TO RESULT FILE
	my ($config, $chartlns, $line_counter) = $self->print_result($heap);
	if (ref($chartlns) eq "ARRAY") {
		## PROCESS RESULTS INTO THE DATABASE
		unless ( IBEX::Results::ProcessResultsFiles::load_results_to_db($ibx, $self->{'pid_acctnum'}, ($ibex1 ? 'hst' : 'pat'), $self->{'msh_site'}) ) {
		  $self->{ 'logger' }->add_info( $self->{message_id}, 'PE_111', "Results were not added to database" );
		  if ($self->{trace}->{trace_on} ) {
		    $self->{trace}->{add}->('IBEX::Results::ProcessResultsFiles::load_results_to_db() FAILED, RESULTS NOT ADDED TO DATABASE');
		    $self->{trace}->{write}->((caller(0))[1..3]);
		  }
		}
		## PRINT RESULTS DIRECTLY TO CHART
		$self->autoprint($config, $chartlns, $line_counter) if ( $self->{options}->{'autoprint'}->{'val'} ne 'N' );
	} else {
		$self->{logger}->add_info($self->{message_id},'PE_111',"Results were not processed");
		if ($self->{trace}->{trace_on} ) {
			$self->{trace}->{add}->('CONFIGRESULTS/ORD HAD AN ERROR - NEED TO RESTART THE INSTANCE');
			$self->{trace}->{write}->((caller(0))[1..3]);
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	print STDERR (caller(0))[3]." - $error" if $error;
}

sub mail_results {
	my $self    = shift;
	my $error   = '';
	my $results = [];
	my $sql;
	my $sqlvalues = ();

	$sql = "SELECT primarynurse, resident, doctor, medrec, lname, fname, mname, acctnum ".
	          "FROM pat ".
	          "WHERE acctnum = ? AND site = ?";
	$sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
	$error .= $@."\r\n" if ($@);

	if ( $results->[0]->{'medrec'} eq '' ) {
		$sqlvalues = ();
		$sql = "SELECT primarynurse, resident, doctor, medrec, lname, fname, mname, acctnum ".
	          "FROM hst ".
	          "WHERE acctnum = ? AND site = ?";
		$sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];

		eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
		$error .= $@."\r\n" if ($@);
	}

	my $pat        = $results->[0];
	my $user       = '0';
	my $site       = $self->{msh_site};
	my $mailroot   = $self->{siteconf}->{'mailroot'};
	my $smtpserver = $self->{siteconf}->{'smtpserver'};
	my $smtpport   = $self->{siteconf}->{'smtpport'};

	my $mail_object = IBEX::MAIL::INTERNAL->new({db  => $self->{ibexdb},
						   site  => $site,
						mailroot => $mailroot}
	);

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->(
			"VAR USER: $user",
			"VAR SITE: $self->{msh_site}",
			"VAR MAILROOT: $mailroot",
			"VAR SMTPPORT: $smtpport",
			"VAR SMTPSERVER: $smtpserver");
	};

	if ( $pat->{'lname'} ne '' ) {
		my $subject = 'RESULTS';
		my $rtext = 'Result for ' . $pat->{'fname'} . ' ' . $pat->{'lname'} . ' has returned';
		$self->{trace}->{add}->("VAR RTEXT: $rtext") if ($self->{trace}->{trace_on});

		my %message = (
		   	    recipient  => '',
	       		returnreceipt  => 'n',
	        	      subject  => $subject,
	        	      message  => $rtext,
			    othersite  => '',
	        	       sender  => $user
		);

		for my $recip (qw(doctor resident primarynurse)) {
			my $results;
			$message{recipient} = $pat->{$recip};
	    		$self->{trace}->{add}->('PIE_MESSAGE_'.uc($recip).'_PULSEMAIL sent: '.$pat->{$recip}) if ($self->{trace}->{trace_on});

			eval {
				$results = $mail_object->sendmsg(%message);
				if (! $results && $recip =~ /^primarynurse/ ) {
					$recip =~ s/primarynurse/nurse/g;
				}
			};

			if ( ! $results || $@ ) {
				$self->{logger}->add_info($self->{message_id},'PE_87', uc($recip).' '.$mail_object->geterrors());
				$self->{trace}->{add}->('PIE_ERROR_'.uc($recip).'_PULSEMAIL_FAILED: '.$mail_object->geterrors()) if ($self->{trace}->{trace_on});
			}
		}
	}
	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on} );
	print STDERR (caller(0))[3]." - $error" if $error;
}

1;
