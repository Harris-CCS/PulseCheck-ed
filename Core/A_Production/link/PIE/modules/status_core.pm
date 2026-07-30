package status_core;

use strict;
use lib41;
use Config;
use corelib;
use TPED::DB;
use libcore01;
use Time::Local;
use IBEX::Results::ProcessResultsFiles;
use IBEX::DrugDB;
use IBEX::Org;
use IBEX::Formulary;
use base qw(PIE::CORELIBS);

use IBEX::Permission;
use constant MEDICATION_SVC => IBEX::Permission::MEDICATION_SVC;
use constant TRUE => 1;
use constant FALSE => 0;

sub new {
  my $class = shift;
  my $paths = shift;
  my $self  = {};
  bless( $self, $class );

  require $paths->{ 'local_root' } . "root\\" . 'lib02.ibx';	
  require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib39.ibx'; 
  require $paths->{ 'local_root' } . "root\\" . 'lib34.ibx';

  return $self;
}

sub process_message {
	my $self = shift;
	my $heap = shift;

	$self->{__PACKAGE__} = __PACKAGE__;

	## SET GLOBALS FOR OBJECT USED IN MODULE AND LIBCORE ##

	$self->{db}         = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{ibexdb}     = IBEX::DB->allocate();		
	$self->{root}       = $heap->{'paths'}->{'root'};
	$self->{trace}      = $heap->{msgtrace};
	$self->{fields}     = $heap->{message}->{mapped};
	$self->{logger}     = $heap->{logger};
	$self->{options}    = $heap->{options};
	$self->{'msh_site'} = $heap->{'msh_site'};
	$self->{message_id} = $heap->{'message id'};

	$self->{site_match} = 'N';
	$self->{systime}    = corelib::timestamp_no_secs();

	## LOCAL GLOBALS ##
	##
	$self->{stats}         = {};
	$self->{orderr}        =  0;
	$self->{medstats}      = {};
	$self->{statusdesc}    = {};
	$self->{medstatusdesc} = {};

	$self->{lns}         = [split( /\x0D\s*/, $heap->{'message'}->{'raw'} )];
	$self->{delim}       = $heap->{'message'}->{'delimiters'}->{'field'};
	$self->{experl}      = $Config{'perlpath'};
	$self->{subdelim}    = $heap->{'message'}->{'delimiters'}->{'component'};
	$self->{delim1}      = '\\' . $self->{delim};
	$self->{subdelim1}   = '\\' . $self->{subdelim};
	$self->{pid_medrec}  = $self->{fields}->{'result'}->{'medrec'};
	$self->{pid_acctnum} = $self->{fields}->{'result'}->{'account number'};

	my %other_data  = (
		'patient_fname'   => $self->{fields}->{'result'}->{'firstname'},
		'patient_lname'   => $self->{fields}->{'result'}->{'lastname'},
		'patient_medrec'  => $self->{fields}->{'result'}->{'medrec'},
		'patient_acctnum' => $self->{fields}->{'result'}->{'account number'},
		'message_type'    => $self->{fields}->{'result'}->{'message type'},
		'message_event'   => $self->{fields}->{'message'}->{'event'}
	);
	
	$self->{logger}->update_hl7( $self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options();

	if ( $self->{fields}->{'result'}->{'account number'} le ' ' ) {
		$self->{logger}->add_info($self->{message_id},'PE_40');
		$self->{logger}->add_info($self->{message_id},'PE_36');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_NO_ACCOUNT_NUM',
					   	'PIE_ERROR_MESSAGE_NOT_PROCESSED');

			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return;
	}
	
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
	
	if ( $self->{site_match} eq 'N' ) {
		$self->{logger}->add_info($self->{message_id},
					  'PE_31',
					  $self->{fields}->{'result'}->{'facility'}
		);

		$self->{logger}->add_info($self->{message_id},
					  'PE_20',
					  $self->{siteconf}->{'name'}
		);

		$self->{trace}->{add}->( 'PIE_ERROR_INVALID_SITE: '.$self->{fields}->{'result'}->{'facility'},
					 'PIE_ERROR_DEFAULT_SITE: '.$self->{siteconf}->{'name'}
		) if $self->{trace}->{trace_on};
	}

## UPDATING HST RESULT FOR ARCHIVE PATIENTS ##

	my $results;
	$self->{trace}->{add}->("\t".'VAR $self->{pid_acctnum}: '.$self->{pid_acctnum},
				"\t".'VAR $self->{msh_site}: '.$self->{msh_site}
	) if ($self->{trace}->{trace_on});

  my ( $ibex1, $ibex2, $sql);
	my $sqlvalues = ();  
	
  $sql = "SELECT ibex FROM hst ".
	       "WHERE acctnum = ? AND site = ?";
	$sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];
	eval {$ibex1 = $self->{'db'}->select_rows($sql,$sqlvalues)->[0]->{ibex};};	
	if ( $@ ) { 
		print STDERR (caller())[3]." - $@\r\n"; 
	}	
  
  unless ($ibex1) {
  	$sql = "SELECT ibex FROM pat ".
  	       "WHERE acctnum = ? AND site = ?";
  	$sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];
  	eval {$ibex2 = $self->{'db'}->select_rows($sql,$sqlvalues)->[0]->{ibex};};
    if ( $@ ) { 
    	print STDERR (caller())[3]." - $@\r\n"; 
    }	
  };
	
	foreach my $result ( @{ $self->{fields}->{'results'} } ) {
		$self->{msh_source}	   = $result->{'source'};
		$self->{obr_dept}	   = $result->{'department'};
		$self->{obr_code}	   = $result->{'code'};
		$self->{obr_test}	   = $result->{'name'};
		$self->{obr_inv_no}	   = $result->{'order number'};
		$self->{obr_inv_date}	   = $result->{'order date'};
		$self->{obr_dr_hospid}	   = $result->{'ordering provider ID'};
		$self->{obr_dr_first}	   = $result->{'ordering provider fname'};
		$self->{obr_dr_last}	   = $result->{'ordering provider lname'};
		$self->{orc_usr_hospid}	   = $result->{'entry user ID'};
		$self->{orc_usr_first}	   = $result->{'entry user fname'};
		$self->{orc_usr_last}	   = $result->{'entry user lname'};
		$self->{obr_result_status} = $result->{'status description'};
		$self->{orc_cancelreason}  = $result->{'cancelreason'};
	
	## FIND VALUE FOR STATUS CODES ##
		$self->{stattype} = $result->{'status'};

	## ORDER UPDATE ##
		my $ibx = $ibex2 || $ibex1;

		$self->{trace}->{add}->("\t".'VAR $ibx: '.$ibx) if ($self->{trace}->{trace_on});
		
		if ( $ibx gt ' ' ) {
			my ($docnum, $entrynum, $doc_grid, $entry_grid);			
			if ($self->{obr_dr_hospid}) {
        $sqlvalues = ();
				$sql = "SELECT num,grid ".
				       "FROM drs ".
				       "WHERE hospid = ? AND site = ? AND type = ?";
				$sqlvalues = [$self->{obr_dr_hospid},$self->{msh_site},'D'];
				eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
				if ( $@ ) { 
					print STDERR (caller())[3]." - $@\r\n"; 
				}				
				# Get Results
				if (@{ $results }) {
					$docnum = $results->[0]->{num};
					$doc_grid = $results->[0]->{grid};
				}
			};
		
			# docnum is only needed for NEW medication or result orders
			my $stattype = $self->{medstatusdesc}->{$self->{stattype}} ? 
			               $self->{medstatusdesc}->{$self->{stattype}} :
			               $self->{statusdesc}->{$self->{stattype}};
           
			if (! $docnum and $stattype =~ /new/i ) {
				$self->{orderr} = 1;

				my $logentry =	"$self->{obr_dr_first} $self->{obr_dr_last} ".
						"($self->{obr_dr_hospid})";

				$self->{logger}->add_info($self->{message_id},"PE_22",$logentry);
				$self->{trace}->{add}->($logentry) if $self->{trace}->{trace_on};
			}
			
			# On NEW medication orders, check doctor's permissions and verify
			# he/she has the correct priviledge to write a 'Medication Services'
			if ($stattype =~ /new/i && length($doc_grid) > 0) {
			  my $permissions = new IBEX::Permission($doc_grid);
			  if (! $permissions->is_write(MEDICATION_SVC)) {
			    $self->{orderr} = 1;
			    
			    my $log_entry= sprintf("%s %s (%s) does not have write permissions for 'Medication Services'.",
						   $self->{obr_dr_first},
						   $self->{obr_dr_last},
						   $self->{obr_dr_hospid});
			    $self->{logger}->add_info($self->{message_id},'PE_5',$log_entry);
			  }
			}
      
			if ($self->{orc_usr_hospid}) {
        $sqlvalues = ();
				$sql = "SELECT num,grid ".
				       "FROM drs ".
				       "WHERE hospid = ? AND site = ?";
				$sqlvalues = [$self->{orc_usr_hospid},$self->{msh_site}];
				eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
				if ( $@ ) { 
					print STDERR (caller())[3]." - $@\r\n"; 
				}	
				# Get Results
				if (@{ $results }) {
					 $entrynum   = $results->[0]->{num};
					 $entry_grid = $results->[0]->{grid};
				}
			};
		

	    # entrynum is used with medication order UPDATE orders and non-med NEW orders
			if (! $entrynum  
			    and $self->{msh_source} eq $self->{options}->{'PHARMACY'}->{'val'}
			    and $stattype ne 'new') {
				$self->{orderr} = 1;

				my $logentry =	"$self->{orc_usr_first} $self->{orc_usr_last} ".
						"($self->{orc_usr_hospid})";

				$self->{logger}->add_info($self->{message_id},"PE_26",$logentry);
				$self->{trace}->{add}->($logentry) if $self->{trace}->{trace_on};
			} elsif( ! $entrynum    
			         and $self->{msh_source} ne $self->{options}->{'PHARMACY'}->{'val'}
                     and $stattype =~ /new/i ) {
			         $self->{orderr} = 1;
					 $self->{trace}->{add}->("\t".'In user check 2 '.$ibx) if ($self->{trace}->{trace_on}); #cdh

				     my $logentry =	"$self->{orc_usr_first} $self->{orc_usr_last} ".
						"($self->{orc_usr_hospid})";

				     $self->{logger}->add_info($self->{message_id},"PE_26",$logentry);
				     $self->{trace}->{add}->($logentry) if $self->{trace}->{trace_on};
			} 
			
			# On UPDATE medication orders, check user's permissions and verify
			# he/she has the correct priviledge to write a 'Medication Services'
			if (($self->{msh_source} eq $self->{options}->{'PHARMACY'}->{'val'})
			    && ($stattype !~ /new/i) && (length($entry_grid) > 0)) {
			  my $permissions = new IBEX::Permission($entry_grid );
			  if (! $permissions->is_write(MEDICATION_SVC)) {
			    $self->{orderr} = 1;
			    
			    my $log_entry= sprintf("%s %s (%s) does not have write permissions for 'Medication Services'.",
						   $self->{orc_usr_first},
						   $self->{orc_usr_last},
						   $self->{orc_usr_hospid});
			    $self->{logger}->add_info($self->{message_id},'PE_16',$log_entry);
			  }
			}

			## INSERT/UPDATE MEDICATION ORDERS ##
			if ($self->{msh_source} eq $self->{options}->{'PHARMACY'}->{'val'} &&
			    $self->{siteconf}->{'gotmedint'} eq 'Y' ) {
				my $logentry =	"medication - $self->{msh_source}";
				$self->{logger}->add_info($self->{message_id},"PM_61",$logentry);			    	
				$self->{rxo_dose}   = $result->{'dose'};
				$self->{rxo_repeat} = $result->{'repeat'};
				$self->{rxo_units}  = $result->{'units'};		
				$self->{rxe_schedule}  = $result->{'schedule'};					
				$self->{rxo_text}   = $result->{'notes'};
				$self->{rxr_route}  = $result->{'route'};
				
				# Process order INSERT/UPDATE if no previous error has occured
				if ($self->{orderr} != 1) {
				  if ( $self->{medstatusdesc}->{$self->{stattype}} eq 'new' && $docnum ) {
				    $self->{orderr} = $self->insert_med_order( $ibx, $docnum );
				  }
				  elsif ( $self->{medstatusdesc}->{$self->{stattype}} ne 'new' && $entrynum ) {
				    $self->{orderr} = $self->update_med_order( $ibx, $entrynum );
				  }
				  ## MED RESULTS ARE NOT POSTED!!! ##
				  else {
				    $self->_mail_status(); # send a PulseMail
				    my $logentry =  
				        "$self->{obr_code} $self->{obr_test} ($self->{obr_inv_no})";
				        $self->{logger}->add_info($self->{message_id},"PE_36",$logentry);
				        $self->{trace}->{add}->($logentry) if $self->{trace}->{trace_on};
				    return;
				  }
				}
				
				## MED RESULTS ARE NOT POSTED!!! ##	
				if ($self->{orderr} ){
					$self->_mail_status(); # send a PulseMail
					my $logentry =  
						"$self->{obr_code} $self->{obr_test} ($self->{obr_inv_no})";
				  $self->{logger}->add_info($self->{message_id},"PE_36",$logentry);
				  $self->{trace}->{add}->($logentry) if $self->{trace}->{trace_on};
				  return;					
				} else {
					my $logentry =  
						"$self->{obr_code} $self->{obr_test} ($self->{obr_inv_no})";
					$self->{logger}->add_info($self->{message_id},"PM_25",$logentry);
					$self->{trace}->{add}->($logentry) if $self->{trace}->{trace_on};
				}				
			} elsif( $self->{msh_source} gt '' ) {
				## INSERT/UPDATE ANCILLARY ORDERS ##
				my $logentry =	"result - $self->{msh_source}";
				$self->{logger}->add_info($self->{message_id},"PM_61",$logentry);				
				my ($face,$ert);
				if ( ( $self->{siteconf}->{'inboundorders'} eq 'Y' ) &&
				     ( $self->{statusdesc}->{$self->{stattype}} eq 'New Order' ) ) {
					$ert = $self->insert_new_order( $ibx, $docnum, $entrynum );
					if ($ert) {
						$self->{orderr} = $ert;
					} else {
						$self->{stats}->{$self->{stattype}} = $self->{options}->{'ioeupdate'}->{'val'};
					}
				}
            	
				if ( ( $self->{obr_inv_no} gt ' ' ) &&
			 	     ( $self->{siteconf}->{'gotrad'} eq 'S' ||
					      $self->{siteconf}->{'gotord'} eq 'S' ) ) {
						my ($ert,undef) = $self->update_order( $ibx );
						if ( $self->{stats}->{$self->{stattype}} gt '' && $self->{stats}->{$self->{stattype}} ne 'O' ) {
							$self->{orderr} = 1 if ( $ert eq 'L' || $ert eq 'X' );
						}
				}

				## PATIENT ANCILLARY ORDER INDICATOR UPDATE ##
				if ( ( $ibex2 gt ' ' ) &&
					( ( $self->{siteconf}->{'inboundorders'} ne 'Y' ) || 
					  ( $self->{siteconf}->{'inboundorders'} eq 'Y' &&
					    $self->{stats}->{$self->{stattype}} ne 'O' ) ) ) {
						my $color = $self->{stats}->{$self->{stattype}} if ( ! $self->{orderr} );
						$self->pat_update( $color,$face );
				}
				
				## WRITE ANCILLARY MESSAGE TO RESULT FILE
				##
				$self->{orderr} = $self->print_result();	
				
				## PROCESS RESULTS INTO THE DATABASE
				$self->{trace}->{add}->('PROCESS RESULTS INTO THE DATABASE') if ($self->{trace}->{trace_on});
				IBEX::Results::ProcessResultsFiles::load_results_to_db($ibx, $self->{'pid_acctnum'}, ($ibex1 ? 'hst' : 'pat'), $self->{'msh_site'});
            	
			}
		} else {
			$self->{logger}->add_info($self->{message_id},'PE_46');
			$self->{trace}->{add}->('PIE_ERROR_PATIENT_NOT_FOUND') if ($self->{trace}->{trace_on});
		}
	}

	$self->{trace}->{add}->('VAR $ROOT: '.$self->{root},
				'VAR $self->{experl}: '.$self->{experl},
				'VAR $self->{pid_acctnum}: '.$self->{pid_acctnum},
				'VAR $self->{pid_medrec}: '.$self->{pid_medrec},
				'VAR $ibex1: '.$ibex1,
				'VAR $ibex2: '.$ibex2
	) if ($self->{trace}->{trace_on} );
	
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
}

sub insert_new_order {
	my $self 	   = shift;
	my $ibx            = shift;
	my $docnum         = shift;
	my $usrnum         = shift;

	my $obr_inv_date   = $self->{obr_inv_date};
	my $exfile         = $self->{root} . 'root\ibex6b.ibx';
	my $pgmdir         = $self->{root} . 'root';
	my $results; 

	$self->{orderr}    = 0;

	if ( substr( $self->{siteconf}->{'orderentry'}, 0, 1 ) eq 'Y' ) {
		if ($self->{obr_dept} gt ' ') {
		  # Join department and service code for order entry
		  # using interface option mtcodedash
		  $self->{obr_code} = join(
		    $self->{options}->{'mtcodedash'}->{'val'},
		    $self->{obr_dept}, $self->{obr_code});
		}
	}
	
	my $sql = "SELECT code, face ".
	          "FROM svc ".
	          "WHERE code = ? AND site = ? AND status = ? ";
	my $sqlvalues = [$self->{obr_code},$self->{siteconf}->{svccs},'A'];
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};

	if ( $@ ) { 
		print STDERR (caller())[3]." - $@\r\n"; 
	}

	my $svccd   = $results->[0]->{code};
	my $svcface = $results->[0]->{face};

	$self->{trace}->{add}->(
		'VAR $ibx: '.$ibx,
		'VAR $docnum: '.$docnum,
		'VAR $usrnum: '.$usrnum, 
		'VAR $self->{obr_inv_no}: '.$self->{obr_inv_no},
		'VAR $obr_inv_date: '.$obr_inv_date,
		'VAR $exfile: '.$exfile,
		'VAR $self->{experl}: '.$self->{experl},
		'VAR $pgmdir:  '.$pgmdir,
		'VAR $svccd:   '.$svccd,
		'VAR $svcface: '.$svcface
	) if ($self->{trace}->{trace_on});

	if ( $ibx gt ' ' && $svccd gt ' ' && $docnum && $usrnum ) {
		
		# Escape characters in svccd
		# http://perldoc.perl.org/perlfaq9.html#How-do-I-decode-or-create-those-%-encodings-on-the-web?
		$svccd =~ s/([^^A-Za-z0-9\-_.!~*'()])/ sprintf "%%%0x", ord $1 /eg;
		
		my $input =
			'S^|' 
			. $svccd
			. '^|quantity^|checkbox=1^&p='
			. $ibx . '^&d='
			. $docnum
			. '^&flag=I^&updatestat='
			. $self->{options}->{'ioeupdate'}->{'val'};
		#my $user = $docnum;
		my $user = $usrnum;
		$obr_inv_date = $self->{systime} unless ( $obr_inv_date gt ' ' );
		my $exec_str = "perl -I $pgmdir $exfile $input $user $obr_inv_date $self->{obr_inv_no}";
		##returns -> losecs:208460275
		##
		open(EXC,"$exec_str |") || 
				$self->{logger}->add_info($self->{message_id},'PE_27', $!);
		$self->{trace}->{add}->('PIE EXEC: '.$exec_str) if ($self->{trace}->{trace_on} );

		my $losecs;
		while (<EXC>) {
			chomp;
			$self->{trace}->{add}->("FH: $_") if ($self->{trace}->{trace_on});
			if ( substr( $_, 0, 7 ) eq 'losecs:' ) {
				$losecs = substr( $_, 7 );
			}
		}

		close(EXC);
		if ( $losecs gt ' ' ) {
			$self->{logger}->add_info($self->{message_id},'PM_11', "$self->{obr_test} ($ibx $losecs)");
			$self->{trace}->{add}->( 'PIE_ENTERED_ORDER',
						 "\t".'VAR $self->{obr_test}: '.$self->{obr_test},
						 "\t".'VAR $ibx: '.$ibx,
						 "\t".'VAR $losecs: '.$losecs
			) if ($self->{trace}->{trace_on});

			$self->pat_update( $self->{options}->{'ioeupdate'}->{'val'}, $svcface );
		} else {
			$self->{logger}->add_info($self->{message_id},'PE_6',
						  "$self->{obr_test}"
			);

			$self->{trace}->{add}->( 'PIE_ERROR_CANNOT_ENTER_ORDER',
						 "\t".'VAR $self->{obr_test}: '.$self->{obr_test}
			) if ($self->{trace}->{trace_on});

			$self->{orderr} = 1;
		  }

		$self->{trace}->{add}->(
					"\t".'VAR $input: '.$input,
					"\t".'VAR $user: '.$user,
					"\t".'VAR $losecs: '.$losecs,
					"\t".'VAR $self->{orderr}: '.$self->{orderr}
		) if ($self->{trace}->{trace_on});

	} else {
		$self->{logger}->add_info($self->{message_id},
					  'PE_6',
					  "$self->{obr_test}"
		);

		$self->{trace}->{add}->( 'PIE_ERROR_CANNOT_ENTER_ORDER',
					 'VAR $self->{obr_test}: '.$self->{obr_test}
		) if ($self->{trace}->{trace_on});

		if ( $svccd le ' ' ) {
			$self->{logger}->add_info($self->{message_id},'PE_54', "OBR_TEST ($self->{obr_code})");
			$self->{trace}->{add}->( 'PIE_ERROR_TEST_NOT_FOUND',
						 'VAR $self->{obr_test}: '.$self->{obr_test},
						 'VAR $self->{obr_code}: '.$self->{obr_code}
			) if ($self->{trace}->{trace_on});
		}

		$self->{orderr} = 1;
		$self->{trace}->{add}->('VAR ORDERR: '.$self->{orderr}) if ($self->{trace}->{trace_on});
	  }

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	return $self->{orderr};
}

sub insert_med_order {
	my $self   = shift;
	my $ibx    = shift;
	my $docnum = shift;
	
	$self->{orderr}    = 0;
	my $sqlvalues = ();
	my ( $los, $results, @tracemsg, $sql );
	
	# Lookup NDC number based on option settings
	my $ndc  = $self->lookup_ndc($self->{siteconf}->{frmcs}, $self->{obr_code}, $self->{obr_test});
	
	# If NDC is found, lookup route and strength.  These
	# will be used as defaults if not defined in incoming HL7 message.
	my ($rt, $ds);
	if (defined $ndc) {
	  my $drug_info = $self->get_drug_info_by_ndc( $ndc, $self->{siteconf}->{frmcs});
	  if (scalar(@{ $drug_info })) {
	    $rt = $drug_info->[0]->{'route'};
	    $ds = ( split( / /, $drug_info->[0]->{'strength'} ) )[0];  
	  }
	}

	$self->{trace}->{add}->(
		'VAR $ibx: '.$ibx,
		'VAR $docnum: '.$docnum,
		'VAR $self->{obr_inv_no}: '.$self->{obr_inv_no},
		'VAR $rt: '.$rt,
		'VAR $ds: '.$ds,
		'VAR $ndc: '.$ndc,
		'VAR $self->{obr_code}: '.$self->{obr_code}
	) if ($self->{trace}->{trace_on});

		
	if ( $ndc eq '' ) {
		if ( $self->{obr_code} gt ' ' ) {
			$self->{logger}->add_info($self->{message_id},
						  'PE_7',
						  $self->{obr_code}
			);

			$self->{logger}->add_info($self->{message_id},
						  'PM_30'
			);

			$self->{trace}->{add}->('PIE_ERROR_CANNOT_FIND_MEDICATION_CODE',
						'VAR $self->{obr_code}: '.$self->{obr_code},
						'PIE_SWITCHING_TO_FREE_TEXT_ENTRY'
			) if ($self->{trace}->{trace_on});
		}
    # Route is sent as a separate parameter for freetext - do not append to $self->{obr_test}
    my $ft_extra; 
		if ( $self->{rxo_dose} =~ /\S/ )  { $ft_extra .= ' Dose: ' . $self->{rxo_dose}; }
		if ( $self->{rxo_units} =~ /\S/ ) { $ft_extra .= ' Units: ' . $self->{rxo_units}; }
		if ( $self->{rxe_schedule} =~ /\S/)  { $ft_extra .= ' Sched: ' . $self->{rxe_schedule}; }
		if ( $self->{rxo_repeat} =~ /\S/ )  { $ft_extra .= ' Repeat: ' . $self->{rxo_repeat}; }
		if ($ft_extra) { $self->{rxo_text} = $ft_extra.' Notes: '. $self->{rxo_text} };
    # ibex_stub = lib39
		$self->{obr_test} = substr( $self->{obr_test}, 0, 80 );
		$self->{trace}->{add}->('ENTER_MEDICATION_ORDER_FT',
					"$ibx, $self->{obr_test}, $self->{rxo_text}, $docnum, $self->{rxr_route}"
		) if ($self->{trace}->{trace_on});
		eval {$los = ibex_stub::med_freetext( $ibx, $self->{obr_test}, $self->{rxo_text}, $docnum, $self->{rxr_route} );};
		if ( $@ ) { 
    	print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::insert_med_order()-ibex_stub::med_freetext $@\r\n";	
    }	
	} else {
		if ( $self->{rxo_dose} le ' ' )  { $self->{rxo_dose}  = $ds; }
		if ( $self->{rxr_route} le ' ' ) { $self->{rxr_route} = $rt; }
		$self->{trace}->{add}->('ENTER_MEDICATION_ORDER_NDC',
					"$ibx, $ndc, $docnum, $self->{rxr_route}, $self->{rxo_dose},
			$self->{rxo_units}, $self->{rxe_schedule}, $self->{rxo_repeat}, $self->{rxo_text}"
		) if ($self->{trace}->{trace_on});
		eval {$los = ibex_stub::med_ndc(
			$ibx, $ndc, $docnum, $self->{rxr_route}, $self->{rxo_dose},
			$self->{rxo_units}, $self->{rxe_schedule}, $self->{rxo_repeat}, $self->{rxo_text}
		);};
		if ( $@ ) { 
    	print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::insert_med_order()-ibex_stub::med_ndc $@\r\n";	
    }
	}

	if ( $los =~ /\D/ || ! $los ) {
		$self->{logger}->add_info($self->{message_id},
					  'PE_5',
					  "$self->{obr_test}"
		);

		$self->{trace}->{add}->('PIE_ERROR_CANNOT_ENTER_MEDICATION_ORDER',
					'VAR $self->{obr_test}: '.$self->{obr_test},
					'VAR $los: '.$los,
		) if ($self->{trace}->{trace_on});

		$self->{orderr} = 1;
	} elsif ( $self->{obr_inv_no} gt ' ' ) {
		##
		## code to enter losecs and enter/create 
		## matching foreign med. order number will go here
		##
		$sqlvalues = ();
		$sql = "INSERT INTO medord_details ".
		       "(ibex,losecs,name,unit,site,status,alienkey) ".
		       "VALUES(?,?,?,?,?,?,?)";
		$sqlvalues = [$ibx,$los,$self->{obr_test},$self->{obr_inv_no}];
		push (@{$sqlvalues},$self->{msh_site});
		push (@{$sqlvalues},'A');
		push (@{$sqlvalues},$self->{obr_code});	
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
		if ( $@ ) { 
		
		# PC-21842 Above INSERT may fail if call to med_ndc already filed into medord_details.  But we still need to update the unit column with the OV order number
		$sqlvalues = ();
		$sql = "UPDATE medord_details ".
		       "SET unit = ? ".
		       "WHERE ibex = ? AND losecs = ?";
		$sqlvalues = [$self->{obr_inv_no},$ibx,$los];
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
		if ( $@ ) {
		#end code for PC-21842
		
    	print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::insert_med_order() $@\r\n";	
    			$self->{logger}->add_info($self->{message_id},
					  'PE_115', 
					  "$self->{obr_test} ($ibx $los)"
			);
		}
    }	
    		
		$self->{logger}->add_info($self->{message_id},
					  'PM_37',
					  "$self->{obr_test} ($ibx $los)"
		);

		$self->{trace}->{add}->('PIE_ENTERED_MEDICATION_ORDER',
					'VAR $self->{obr_test}: '.$self->{obr_test},
					'VAR $ibx: '.$ibx,
					'VAR $los: '.$los,
		) if ($self->{trace}->{trace_on});
	}

	$self->{trace}->{add}->(
        	"VAR RXR_ROUTE: $self->{rxr_route}",
        	"VAR RXO_DOSE: $self->{rxo_dose}",
        	"VAR RXO_UNITS: $self->{rxo_units}",
        	"VAR RXE_SCHEDULE: $self->{rxe_schedule}",        	
        	"VAR RXO_TEXT: $self->{rxo_text}",
        	"VAR OBR_TEST: $self->{obr_test}",
        	"VAR LOS: $los",
        	"VAR ORDERR: $self->{orderr}",
        	"VAR OBR_INV_NO: $self->{obr_inv_no}"
	) if ($self->{trace}->{trace_on});

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	return $self->{orderr};
}

sub update_med_order {
	my $self 	       = shift;
	my $ibx        	       = shift;
	my $entrynum           = shift;

	$self->{orderr}     = 0;
	my $results;
	my $sqlvalues = ();
	my $sql = "SELECT losecs ".
		        "FROM medord_details ".
		        "WHERE unit = ? AND ibex = ? AND site = ?";	       
	$sqlvalues = [$self->{obr_inv_no},$ibx,$self->{msh_site}];
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
  if ( $@ ) { 
		print STDERR (caller())[3]." - $@\r\n"; 
	}
	my $orc_losecs = $results->[0]->{'losecs'};
	$self->{trace}->{add}->(
			"ARG ibx: $ibx",
			"ARG OBR_INV_NO: $self->{obr_inv_no}",
			"ARG ORDERR: $self->{orderr}"
	) if ($self->{trace}->{trace_on});

	unless ($orc_losecs) {	
		$self->{logger}->add_info($self->{message_id},
					  'PE_44',
					  "$self->{obr_test} ($self->{obr_inv_no})"
		);

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_ORDER_NOT_FOUND',
						"$self->{obr_test} ($self->{obr_inv_no})",
						"RETURN: L"
			);

			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return 'L';
	}

	my $routput = 1 if ( $self->{options}->{'debug'}->{'val'} );
	$self->{trace}->{add}->('UPDATE_MEDICATION_ORDER',
					"$ibx, $orc_losecs, $entrynum, $entrynum, 
						$self->{medstatusdesc}->{$self->{stattype}},
						$self->{rxo_text}, $routput"
		) if ($self->{trace}->{trace_on});
	my $good    = ibex_stub::med_change_status($ibx, $orc_losecs, $entrynum, $entrynum, 
						$self->{medstatusdesc}->{$self->{stattype}},
						$self->{rxo_text}, \$routput );
	if ($good) {
		if ( $self->{medstatusdesc}->{$self->{stattype}} eq 'cancel' ) {
			$self->{logger}->add_info($self->{message_id},'PM_38',"$self->{obr_test} ($ibx $orc_losecs)");
			$self->{trace}->{add}->('PIE_CANCELLED_MEDICATION_ORDER') if ($self->{trace}->{trace_on});
		} elsif ( $self->{medstatusdesc}->{$self->{stattype}} eq 'del' ) {
			$self->{logger}->add_info($self->{message_id},'PM_10',"$self->{obr_test} ($ibx $orc_losecs)");
			$self->{trace}->{add}->('PIE_DELETED_MEDICATION_ORDER') if ($self->{trace}->{trace_on});
		} else {
			$self->{logger}->add_info($self->{message_id},'PM_31',"$self->{obr_test} ($ibx $orc_losecs)");
			$self->{trace}->{add}->('PIE_UPDATED_MEDICATION_ORDER') if ($self->{trace}->{trace_on});
		}
	} else {
		$self->{logger}->add_info($self->{message_id},'PE_16',"$self->{obr_test} ($routput)");
		$self->{trace}->{add}->('PIE_ERROR_CANNOT_UPDATE_MEDICATION_ORDER') if ($self->{trace}->{trace_on});
		$self->{orderr} = 1;
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->(
			'VAR $ibx: '.$ibx,
			'VAR $orc_losecs: '.$orc_losecs,
			'VAR $self->{stattype}: '.$self->{stattype},
			'VAR $self->{medstatusdesc}->{$self->{stattype}}: '.$self->{medstatusdesc}->{$self->{stattype}},
			'VAR $self->{rxo_text}: '.$self->{rxo_text},
			'VAR $routput: '.$routput,
			'VAR $self->{orderr}: '.$self->{orderr}
		);

		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return $self->{orderr};
}

sub _mail_status {
	my $self    = shift;
	my $error   = '';
	my $results = [];
	
	my $sql = "SELECT primarynurse, resident, doctor, medrec, lname, fname, mname, acctnum ".
	          "FROM pat ".
	          "WHERE acctnum = ? AND site = ?";
	my $sqlvalues = [$self->{pid_acctnum},$self->{msh_site}];
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
	if ( $@ ) {
    print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::_mail_status() $@\r\n";		 
	}	

	my $pat        = $results->[0];
	my $user       = '0';
	my $med        = $self->{'obr_test'};
	my $site       = $self->{'msh_site'};
	my $mailroot   = $self->{'siteconf'}->{'mailroot'};
	my $smtpserver = $self->{'siteconf'}->{'smtpserver'};
	my $smtpport   = $self->{'siteconf'}->{'smtpport'};
	
	if ($self->{'trace'}->{'trace_on'}) {
		$self->{'trace'}->{'add'}->(
		  "MAIL STATUS PROCESSING:",
		  "VAR DOCTOR: $pat->{'doctor'}",
		  "VAR NURSE: $pat->{'primarynurse'}",		  
			"VAR USER: $user",
			"VAR SITE: $site",
			"VAR MAILROOT: $mailroot",
			"VAR SMTPPORT: $smtpport",
			"VAR SMTPSERVER: $smtpserver");		
	  $self->{'trace'}->{'write'}->((caller(0))[1..3]);			
	};
	
  my $mail_object;
	eval { $mail_object = IBEX::MAIL::INTERNAL->new({db  => $self->{'ibexdb'},
						   site  => $site,
						mailroot => $mailroot}
				 );
			};
	if ( $@ ) { 
		print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::_mail_status() $@\r\n";
	}	

	if ( $pat->{'lname'} ne '' ) {
		my $subject = 'Medication Order missing';
		my $rtext = 'A Medication Order for '.$med.' has failed to post for ' . $pat->{'fname'} . ' ' . $pat->{'lname'};
		$self->{'trace'}->{'add'}->("VAR RTEXT: $rtext") if ($self->{'trace'}->{'trace_on'});

		my %message = (
		  recipient  => '',
			returnreceipt  => 'n',
		  subject  => $subject,
		  message  => $rtext,
		  othersite  => '',
		  sender  => $user
		);
 
    # what about resident
		for my $recip (qw(doctor resident primarynurse)) {
			my $results;
			next if ($pat->{$recip} == 0);			
			$message{'recipient'} = $pat->{$recip};			
			$self->{'trace'}->{'add'}->('PIE_MESSAGE_'.uc($recip).'_PULSEMAIL sent: '.$pat->{$recip}) if ($self->{'trace'}->{'trace_on'});
			eval {
				$results = $mail_object->sendmsg(%message);
				if (! $results && $recip =~ /^primarynurse/ ) {
					$recip =~ s/primarynurse/nurse/g;
				}
			};
			
			if ( ! $results || $@ ) {
				print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::_mail_status() $@\r\n";
				$self->{'logger'}->add_info($self->{'message_id'},'PE_87', uc($recip).' '.$mail_object->geterrors());
				$self->{'trace'}->{'add'}->('PIE_ERROR_'.uc($recip).'_PULSEMAIL_FAILED: '.$mail_object->geterrors()) if ($self->{'trace'}->{'trace_on'});
			}
		}
	}
	$self->{'trace'}->{'write'}->((caller(0))[1..3]) if ($self->{'trace'}->{'trace_on'} );
}

## Method: get_drug_info_by_ndc
##
## Purpose: Lookup drug info by ndc
## Parameters: site
##             ndc
##             
## Returns: drug info hash (see IBEX::DrugDB)
sub get_drug_info_by_ndc {
  my ($self, $ndc, $site) = @_;
  
  return $self->get_drugdb( $site )->get_drug_info_by_ndc( [$ndc] );
}

## Method: get_drugdb
##
## Purpose: Get the IBEX::DrugDB object for a given site.  It
##          will cache the object after it is initialized
##          the first time.
##
## Parameters: site
##
## Returns: Returns the IBEX::DrugDB object for a given site
sub get_drugdb {
  my ($self, $site) = @_;
  
  unless (defined $site) {
    die "Unable to get_drugdb.  No site defined."  
  }
  
  if (defined $self->{ drugdb }->{$site}) {
    return $self->{ drugdb }->{$site};
  }
  
  unless (defined $self->get_org($site)) {
    die "Unable to get_drugdb.  Unable to retrieve org options for site: $site."    
  }
  
  $self->{ drugdb }->{$site} = IBEX::DrugDB->new( $self->get_org($site));
  return $self->{ drugdb }->{$site};
  
}

## Method: get_formulary
##
## Purpose: Get the IBEX::Formulary object for a given site.  It
##          will cache the object after it is initialized
##          the first time.
##
## Parameters: site
##
## Returns: Returns the IBEX::Formulary object for a given site
sub get_formulary {
  my ($self, $site) = @_;
  
  unless (defined $site) {
    die "Unable to get_formulary.  No site defined."  
  }
  
  # Return cached verion (if defined)
  if (defined $self->{ formulary }->{ $site } ) {
    return $self->{ formulary}->{ $site };
  }
  
  $self->{ formulary }->{ $site } = IBEX::Formulary->new( $site );
  return $self->{ formulary }->{ $site };
  
}

## Method: get_org
##
## Purpose: Get the IBEX::Org object for a given site.  It
##          will cache the object after it is initialized
##          the first time.
##
## Parameters: site
##
## Returns: Returns the IBEX::Org object for a given site
sub get_org {
  my ($self, $site) = @_;
  
  unless (defined $site) {
    die "Unable to get_org.  No site defined."  
  }
  
  # Return cached verion (if defined)
  if (defined $self->{ org }->{ $site } ) {
    return $self->{ org }->{ $site };
  }
  
  $self->{ org }->{ $site } = IBEX::Org->new( $site );
  return $self->{ org }->{ $site };
}

## Method: is_fdb
##
## Purpose: Returns true if site is using an FDB drug database
## Parameters: site
##
## Returns: Returns true if site is using an FDB drug database
sub is_fdb {
  my ( $self, $site ) = @_;

  if ( $self->get_drugdb($site)->{org}->org_options()
    ->get_option(IBEX::OrgOptions::DRUG_DB_VENDOR) eq
    IBEX::OrgOptions::FDB )
  {
    return TRUE();
  }

    return FALSE()

}

## Method: lookup_ndc
##
## Purpose: Lookup the ndc for a given drug code and name depending
##          on the interface option 'mednumber'
## Parameters: site
##             drug_code
##             drug_name
##
## Returns: Returns NDC number
sub lookup_ndc {
  my ($self, $site, $drug_code, $drug_name) = @_;
  
  # Retrieve mednumber option
  my $option = $self->get_option('mednumber');
  
  # If drug code (obr_code) is already NDC
  # return with no lookup
  return $drug_code if $option eq 'NDC';
  
  # If drug code (obr_code) is a formulary id
  if ($option eq 'FRM') {
    return $self->get_formulary( $site )->get_ndc_by_hospital_id( $drug_code );  
  } elsif ($option eq 'FDB' && $self->is_fdb($site)) {
    return $self->get_drugdb( $site )->get_ndc_by_brand_formulation_id( $drug_name, $drug_code );  
  }
  
  return;
  
}

1;


