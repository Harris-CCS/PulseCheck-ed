package mfu_core;

use strict;
use corelib;
use IBEX::DB;
use IBEX::DrugDB;
use IBEX::Org;
use TPED::DB;
use libcore01;
use File::Copy;
use Scalar::Util 'blessed';
use Fcntl qw(:DEFAULT :flock);
use base qw(PIE::CORELIBS);

# fields which need to be codes as integers default to zero (0)
use constant INT => {
  'fax' => { 
  	         'usradd' => 1, 
  	         'usrchange' => 1, 
  	       },       
  'svc' => {
  	         'lvlpts' => 1,
  	         'lvlmin' => 1,  	           	
  	         'repeatby' => 1,
  	         'timeout' => 1,
  	         'template_id' => 1,  	         
  	       }
};

# global constants
use constant {
  # user interface id
  INTERFACE_USER_ID => 1
};

sub new {

  my $class = shift;
  my $paths = shift;
  my $self  = {};
  bless( $self, $class );

  require $paths->{ 'local_root' } . "root\\" . 'lib05.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib34.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib49.ibx';

  return $self;
}

sub process_message { 

	my $self = shift;
	my $heap = shift;
	
	$self->{__PACKAGE__} = __PACKAGE__;

	## Set globals for objects both for local and libcore01 ##

	$self->{systime} = corelib::timestamp_no_secs();

	$self->{db}         	  = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
 	$self->{ibexdb}           = IBEX::DB->allocate();	
	$self->{path}       	  = $heap->{path};
	$self->{root}       	  = $heap->{'paths'}->{'root'};
	$self->{trace}      	  = $heap->{msgtrace};
	$self->{fields}     	  = $heap->{message}->{mapped};
	$self->{logger}     	  = $heap->{logger};
	$self->{options}    	  = $heap->{options};
	$self->{msh_site}	  = $heap->{msh_site};
	$self->{message_id} 	  = $heap->{'message id'};

	$self->{site_match} 	  = 'N';
	$self->{systime}    	  = corelib::timestamp_no_secs();
	$self->{sysdate}    	  = substr($self->{systime}, 0, 8 );

	## LOCAL GLOBALS
	##
	$self->{msgtypes}         = {};
	$self->{medtypes}         = {};
	$self->{interfaces}       = {};
	$self->{lib49hash}        = {};
	$self->{process}	  =  0;
	$self->{updateordcodes}   = '';
	$self->{updateyesnocodes} = '';
	$self->{service_num}      = '';
	$self->{error}            = '';

	my $error   = '';
	my $results = [];

	my %other_data = (
		'message_type'  => $self->{fields}->{'message'}->{'type'},
		'message_event' => $self->{fields}->{'message'}->{'event'}
	);

	$self->{logger}->update_hl7( $self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options();

	if ( $self->{site_match} eq 'N' ) {
		$self->{logger}->add_info($self->{message_id},'PE_31', $self->{fields}->{'message'}->{'facility'} );
		$self->{logger}->add_info($self->{message_id},'PE_20', $self->{siteconf}->{'name'} );
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("\t".'PIE_ERROR_INVALID_SITE: '.$self->{fields}->{'message'}->{'facility'},
	            		"\t".'PIE_ERROR_DEFAULT_SITE: '.$self->{siteconf}->{'name'});
		}
	}

	## Service Query keeping defaults
	##
	if ( $self->{'options'}->{'orddefaults'}->{'val'} eq 'Y' &&
	     $self->{'options'}->{'meditech'}->{'val'} eq 'Y' ) {
	   if ($self->{'fields'}->{'svc'}->{'code'} =~ /\S/ ) {
		   $self->_reset_query_defaults($heap);
	   }
	}

	## SET PROCESS FLAG $self->{process} is there anything to do? ##
	## need to change 1.xml possibly 
	## so that we can use either ordcode or ordcodes
	##
	for ( 'svc', 'fax', 'frm', 'ordcodes' ) {
		my $tbl = ($_ eq 'ordcodes' ? 'ordcode' : $_);

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("\t".'VAR $tbl: '.$tbl.'  VALUE: '.$self->{fields}->{$tbl});
		}
		if ( exists $self->{fields}->{$tbl} && ref($self->{fields}->{$tbl}) ) {
			$self->{process} = 1;
		} else {
			 next;
		}

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->(
				"\t".'HASH VAR $self->{options}->{TBL-'.$_.'}->{val}:'.$self->{options}->{ 'TBL-' . $_ }->{'val'},
				"\t".'HASH VAR PRIMARY ID -> $self->{fields}->{'.$_.'}->{$self->{options}->{TBL-'.$_.'}->{val}}:'.
					$self->{fields}->{$_}->{$self->{options}->{ 'TBL-' . $_ }->{'val'}},
				"\t".'HASH VAR '.$tbl.' -> $self->{fields}->{$tbl}:'.$self->{fields}->{$tbl}
			);
		}

		if ( $self->{fields}->{$_}->{ $self->{options}->{ 'TBL-' . $_ }->{'val'} } le ' ') {
			if ( ($self->{fields}->{version}->{identifier} eq 'CM' && $_ eq 'ordcode') ||
			     ($self->{fields}->{version}->{identifier} eq 'SM' && $_ eq 'svc')     ||
			     ($_ !~ /(svc|ordcode)/i)) {
					$self->{logger}->add_info($self->{message_id},'PE_48');
					$self->{trace}->{add}->('PIE_ERROR_PRIMARY_ID_NOT_SPECIFIED') if ($self->{trace}->{trace_on});
			}
			next;
		}
 	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("\t".'VAR $self->{process}: '.$self->{process});
	}

	## QUIT IF NOTHING TO PROCESS
	##
	if ( ! $self->{process} ) {
		$self->{logger}->add_info($self->{message_id},'PE_42');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_NO_RECORDS_TO_UPDATE',"\tREASON: VAR \$self->{process} set to 0");
			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return;
	}

	if ( $self->{options}->{meditech}->{val} eq 'Y' &&
	     $self->{fields}->{svc}->{ $self->{options}->{'TBL-svc'}->{val} } gt ' ' ) {

		if( $self->{interfaces}->{ $self->{fields}->{'svc'}->{'department'} } ne 'S' ) {
		  # Join department and service code for Meditech using
		  # interface option mtcodedash
		    $self->{fields}->{'svc'}->{'code'} = join (
		    $self->{options}->{'mtcodedash'}->{'val'},
		    $self->{fields}->{'svc'}->{'department'},
		    $self->{fields}->{'svc'}->{'code'} );
		}
	}

	if ( $self->{fields}->{svc}->{ $self->{options}->{'TBL-svc'}->{val} } =~ /\S/  ) {
		unless ( $self->{interfaces}->{$self->{fields}->{svc}->{department}} ) {
			 $self->{logger}->add_info($self->{message_id},'PE_14',$self->{fields}->{svc}->{department});
			 $self->{fields}->{svc}->{$self->{options}->{'TBL-svc'}->{'val'}} = '';

			$self->{trace}->{add}->( 'PIE_ERROR_CANNOT_PROCESS_DEPT',
				"\t".'HASH VAR $self->{fields}->{svc}->{department}: '.$self->{fields}->{svc}->{department},
				"\t".'HASH VAR $self->{interfaces}->{$self->{fields}->{svc}->{department}}: '.$self->{interfaces}->{$self->{fields}->{svc}->{department}}
			) if ($self->{trace}->{trace_on});
		}
	}

	## Preserve current query default values
	##
	$self->_query_defaults( 'service_code' => $self->{ 'fields' }->{ 'svc' }->{ 'code' } );

	clean_up_old_queries($self);

## FORMULARY UPDATE ##
## redirection - will be moved to 1.xml later ##
##
 
	if ( exists $self->{fields}->{'frm'} ) {

	  if ( $self->{fields}->{'frm'}->{ $self->{options}->{'TBL-frm'}->{'val'} } gt ' ' ) {
	  	$self->{trace}->{add}->( 'FORMULARY UPDATE') if ($self->{trace}->{trace_on});
	  	$self->mfn_frm(); 
	  } else {

	  	$self->{logger}->add_info($self->{message_id},'PE_49','FORMULARY: Missing '. $self->{options}->{'TBL-frm'}->{'val'});
	  	$self->{trace}->{add}->('PIE_ERROR_PROCESSING_FAILED','FORMULARY') if ($self->{trace}->{trace_on});		
	  	return;
	  }
	}

## UPDATING ORD CODES ##
##
	if (    $self->{fields}->{'ordcodes'}->{ $self->{options}->{'TBL-ordcodes'}->{'val'} } gt ' ' &&
	  $self->{fields}->{version}->{identifier} eq 'CM' &&
		$self->{updateordcodes} eq 'Y' ) {

		$self->{trace}->{add}->( 'ORDER CODES UPDATE',
					 "\t".'VAR $self->{updateordcodes}: '.$self->{updateordcodes},
					 "\t".'CALLING SUB UPDATE_ORDER_CODES'
		) if ($self->{trace}->{trace_on});

		$self->update_order_codes();

	}

## MASTER FILE UPDATE
## MAD : MASTER FILE ADD
## MUP : MASTER FILE UPDATE
## MDC : MASTER FILE INACTIVATE
## MAC : MASTER FILE RE-ACTIVATE
##
	for my $tbl ( 'svc', 'fax' ) {
		my ($results, %old, @tmp,$error);
		$self->{trace}->{add}->( "\tVAR TBL: $tbl",
			"\t".'HASH VAR KEY: $self->{options}->{ TBL-'.$tbl.'}->{val}: '.$self->{options}->{ 'TBL-' . $tbl }->{'val'},
			"\t".'HASH VAR: $self->{fields}->{'.$tbl.'}->{ '.$self->{options}->{ 'TBL-'.$tbl}->{val}.'}:'.
				$self->{fields}->{$tbl}->{ $self->{options}->{ 'TBL-' . $tbl }->{'val'} },
		) if ($self->{trace}->{trace_on});

		if ( $self->{fields}->{$tbl}->{ $self->{options}->{ 'TBL-' . $tbl }->{'val'} } le ' ' ) {
			$self->{trace}->{add}->("\tNO UPDATE: $tbl") if ($self->{trace}->{trace_on}); 
			next;
		}

		$self->{trace}->{add}->('UPDATING: '. uc($tbl) ) if ($self->{trace}->{trace_on});

		my $hl7_id = $self->{fields}->{$tbl}->{$self->{options}->{ 'TBL-' . $tbl }->{val} };
		my $tbl_id = $self->{options}->{ 'TBL-' . $tbl }->{val};

		$self->{fields}->{$tbl}->{site} = $self->{msh_site};
		my $sql;
		$sql = "SELECT * FROM $tbl WHERE $tbl_id = ? and site = ?";
		
		my $sqlvalues = [$hl7_id,$self->{msh_site}];
			
		eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
		
		if ( $@ ) {
			print STDERR __PACKAGE__."::process_message() select $tbl: $@\r\n";
			$error .= $@."\r\n";
		}

		for my $hash (@$results) {
			push(@tmp, $hash->{$tbl_id} );
			%old = %$hash;
			for my $fd ( sort keys %{ $self->{fields}->{$tbl} } ) {
				if ( $self->{fields}->{$tbl}->{$fd} le ' ' ) {
					$self->{fields}->{$tbl}->{$fd} = $old{$fd};			
				} elsif ($self->{fields}->{$tbl}->{$fd} =~ m/^\"+$/) {
						 $self->{fields}->{$tbl}->{$fd} = '';		
				}					
			}
		}
		
		if (@tmp && 
		    $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MAD' ) {
		    	if ( $self->{options}->{'MADeqMUP'}->{'val'} eq 'N' ) {	     
		    		$self->{logger}->add_info($self->{message_id},'PE_24');
		    		$self->{error} = 1;
		    		next;
		    	}	elsif ( $self->{options}->{'MADeqMUP'}->{'val'} eq 'Y' ) {
		    		$self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } = 'MUP';
		    	}
		}
		
		if ( ! @tmp &&
		     $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MUP' ) {
		     	if ( $self->{options}->{'MUPeqMAD'}->{'val'} eq 'N' ) { 
		     		$self->{logger}->add_info($self->{message_id},'PE_51'); 
		     		$self->{error} = 1;
		     		next;
		     	} elsif ( $self->{options}->{'MUPeqMAD'}->{'val'} eq 'Y' ) {
		     		$self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } = 'MAD';
		     	}
		}

		if ( $tbl eq 'svc' ) {
			$sqlvalues = ();
			
			$sql = "SELECT name FROM idx WHERE id = ? AND type = ? AND site = ?";
			$sqlvalues = [$self->{fields}->{'svc'}->{'department'},'8',$self->{msh_site}];			

			eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
			
			if ( $@ ) {
				print STDERR __PACKAGE__."::process_message() select idx svc: $@\r\n";
				$error .= $@."\r\n";
			}

			if ( $results->[0]->{name} le ' ' ) {
				$sqlvalues = ();
				
				$sql = "INSERT INTO idx (type,site,id,name,status,misc,misc2) VALUES (?,?,?,?,?,?,?)"; 
				push(@{$sqlvalues},'8');
				push(@{$sqlvalues},$self->{msh_site});
				push(@{$sqlvalues},$self->{fields}->{'svc'}->{'department'});				
				push(@{$sqlvalues},$self->{fields}->{'svc'}->{'department_name'});				
				push(@{$sqlvalues},'A');				
				push(@{$sqlvalues},'');			
				push(@{$sqlvalues},'');				
				
				eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
				
				if ( $@ ) {
					print STDERR __PACKAGE__."::process_message() insert idx svc: $@\r\n";
				}		
			} else {
				if ( $self->{fields}->{'svc'}->{'department_name'} eq
				     $self->{fields}->{'svc'}->{'department'} ) {
					$self->{fields}->{'svc'}->{'department_name'} = $results->[0]->{'name'};
				}

				$sqlvalues = ();
				
				$sql = "UPDATE idx SET name=? WHERE id = ? AND type = ? AND site = ?"; 
				push(@{$sqlvalues},$self->{fields}->{'svc'}->{'department_name'});
				push(@{$sqlvalues},$self->{fields}->{'svc'}->{'department'});	
				push(@{$sqlvalues},'8');
				push(@{$sqlvalues},$self->{msh_site});						
				
				eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
				
				if ( $@ ) {
					print STDERR __PACKAGE__."::process_message() update idx svc: $@\r\n";
				}		
		  }
			$error .= $@."\r\n" if ($@);
			
			$sqlvalues = ();
			
			$sql = "SELECT num FROM cde WHERE name = ? AND type = ? AND site = ?"; 
			$sqlvalues = [$self->{fields}->{'svc'}->{'department_name'},'S',$self->{msh_site}];	
			
			eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
			
			if ( $@ ) {
				print STDERR __PACKAGE__."::process_message() select cde svc: $@\r\n";
				$error .= $@."\r\n";
			}

			if ( ! $results->[0]->{num} ) {
				$sqlvalues = ();
				
				$sql = "INSERT INTO cde (type,site,name,status,dateadd,usradd,datechg,usrchg,grptype,altcode,svc) ".
				       "VALUES (?,?,?,?,?,?,?,?,?,?,?)"; 
				push(@{$sqlvalues},'S');
				push(@{$sqlvalues},$self->{msh_site});
				push(@{$sqlvalues},$self->{fields}->{'svc'}->{'department_name'});
				push(@{$sqlvalues},'A');									
				push(@{$sqlvalues},$self->{systime});				
				push(@{$sqlvalues}, INTERFACE_USER_ID() );			
				push(@{$sqlvalues},'');				
				push(@{$sqlvalues},0);
				push(@{$sqlvalues},0);
				push(@{$sqlvalues},'');												
				push(@{$sqlvalues},0);
								
				eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
				
				if ( $@ ) {
					print STDERR __PACKAGE__."::process_message() insert cde svc: $@\r\n";
					$error .= $@."\r\n";
				}		
				
				$sqlvalues = ();
				
				$sql = "SELECT num FROM cde WHERE name = ? AND type = ? AND site = ?";  
				$sqlvalues = [$self->{fields}->{'svc'}->{'department_name'},'S',$self->{msh_site}];	
				
				eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
				
				if ( $@ ) {
					print STDERR __PACKAGE__."::process_message() select cde svc: $@\r\n";
					$error .= $@."\r\n";
				}
			}

			$self->{fields}->{'svc'}->{'svctype'} = $results->[0]->{num};
			$self->{fields}->{'svc'}->{'face'}    = $self->{interfaces}->{ $self->{fields}->{'svc'}->{'department'} } || 'Z';
		}

		if ( $tbl eq 'fax' && $self->{fields}->{'fax'}->{'faxtype'} gt ' ' ) {
			$sqlvalues = ();
			
			$sql = "SELECT name FROM idx WHERE id = ? AND type = ? AND site = ?";
			$sqlvalues = [$self->{fields}->{'fax'}->{'faxtype'},'C',$self->{msh_site}];			

			eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
			
			if ( $@ ) {
				print STDERR __PACKAGE__."::process_message() select idx fax: $@\r\n";
				$error .= $@."\r\n";
			}

			if ( $results->[0]->{name} le ' ' ) {
				$sqlvalues = ();
				
				$sql = "INSERT INTO idx (type,site,id,name,status,misc,misc2) VALUES (?,?,?,?,?,?,?)"; 
				push(@{$sqlvalues},'C');
				push(@{$sqlvalues},$self->{msh_site});
				push(@{$sqlvalues},$self->{fields}->{'fax'}->{'faxtype'});				
				push(@{$sqlvalues},$self->{fields}->{'fax'}->{'faxtype'});				
				push(@{$sqlvalues},'A');				
				push(@{$sqlvalues},'');			
				push(@{$sqlvalues},'');				
				
				eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
				
				if ( $@ ) {
					print STDERR __PACKAGE__."::process_message() insert idx fax: $@\r\n";
					$error .= $@."\r\n";
				}		
			}
		}

		## ADD RECORDS MAD
		##
		if ( $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MAD' ) {
			my (@dbn,@dbval);

			$self->{trace}->{add}->('ADD NEW RECORD',
						"\t".'HASH VAR MSGTYPES MASTER FILE EVENT MAD: '.
						$self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'}}
			) if ($self->{trace}->{trace_on});

			######
			## Possible for section to be moved to either
			## transform or stored in the options
			##
			if ( $self->{fields}->{'svc'}->{'amt'} le ' ' ) {
				$self->{fields}->{'svc'}->{'amt'} = '.00';
			}

			if ( $self->{fields}->{'svc'}->{'maxqty'} le ' ' ) {
				$self->{fields}->{'svc'}->{'maxqty'} = '1';
			}

			unless ( $self->{fields}->{$tbl}->{'status'} ) {
				$self->{fields}->{$tbl}->{'status'} = 'A';
			}
			
			$self->{fields}->{$tbl}->{'dateadd'}     = $self->{systime};
			$self->{fields}->{$tbl}->{'usradd'}      = INTERFACE_USER_ID();
			$self->{fields}->{'svc'}->{'datechg'}    = '';
			$self->{fields}->{'svc'}->{'usrchg'}     = 0;			
			$self->{fields}->{'fax'}->{'datechange'} = '';
			$self->{fields}->{'fax'}->{'usrchange'}  = 0;
						
			$sqlvalues = ();
			
			$sql = "SELECT COLUMN_NAME FROM information_schema.columns WHERE table_name = ?";
			$sqlvalues = [$tbl];			

			eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
			
			if ( $@ ) {
				print STDERR __PACKAGE__."::process_message() select information_schema.columns: $@\r\n";
				$error .= $@."\r\n";
			}
			
			my $sqlholders = ();
						
			for my $row (@{$results}) {
				## these two columns are identity seeded
				## num - cde table
				## svc - svc table
				##
				next if (   $row->{COLUMN_NAME} eq 'num'
				    	 || $row->{COLUMN_NAME} eq 'svc'
				);
				push( @dbn,   $row->{COLUMN_NAME} );		
				if ($self->{fields}->{$tbl}->{ $row->{COLUMN_NAME}} le '' ) {
					if (INT()->{ $tbl }->{ $row->{COLUMN_NAME}} ) {		
						push( @dbval,'0');
					} else {						
						push( @dbval,'');
				  }
				} else {
					push( @dbval, ($self->{fields}->{$tbl}->{ $row->{COLUMN_NAME}} =~ m/^\"+$/ ? '' :$self->{fields}->{$tbl}->{ $row->{COLUMN_NAME} }) );
				}
				push( @{$sqlholders},'?');
			}
						
			my $sql =
				"INSERT INTO $tbl (" .join( ',', @dbn ). ") ".
				"VALUES (". join( ',', @{$sqlholders} ).")";
			
			eval {$results  = $self->{'db'}->execute( $sql,\@dbval );};

			if ( $@ ) {
				print STDERR __PACKAGE__."::process_message() insert $tbl for message: $@\r\n";
				$error .= $@."\r\n";
			}

			### Set Service Searchable flag based on site default
			if ( $self->{fields}->{'svc'}->{ $self->{options}->{'TBL-svc'}->{'val'} } gt ' ' &&
			     $self->{options}->{'searchable'}->{'val'} gt ' ' ) {
					IBEX::OE::mfu_complete( $self->{msh_site}, $self->{options}->{'searchable'}->{'val'} );
			}
			
			$sqlvalues = ();
			$sql = "SELECT * FROM $tbl WHERE $tbl_id = ? and site = ?";
			$sqlvalues = [$hl7_id,$self->{msh_site}];
			
			eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
			
			if ( $@ ) {
				print STDERR __PACKAGE__."::process_message() select $tbl (2): $@\r\n";
				$error .= $@."\r\n";
			}

			for my $hash (@{$results}) {
				%old = %$hash;
			}
		}

		## INACTIVATE RECORDS MDC
		##
		my $usrsql;
		if ( $tbl eq 'svc') {
			$usrsql = " usrchg = ?, datechg = ?";
		} else {
			$usrsql = " usrchange = ?, datechange = ?";
		}

		if ( $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MDC' ) {
			$self->{trace}->{add}->('INACTIVATE RECORDS MDC') if ($self->{trace}->{trace_on});				
			if ( @tmp ) {
				$sqlvalues = ();

				$sql = "UPDATE $tbl SET status = ?, $usrsql ".
				       "WHERE $tbl_id = ? AND site = ?";
				       
				push(@{$sqlvalues}, 'I');	
				push(@{$sqlvalues}, INTERFACE_USER_ID() );
				push(@{$sqlvalues}, $self->{systime});	
				push(@{$sqlvalues}, $hl7_id);			
				push(@{$sqlvalues}, $self->{msh_site});	
											
				eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
				$error .= $@."\r\n" if ($@);

				if ( $tbl eq 'svc' ) {
					$sqlvalues = ();
					
					$sql = 'DELETE FROM grp WHERE site = ? AND code = ? AND type = ?';
					$sqlvalues = [$self->{msh_site},$hl7_id,'S'];
					
					eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};
					$error .= $@."\r\n" if ($@);
				}
			} else {
				$self->{logger}->add_info($self->{message_id},'PE_51');
				$self->{error} = 1;
				next;
			}
		}

	## REACTIVATE RECORDS MAC
	##
		if ( $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MAC' ) {
			$self->{trace}->{add}->('REACTIVATE RECORDS MAC') if ($self->{trace}->{trace_on});						
			if ( @tmp ) {
				$sqlvalues = ();
				
				push(@{$sqlvalues}, 'A');	
				push(@{$sqlvalues}, INTERFACE_USER_ID() );
				push(@{$sqlvalues}, $self->{systime});	
				push(@{$sqlvalues}, $hl7_id);			
				push(@{$sqlvalues}, $self->{msh_site});	
				
				$sql = "UPDATE $tbl SET status = ? , $usrsql WHERE $tbl_id = ? AND site = ?";
				
				eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};		
				$error .= $@."\r\n" if ($@);
			} else {
				$self->{logger}->add_info($self->{message_id},'PE_51');
				$self->{error} = 1;
				next;
			  }
		}

	## UPDATE RECORDS MUP
	##
		if ( $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MUP' ) {
			$self->{trace}->{add}->('UPDATE RECORDS MUP') if ($self->{trace}->{trace_on});			
			if ( @tmp ) {
				$self->{fields}->{'svc'}->{'datechg'}    = $self->{systime};
				$self->{fields}->{'svc'}->{'usrchg'}     = INTERFACE_USER_ID();
				$self->{fields}->{'fax'}->{'datechange'} = $self->{systime};
				$self->{fields}->{'fax'}->{'usrchange'}  = INTERFACE_USER_ID();
				$sqlvalues = ();
				my @upd;
				for my $nm ( sort keys %{ $self->{fields}->{$tbl} } ) {
					next if ( $nm eq 'department_name' );
					push( @upd, "$nm = ?" );
					push(@{$sqlvalues}, $self->{fields}->{$tbl}->{$nm});					
				}
				push(@{$sqlvalues}, $hl7_id);			
				push(@{$sqlvalues}, $self->{msh_site});
				
				$sql = "UPDATE $tbl set ". join( ',', @upd ) ." WHERE $tbl_id = ? AND site = ? ";
				eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};	

				if ( $tbl eq 'svc' ) {
					
					$sqlvalues = ();
					push(@{$sqlvalues}, $self->{fields}->{'svc'}->{'svctype'});
					push(@{$sqlvalues}, $self->{fields}->{'svc'}->{'name'});					
					push(@{$sqlvalues}, $self->{msh_site});							
					push(@{$sqlvalues}, $hl7_id);	
					
					$sql = "UPDATE grp SET svctype = ?, name = ? WHERE site = ? AND $tbl_id = ? AND type = 'S'" ;
			
					eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};	
				}
				$error .= $@."\r\n" if ($@);

			} elsif ( ! @tmp ) {
				$self->{logger}->add_info($self->{message_id},'PE_51');
				$self->{error} = 1;
				next;
			} elsif ( scalar(@tmp) > 1 ) {
				$self->{logger}->add_info($self->{message_id},'PE_24');
				$self->{error} = 1;
				next;
			}
		}
		$self->{service_num} = $old{'svc'} if ($tbl eq 'svc');
		$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
	}

   ## ADD NEW ORD DEFAULTS ##
	if ($self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MAD' &&
	    $self->{options}->{'orddefaultsnew'}->{'val'} eq 'Y' &&
	    $self->{fields}->{'svc'}->{ $self->{options}->{'TBL-svc'}->{'val'} } gt ' ' ) {

		my @mnemoniclist;
		$self->{trace}->{add}->('ADD NEW ORD DEFAULTS: loading order defaults with IBEX::OE') if ($self->{trace}->{trace_on});

		# load query default values
		my $ord_defaults = $self->_query_defaults();

		foreach my $svc (keys %{$ord_defaults}) {push @mnemoniclist, keys %{$ord_defaults->{$svc}};}
		my $order_defaults = IBEX::OE::load_query_info($self->{msh_site}, $self->{ibexdb}, \@mnemoniclist);
		if (keys %$order_defaults) {
			my %od = %{$order_defaults};
			$self->{trace}->{add}->("HASH: order_defaults") if ($self->{trace}->{trace_on});
			for my $field ( sort keys %od ) {
				$self->{trace}->{add}->("\tKEY: $field") if ($self->{trace}->{trace_on});
				unless ( $od{$field}->{'charge_codes'} =~
					/$self->{fields}->{'svc'}->{'department'}/ ) {
					next;
				}
				my %od;
				$od{'mnemonic'} = $field;
				$od{'required'} = 'N';
				$od{'value'}    = '';
				push( @{ $self->{fields}->{'query'} }, \%od );
			}
		}
	}

	## UPDATE ORDER DEFAULTS ##
	if ( $self->{fields}->{'svc'}->{ $self->{options}->{'TBL-svc'}->{'val'} } gt ' '
	    && ref($self->{fields}->{'query'}) eq 'ARRAY' ) {
		$self->{trace}->{add}->('UPDATE ORDER DEFAULTS') if ($self->{trace}->{trace_on});
		$self->update_order_defaults($self->{trace});
	}

	## UPDATE ORDER QUERIES ##
	if ( (  $self->{options}->{'orddefaults'}->{'val'}    eq 'Y'   ||
		$self->{options}->{'orddefaultsnew'}->{'val'} eq 'Y' ) &&  ref($self->{fields}->{'query'}) ) {
			$self->{trace}->{add}->(
						'UPDATE ORDER QUERIES',
						"\t".'VAR $self->{service_num}: '.$self->{service_num}
			) if ($self->{trace}->{trace_on});

			if ( $self->{service_num} &&
			     $self->{fields}->{'svc'}->{ $self->{options}->{'TBL-svc'}->{'val'} } gt ' ' ) {
					$self->{trace}->{add}->('CALLING SUB: update_ord_defaults') if ($self->{trace}->{trace_on});
					$self->update_ord_defaults();
			}
	}

    ## ADD YESNO ORDER CODE ##
    
    if (    $self->{fields}->{'ordcodes'}->{ $self->{options}->{'TBL-ordcodes'}->{'val'} } gt ' ' &&
    $self->{fields}->{version}->{identifier} eq 'CM' &&
		$self->{updateyesnocodes} eq 'Y' ) {

		$self->{trace}->{add}->( 'ORDER CODES UPDATE',
					 "\t".'VAR $self->{updateyesnocodes}: '.$self->{updateyesnocodes},
					 "\t".'CALLING SUB UPDATE_ORDER_CODES'
		) if ($self->{trace}->{trace_on});

		$self->update_order_codes();

	}
    
    
	## ADD ORDERING ONLY DOCTOR ##
	if (   $self->{fields}->{'fax'}->{ $self->{options}->{'TBL-fax'}->{'val'} } gt ' '
	    && $self->{options}->{'ordonly'}->{'val'} eq 'Y'
	    && $self->{fields}->{'fax'}->{'hospid'} gt ' '
	    && $self->{fields}->{'fax'}->{'last'} gt ' '
	    && $self->{fields}->{'fax'}->{'first'} gt ' ' ) {
		my $user  = INTERFACE_USER_ID();
		my $count = 0;

		$self->{trace}->{add}->('ADD ORDERING ONLY DOCTOR',
					"\t".'VAR $user: '.$user
		) if ($self->{trace}->{trace_on});

		for my $col (
			'last', 'first', 'addr1',  'addr2', 'addr3',
			'city', 'state', 'zip',    'phone', 'phone2',
			'fax',  'email', 'apager', 'hospid' ) {

				$self->{lib49hash}->{$col} = $self->{fields}->{'fax'}->{$col};
		}

		my $ed_messages = IBEX::LIB49::lib49_CreateOrdOnly( $self->{lib49hash}, $self->{msh_site}, $user );

		if (ref($ed_messages) eq "ARRAY") {
			$self->{trace}->{add}->(
					'PIE_ERROR_CANNOT_ADD_ORDERING_ONLY_DOC',
					'ERROR: lib49_CreateOrdOnly Called',
					"\t".'VAR $self->{msh_site}: '.$self->{msh_site},
					"\t".'VAR $user: '.$user
			) if ($self->{trace}->{trace_on});

			for my $ertxt (@{$ed_messages}) {
				$self->{logger}->add_info($self->{message_id},'PE_3', $ertxt );
				$self->{trace}->{add}->('ARRAY @ed_messages val: ',"\t$ertxt" ) if ($self->{trace}->{trace_on});
			}
		}

	} ## END ORDERING ONLY DOCTOR

	## LOGGING AND TRACE INFO ##
	my $infoline = $self->{fields}->{'masterfile'}->{'event'} . ' Site: ' . $self->{siteconf}->{'name'} . ', ';
	my $log_key_suffix;
	if ( $self->{fields}->{'fax'}->{ $self->{options}->{'TBL-fax'}->{'val'} } gt ' ' ) {
		$infoline .=
		' Address Book record: '
		. $self->{fields}->{'fax'}->{'hospid'} . ' '
		. $self->{fields}->{'fax'}->{'last'} . ' '
		. $self->{fields}->{'fax'}->{'first'} . ' ';
		$log_key_suffix = 'ADDRESS_BOOK';
		$self->{trace}->{add}->("\t".'VAR $log_key_suffix: '."$log_key_suffix","\tVAR infoline: $infoline") if ($self->{trace}->{trace_on});
	}

	if ( $self->{fields}->{'svc'}->{ $self->{options}->{'TBL-svc'}->{'val'} } gt ' ' ) {
		$infoline .=
		' Service Master record: '
		. $self->{fields}->{'svc'}->{'code'} . ' '
		. $self->{fields}->{'svc'}->{'name'} . ' '
		. $self->{fields}->{'svc'}->{'department'} . ' '
		. $self->{fields}->{'svc'}->{'face'};
		if($log_key_suffix gt ' '){ $log_key_suffix .= ' / '; }
		$log_key_suffix .= 'SERVICE_MASTER';
		$self->{trace}->{add}->("\t".'VAR $log_key_suffix: '."$log_key_suffix","\tVAR infoline: $infoline") if ($self->{trace}->{trace_on});
	}
	
	if ( $self->{fields}->{'ordcodes'}->{ $self->{options}->{'TBL-ordcodes'}->{'val'} } gt ' ' ) {
		$infoline .=
		' Order Codes record: '
		. $self->{fields}->{'ordcodes'}->{'typename'};
		if($log_key_suffix gt ' '){ $log_key_suffix .= ' / '; }
		$log_key_suffix .= 'ORDER_CODES';
		$self->{trace}->{add}->("\t".'VAR $log_key_suffix: '."$log_key_suffix","\tVAR infoline: $infoline") if ($self->{trace}->{trace_on});
	}

	if ( $self->{fields}->{'frm'}->{ $self->{options}->{'TBL-frm'}->{'val'} } gt ' ' ) {	
		$infoline .=
		' Formulary record: '
		. $self->{fields}->{'frm'}->{'ndc'} . ' '
		. ($self->{fields}->{'frm'}->{'alienkey'} ? $self->{fields}->{'frm'}->{'alienkey'} : '(CODE undefined)') . ' '
		. ($self->{fields}->{'frm'}->{'drugname'} ? $self->{fields}->{'frm'}->{'drugname'} : '(NAME undefined)'). ' '
		. ($self->{medtypes}->{ $self->{fields}->{'frm'}->{'type'} } ? $self->{medtypes}->{ $self->{fields}->{'frm'}->{'type'} } : '(TYPE undefined)');

		if($log_key_suffix gt ' '){ $log_key_suffix .= ' / '; }
		$log_key_suffix .= 'FORMULARY';
		$self->{trace}->{add}->("\t".'VAR $log_key_suffix: '."$log_key_suffix","\tVAR infoline: $infoline") if ($self->{trace}->{trace_on});
	} 

	if ( $self->{error} ) {
		$self->{logger}->add_info($self->{message_id},'PE_49',$log_key_suffix.' '.$infoline);
		$self->{trace}->{add}->('PIE_ERROR_PROCESSING_FAILED',$log_key_suffix) if ($self->{trace}->{trace_on});
	} else {
		$self->{logger}->add_info($self->{message_id},'PM_26',$log_key_suffix.' '.$infoline);
		$self->{trace}->{add}->('PIE_PROCESSING_SUCCESSFUL',$log_key_suffix) if ($self->{trace}->{trace_on});
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
	print STDERR (caller(0))[3]." - $error" if $error;
}

sub mfn_frm {
	my $self = shift;
	my ($results,$subref,$error);
	my $sqlvalues = ();
	my $sql;

	$self->{trace}->{add}->("\t".'VAR $self->{siteconf}->{frmcs}: '.$self->{siteconf}->{'frmcs'}) if ($self->{trace}->{trace_on});

	my $formulary_object = IBEX::FORMULARY->new(    $self->{siteconf}->{'frmcs'}, $self->{db},
							INTERFACE_USER_ID() 
						   );

	if ( $self->{fields}->{'frm'}->{'alienkey'} gt ' ' ) {
		$sqlvalues = [$self->{msh_site},$self->{fields}->{'frm'}->{'alienkey'}];
		$sql = 'select svc FROM svc WHERE site = ? AND code = ?';
		
		eval { $results = $self->{'db'}->select_rows($sql,$sqlvalues);};	
		$error .= $@."\r\n" if ($@);

		$self->{fields}->{'frm'}->{'svc'} = $results->[0]->{svc};
	}
 
	unless ( $self->{medtypes}->{ $self->{fields}->{'frm'}->{'type'} } ) {
		$self->{medtypes}->{ $self->{fields}->{'frm'}->{'type'} } = 'inpatient';
	}

	if ( $self->{fields}->{'frm'}->{'ndc'} le ' ' ) {

		$sqlvalues = ();
		$sqlvalues = [$self->{fields}->{'frm'}->{'multum'}];

        my $drug_id = $self->{fields}->{'frm'}->{'multum'};

        # Get an Org object
        my $org = IBEX::Org->new( $self->{msh_site} );

        # Get a DrugDB object
        my $drugDB = IBEX::DrugDB->new( $org );

        # Get arrayref of hashes of possible drug matches based on drug id
        my $drug_array = $drugDB->get_drug_info_by_formulation_id( $drug_id );

        my $drug_ndc = '';

        NDC: foreach my $drug_hash ( @{ $drug_array } ){
       
            if( defined $drug_hash->{'ndc'} ){

                $drug_ndc = $drug_hash->{'ndc'};

                # Try to get the best match possible by matching on brand name
                if ($self->{fields}->{'frm'}->{'drugname'} =~m/$drug_hash->{'brand'}/i ){
                    last NDC;
                }
            }
        }

        $self->{fields}->{'frm'}->{'ndc'} = $drug_ndc;
	}

	if ( $self->{msgtypes}->{ $self->{fields}->{'masterfile'}->{'event'} } eq 'MDC' ) {
		$subref = 'remove_' . $self->{medtypes}->{ $self->{fields}->{'frm'}->{'type'} };
	} else {
		$subref = 'enter_' . $self->{medtypes}->{ $self->{fields}->{'frm'}->{'type'} };
	  }

	$self->{error} = ($formulary_object->$subref(
			$self->{fields}->{'frm'}->{'ndc'},
			$self->{fields}->{'frm'}->{'svc'},
			$self->{fields}->{'frm'}->{'alienkey'}
	) ? 0 : 1);
			
	# Save detailed error message(s) from IBEX::FORMULARY to STDERR
	if ( $self->{error} ) { 
	  my @errors = $formulary_object->errors();
	  foreach my $error ( @errors ) {
	    if ( blessed( $error ) && $error->isa('IBEX::_smart_error') ) {
	      print STDERR (caller(0))[3] . " - " . $error->text() . "\n";
	    } else {
	      print STDERR (caller(0))[3] ." - $error\n"; 
	    }
	  }
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('HASH FIELD VARS',"\tVAR NDC: $self->{fields}->{'frm'}->{'ndc'}",
					"\tVAR SVC: $self->{fields}->{'frm'}->{'svc'}",
					"\tVAR ALIENKEY: $self->{fields}->{'frm'}->{'alienkey'}"
		);

		$self->{trace}->{add}->('ERROR PACKAGE IBEX::FORMULARY',
					'OBJ VAR $self->{error}: '.$self->{error},
					'VAR $subref: '.$subref
		) if ($self->{error} && $subref =~ /^remove/i);

		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	print STDERR (caller(0))[3]." - $error" if $error;
}

sub update_order_defaults {
	my $self  = shift;
	my $count = 0;
	my $results = [];
	my $error   = '';
	my (@mnemoniclist,%queryhash,%olddepts);

	# load query default values
	my $ord_defaults = $self->_query_defaults();

	foreach my $svc (keys %{$ord_defaults}) {push @mnemoniclist, keys %{$ord_defaults->{$svc}};}
	my $order_defaults = IBEX::OE::load_query_info($self->{msh_site}, $self->{ibexdb}, \@mnemoniclist);
	my $instructions = IBEX::OE::load_query_instructions($self->{msh_site}, $self->{ibexdb}, \@mnemoniclist);

	for my $odl ( @{ $self->{fields}->{'query'} } ) {
		my $complete_mnemonic = $odl->{'mnemonic'};
		if ( $self->{options}->{'meditech'}->{'val'} eq 'Y' && $odl->{'screen'} gt ' ' ) {
			$complete_mnemonic = $odl->{'screen'}.'^'.$odl->{'mnemonic'};
		}

		if ( $odl->{'type'} eq 'label' || $odl->{'type'} eq 'instruction' ) {
			my $upd3;
			%queryhash = (
				'site'        => $self->{msh_site},
				'displaytype' => 'instruction',
				'description' => $odl->{'description'},
				'instruction' => $odl->{'description'}
			);

			foreach my $ct3 (keys %{$instructions}){
				$self->{trace}->{add}->("\t\tARRAY VAR: $ct3") if ($self->{trace}->{trace_on});
				my @flds3 = split( /\|/, $ct3 );
				$odl->{'description'} =~ s/\n+/\n/g;
				$odl->{'description'} =~ s/\n/\^/g;
				if($ct3 eq $complete_mnemonic){
					$queryhash{'mnemonic'}=$ct3;
					$upd3 = 1;
				}
			}

			## NO MATCH FOUND -> ADD A NEW FIELD ##
			if ( ! $upd3 ) {
				$queryhash{'mnemonic'}=$complete_mnemonic;
			}
			IBEX::OE::save_query_info($self->{ibexdb},\%queryhash);
		}

		$count++;
		$order_defaults->{ $complete_mnemonic }->{'name'} = $odl->{'description'};
		$odl->{'maxlength'} = '0' unless ( length( $odl->{'maxlength'} ) );
		$order_defaults->{ $complete_mnemonic }->{'max_length'} = $odl->{'maxlength'};
		$order_defaults->{ $complete_mnemonic }->{'javascript'} = $odl->{'javascript'};
		$order_defaults->{ $complete_mnemonic }->{'priority'}   = $count;
		if ($order_defaults->{ $complete_mnemonic }{'type'} eq 'hidden' ) {
			$order_defaults->{ $complete_mnemonic }{'type_options'} = '';      	
		} else {
			if ($odl->{'type'} =~ /:/) {
        			(
        			$order_defaults->{ $complete_mnemonic }->{'type'},
        			$order_defaults->{ $complete_mnemonic }->{'type_options'}
        			) = split(/:/, $odl->{'type'}); 
        		
        			##### SET YESNO CODESET ###########
        			if( $order_defaults->{ $complete_mnemonic }->{'type_options'} eq 'yesno' ){
        				$self->{fields}->{'ordcodes'}->{ $self->{options}->{'TBL-ordcodes'}->{'val'} } = 'yesno';
        				$self->{updateyesnocodes} = 'Y';
        				delete $self->{fields}->{'ordcode'};
        				my @yesno = ('Y|Yes','N|No');
        				my $ctr = 0;
        				foreach (@yesno){
        					my ($code,$desc) = split(/\|/, $_);
        					$self->{fields}->{'ordcode'}->[$ctr]->{'id'} = $code;
        					$self->{fields}->{'ordcode'}->[$ctr]->{'name'} = $desc;	
        					$ctr++;
        				}	
        			}
        		} else {
        			$order_defaults->{ $complete_mnemonic }->{'type'} = $odl->{'type'};
        			$order_defaults->{ $complete_mnemonic }->{'type_options'} = '';
        		  }		 
		 } 
	}

	for my $custom_field ( keys %{$order_defaults} ) {
		next if ( $custom_field =~ /Mnemonic/ );
		my $custom_field_info = $order_defaults->{$custom_field};

		%queryhash = (
			'site'           => $self->{msh_site},
			'mnemonic'       => $custom_field,
			'description'    => $custom_field_info->{'name'},
			'maxlength'      => $custom_field_info->{'max_length'},
			'displaytype'    => $custom_field_info->{'type'},
			'codeset'        => $custom_field_info->{'type_options'},
			'position'       => $custom_field_info->{'priority'},
			'orderspage'     => $custom_field_info->{'orderspage'},
			'ordersonce'     => $custom_field_info->{'display_once'},
			'genderdefaults' => $custom_field_info->{'gender_defaults'},
			'display_on_chart' => $custom_field_info->{'display_on_chart'}
		);
		my $sqlvalues = ();
		$sqlvalues = [$self->{msh_site},$custom_field];
		my $sql = 'SELECT dept FROM query_depts WHERE site =? AND mnemonic = ?';
		
		eval { $results = $self->{'db'}->select_rows($sql,$sqlvalues,'ibex');};		
		$error .= $@."\r\n" if ($@);

		for my $row (@$results) {$olddepts{$custom_field}{$row->{'dept'}} = 1;}
		IBEX::OE::save_query_info($self->{ibexdb},\%queryhash);
		unless (exists $olddepts{$custom_field}{$self->{fields}->{svc}->{department}}) {
			$sqlvalues = ();
			$sqlvalues = [$self->{msh_site}, $custom_field, $self->{fields}->{svc}->{department}];
			my $sql = 'INSERT INTO query_depts (site, mnemonic, dept) VALUES (?,?,?)';
			
			eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};
			$error .= $@."\r\n" if ($@);
		};
	}

	print STDERR (caller(0))[3]." - $error" if $error;
	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

sub update_ord_defaults {
	my $self = shift;
	my $svc  = $self->{service_num};
	my %savedefaultval;
	
	# load query default values
	my $ord_defaults = $self->_query_defaults();

	if ( $self->{options}->{'meditech'}->{'val'} eq 'Y' ) { 
		my @queries = grep /\^/, keys %{$ord_defaults->{$self->{fields}->{svc}->{code}}};
		$self->{trace}->{add}->("\t ord_defaults grep for value: $self->{fields}->{svc}->{code}") if ($self->{trace}->{trace_on});
		%savedefaultval = %{ $ord_defaults->{ $self->{fields}->{'svc'}->{'code'} } };
		for my $code (@queries) {
			if ( $code =~ m/\^/ && $code !~ m/ZZQTY\^/ ) {
				$self->{trace}->{add}->("\t deleted query: $ord_defaults->{$self->{fields}->{svc}->{code}}->$code") if ($self->{trace}->{trace_on});
				delete $ord_defaults->{$self->{fields}->{svc}->{code}}->{$code};
			}
		}
	}

	for my $odl ( @{ $self->{fields}->{'query'} } ) {
		my $complete_mnemonic = $odl->{'mnemonic'};
		if ( $self->{options}->{'meditech'}->{'val'} eq 'Y' && $odl->{'screen'} gt ' ' ) {
			$complete_mnemonic = $odl->{'screen'}.'^'.$odl->{'mnemonic'};
		}
	
		$ord_defaults->{$self->{fields}->{'svc'}->{'code'}}->{$complete_mnemonic}->{service_id}           = $svc;
		$ord_defaults->{$self->{fields}->{'svc'}->{'code'}}->{$complete_mnemonic}->{default_value}        = $savedefaultval{$complete_mnemonic}{default_value} || $odl->{value};
		$ord_defaults->{$self->{fields}->{'svc'}->{'code'}}->{$complete_mnemonic}->{required}             = $odl->{required};
		$ord_defaults->{$self->{fields}->{'svc'}->{'code'}}->{$complete_mnemonic}->{default_value_male}   = $savedefaultval{$complete_mnemonic}{default_value_male}|| $odl->{malevalue};
		$ord_defaults->{$self->{fields}->{'svc'}->{'code'}}->{$complete_mnemonic}->{default_value_female} = $savedefaultval{$complete_mnemonic}{default_value_female}|| $odl->{femalevalue};			
	}

	for my $service_code ( keys %{$ord_defaults} ) {
		for my $custom_field ( keys %{ $ord_defaults->{$service_code} } ) {
			my $ord_info = $ord_defaults->{$service_code}->{$custom_field};
			my %queryhash = (
				'site'          => $self->{msh_site},
				'svccode'       => $service_code,
				'mnemonic'      => $custom_field,
				'defvalue'      => $ord_info->{'default_value'},
				'req'           => $ord_info->{'required'},
				'maledefault'   => $ord_info->{'default_value_male'},
				'femaledefault' => $ord_info->{'default_value_female'}
			);
			IBEX::OE::save_query_defaults($self->{ibexdb},\%queryhash);
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

sub update_order_codes {
	my $self = shift;
	my ($results,$error);
	my $sqlvalues = ();
	my $sql;

	$self->{trace}->{add}->("\t".'VAR $siteconf->{orderentry}: '.$self->{siteconf}->{orderentry} ) if ($self->{trace}->{trace_on});

	if ( substr( $self->{siteconf}->{'orderentry'}, 2, 1 ) eq 'Y' ) {
		$self->{trace}->{add}->("\t".'UPDATING TABLES ONLY: ord_code_set and ord_codes') if ($self->{trace}->{trace_on});
		
		$sqlvalues = [$self->{msh_site}, $self->{fields}->{'ordcodes'}->{'typename'}];
		$sql = 'SELECT typeid FROM ord_code_set WHERE site = ? AND name= ?';
		
		eval { $results = $self->{'db'}->select_rows($sql,$sqlvalues);};
		if ( $@ ) {
			print STDERR __PACKAGE__."::update_ord_codes() SELECT ord_code_set for message: $@\r\n";
			$error .= $@."\r\n";
		}

		my $typeid = $results->[0]->{'typeid'};
		if ( $typeid lt ' ' ) {
			$sqlvalues = ();
			push(@{$sqlvalues},$self->{msh_site});
			push(@{$sqlvalues},$self->{fields}->{'ordcodes'}->{'typename'});
			push(@{$sqlvalues},'A');
			push(@{$sqlvalues},'O');
			push(@{$sqlvalues},$self->{systime});
			push(@{$sqlvalues}, INTERFACE_USER_ID() );
			push(@{$sqlvalues},'');
			push(@{$sqlvalues},0);																					

			$sql = 'INSERT INTO ord_code_set (site,name,status,flag,dateadd,usradd,datechg,usrchg)'.
			          ' VALUES (?,?,?,?,?,?,?,?)';		
			
			eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};
			if ( $@ ) {
				print STDERR __PACKAGE__."::update_ord_codes() INSERT ord_code_set for message: $@\r\n";
				$error .= $@."\r\n";
			}

			eval { $results = $self->{'db'}->exec_sql( 'SELECT @@IDENTITY AS code_type_num');};
			if ( $@ ) {
				print STDERR __PACKAGE__."::update_ord_codes() select Identity for message: $@\r\n";
				$error .= $@."\r\n";
			}

			$typeid = $results->[0]->{'code_type_num'};
		} else {
			$sqlvalues = ();
			push(@{$sqlvalues},$self->{fields}->{'ordcodes'}->{'typename'});
			push(@{$sqlvalues},$self->{systime});
			push(@{$sqlvalues}, INTERFACE_USER_ID() );
			push(@{$sqlvalues},$self->{msh_site});
			push(@{$sqlvalues},$typeid);
																	
			$sql = 'UPDATE ord_code_set SET name = ?,datechg = ?, usrchg = ? WHERE site = ? AND typeid = ?';					
			
			eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
			$error .= $@."\r\n" if ($@);
		}

		if ( $typeid gt ' ' ) {
			if (  $self->{options}->{'meditech'}->{'val'} eq 'Y' )
			{
				$sqlvalues = ();
				$sqlvalues = ['I',$self->{msh_site},$typeid];
				
				$sql = "UPDATE ord_codes SET status = ? WHERE site = ? AND type = ?";					
			
				eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
				$error .= $@."\r\n" if ($@);
							
			}	
			for my $oc ( @{ $self->{fields}->{'ordcode'} } ) {
				
				$sqlvalues = ();
				$sqlvalues = [$self->{msh_site},$typeid, $oc->{'id'}];
				
				$sql = "SELECT id FROM ord_codes WHERE site =  ? AND type = ? AND id = ?";					
			
				eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
				$error .= $@."\r\n" if ($@);

				my $id = $results->[0]->{'id'};

				if ( $id lt ' ' ) {
					$sqlvalues = ();
					push(@{$sqlvalues},$self->{msh_site});
					push(@{$sqlvalues},$oc->{'name'});
					push(@{$sqlvalues},$oc->{'id'});
					push(@{$sqlvalues},$typeid);
					push(@{$sqlvalues},$self->{systime});
					push(@{$sqlvalues}, INTERFACE_USER_ID() );
					push(@{$sqlvalues},'A');
					push(@{$sqlvalues},'O');
					push(@{$sqlvalues},'');
					push(@{$sqlvalues},0);					
					
					$sql = 'INSERT INTO ord_codes (site,name,id,type,dateadd,usradd,status,flag,datechg,usrchg) '.
					       'VALUES (?,?,?,?,?,?,?,?,?,?)';
								
					eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};
					$error .= $@."\r\n" if ($@);
				} else {
					$sqlvalues = ();
					push(@{$sqlvalues},$oc->{'name'});
					push(@{$sqlvalues},$self->{systime});
					push(@{$sqlvalues},'A');					
					push(@{$sqlvalues}, INTERFACE_USER_ID() );
					push(@{$sqlvalues},$self->{msh_site});
					push(@{$sqlvalues},$typeid);
					push(@{$sqlvalues},$id);
								
					$sql = 'UPDATE ord_codes SET name = ?, datechg = ?, status = ?, usrchg = ? '.
                 'WHERE site =? AND type = ? AND id =?';
					
					eval { $results = $self->{'db'}->execute($sql,$sqlvalues);};
					$error .= $@."\r\n" if ($@);
				  }
			}
		}

	} else {
		my $order_codes_file = "$self->{root}inc${IBEX::DIR}$self->{msh_site}${IBEX::DIR}ordercodes.txt";
		$self->{trace}->{add}->("\tUPDATING ORDER_CODES_FILE: $order_codes_file") if ($self->{trace}->{trace_on});

		unless ( open( CODES, $order_codes_file ) ) {
			$self->{logger}->add_info($self->{message_id},'PE_11', $order_codes_file );
			$error = 1;
		}

		unless ( open( TEMPCODES, ">$order_codes_file.tmp" ) ) {
			$self->{logger}->add_info($self->{message_id},'PE_11',$order_codes_file.'.tmp');
			$error = 1;
		}

		while (<CODES>) {
			chomp();
			my ( $code_set, $code, $description, $depend_code_set, $depend_valid_values) = split(/\|/,$_); 
			unless ( $code_set eq $self->{fields}->{'ordcodes'}->{'typename'} ) {
				print TEMPCODES "$code_set|$code|$description|$depend_code_set|$depend_valid_values\n";
			}
		}

		close(CODES);

		for my $oc ( @{ $self->{fields}->{'ordcode'} } ) {
			if ( $oc->{'id'} =~ /[\"\']/ ) {    #"
				$self->{logger}->add_info($self->{message_id},
					'PE_28',
					"$oc->{'id'} $oc->{'name'}"
				);
				$self->{trace}->{add}->('PIE_ERROR_FORBIDDEN_CHAR_IN_ORDER_CODE') if ($self->{trace}->{trace_on});

				next;
			}

			$oc->{'dependvalidvalues'} =~ s/\^+$//;
			$oc->{'dependvalidvalues'} =~ s/\^/:/g;
			print TEMPCODES
				"$self->{fields}->{'ordcodes'}->{'typename'}|",
				"$oc->{'id'}|$oc->{'name'}|$oc->{'dependcodeset'}|",
				"$oc->{'dependvalidvalues'}\n";
		}

		close(TEMPCODES);

		if (! unlink($order_codes_file) ) {
			$self->{trace}->{add}->('ERROR: Failed to delete order codes file - '.$order_codes_file
			) if ($self->{trace}->{trace_on});
		}	
			
		if (! copy("$order_codes_file.tmp", "$order_codes_file") ) {
			$self->{trace}->{add}->('ERROR: Copy failed for order codes temp file - '."$order_codes_file.tmp"
			) if ($self->{trace}->{trace_on});
		}	
	  }

	if ( $error ) {
		$self->{logger}->add_info($self->{message_id},'PE_19');
	} else {
		$self->{logger}->add_info($self->{message_id},'PM_5');
	  }

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

sub clean_up_old_queries {
	my $self    = shift;
	my $results = [];
	my $error   = '';	
	my $sqlvalues = ();
	my $sql;
	my $code = $self->{fields}->{'svc'}->{'code'};
	if ( $code gt ' ' &&
		$self->{options}->{'orddefaults'}->{'val'} eq 'Y') {
		
		my $condition = "WHERE svccode = ?"
			." AND site = ?"
			." AND mnemonic NOT LIKE '%ZZQTY%'";
		if ($self->{options}->{'meditech'}->{'val'} eq 'Y') {
			$condition .= " AND mnemonic LIKE '%^%' ";
		}		
		
		$sqlvalues = [$code,$self->{msh_site}];
		
		$sql = "SELECT * FROM query_defaults $condition";
					
		eval { $results = $self->{'db'}->select_rows($sql,$sqlvalues);};
		$error .= $@."\r\n" if ($@);
		
		if(@{$results}) {
			$sql = "DELETE FROM query_defaults $condition";
			eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
			$error .= $@."\r\n" if ($@);
		}
	}
	print STDERR (caller(0))[3]." - $error" if $error;
}

## Keep original formulary query defaults, don't allow new query to overwrite defaults 
## 
sub _reset_query_defaults {
	my $self    = shift;
	my $heap    = shift;

	my $fields  = $self->{'fields'};
	my $options = $self->{'options'};

	## preserve current settings in the event of error
	##
	my $tmp_svc_status = $fields->{'svc'}->{'status'};
	my $tmp_mapped_svc_status = $heap->{message}->{mapped}->{'svc'}->{'status'};
	
	# meditech is set to 'Y'
  my $code = $fields->{'svc'}->{'department'} . $options->{'mtcodedash'}->{'val'} . $fields->{'svc'}->{'code'};

	if ( $fields->{'masterfile'}->{'event'} eq 'MUP' ) {
		$fields->{'svc'}->{'status'} = 'A';
		$heap->{message}->{mapped}->{'svc'}->{'status'} = 'A';
	}

	my ( $newitems, $olditems, $results ) = ({},{},'');

	foreach my $qry ( @{ $fields->{'query'} } ) {
		$newitems->{$qry->{'screen'}.'^'.$qry->{'mnemonic'}} = 1;
	}
	
  my $sql;
  my $sqlvalues = ();
  $sql = "SELECT mnemonic,defvalue,maledefault,femaledefault FROM query_defaults ".
         "WHERE svccode = ? AND site = ? ".
         "AND mnemonic LIKE '%^%' AND mnemonic NOT LIKE '%ZZQTY%'";
 
  push(@{$sqlvalues},$code);
  push(@{$sqlvalues},$heap->{msh_site});

	eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};
	if ( $@ ) {
		$fields->{'svc'}->{'status'} = $tmp_svc_status;
		$heap->{message}->{mapped}->{'svc'}->{'status'} = $tmp_mapped_svc_status;
		print STDERR __PACKAGE__."::_reset_query_defaults() $@\r\n";
		return undef;
	}

	for my $row ( @{$results} ) {
		$olditems->{$row->{'mnemonic'}} = $row;		
	}

	my $queryfound = 0;

	foreach my $mnm ( sort keys %{$olditems} ) {
		next if ( $newitems->{$mnm} == 1 );
		my $sqlvalues = ();
		$sql = "DELETE FROM query_defaults WHERE svccode = ? AND site = ? AND mnemonic = ?";
		push(@{$sqlvalues},$code);
    push(@{$sqlvalues},$heap->{msh_site});
    push(@{$sqlvalues},$mnm);
 
	  eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};
		if ( $@ && ! $queryfound ) {
			print STDERR __PACKAGE__."::_reset_query_defaults() $@\r\n";
			$queryfound = 1;
		}
	}

	my $ctr = 0;
	foreach my $qry ( @{ $fields->{'query'} } ){
		if ( $olditems->{ $qry->{'screen'}.'^'.$qry->{'mnemonic'} } ) {
			unless( $qry->{'value'} =~ /\S/ ) {
				$qry->{'value'} = $olditems->{$qry->{'screen'}.'^'.$qry->{'mnemonic'}}->{'defvalue'};
				$heap->{message}->{mapped}->{'query'}->[$ctr]->{'value'} = $olditems->{$qry->{'screen'}.'^'.$qry->{'mnemonic'}}->{'defvalue'};
				$fields->{'query'}->[$ctr]->{'value'} = $olditems->{$qry->{'screen'}.'^'.$qry->{'mnemonic'}}->{'defvalue'};				
				$fields->{'query'}->[$ctr]->{'malevalue'} = $olditems->{$qry->{'screen'}.'^'.$qry->{'mnemonic'}}->{'maledefault'};
				$fields->{'query'}->[$ctr]->{'femalevalue'} = $olditems->{$qry->{'screen'}.'^'.$qry->{'mnemonic'}}->{'femaledefault'};				
			}
		}

		$ctr++;
		
		my $sqlvalues = ();
		
		$sql = "SELECT mnemonic FROM query_info WHERE mnemonic = ? AND site = ? ";
		push(@{$sqlvalues},$qry->{'screen'}.'^'.$qry->{'mnemonic'});
		push(@{$sqlvalues},$heap->{msh_site});
		eval {$results = $self->{'db'}->select_rows($sql,$sqlvalues);};

		if ( $@ ) {
			print STDERR __PACKAGE__."::_reset_query_defaults() $@\r\n";
			next;
		}

		unless($qry->{'maxlength'} > 0) { $qry->{'maxlength'} = 0; }

		my $mnm = $results->[0]->{'mnemonic'};

		if ( $mnm =~ /\S/ ) {
			my ( $tp, $codeset ) =  split(/:/, $qry->{'type'});
			
			my $sqlvalues = ();
			$sql = "UPDATE query_info SET description=?, maxlength=?, displaytype=?, codeset=? ".
			       "WHERE mnemonic = ? AND site = ?";
			push(@{$sqlvalues},$qry->{'description'});
			push(@{$sqlvalues},$qry->{'maxlength'});	
			push(@{$sqlvalues},$tp);	
			push(@{$sqlvalues},$codeset);	
			push(@{$sqlvalues},$mnm);	
			push(@{$sqlvalues},$heap->{msh_site});
			
			eval {$results = $self->{'db'}->execute($sql,$sqlvalues);};			
			
			if ( $@ && ! $queryfound ) {
				print STDERR __PACKAGE__."::_reset_query_defaults() $@\r\n";
				$queryfound = 1;
			}
		}
	}
}

## _query_defaults() - getter/setter to set or return current query default settings as hash ref property
##
## Parameters - 2
##   1. object
##   2. hash 
##     a. key: service_code  value: service code value
##
## no return when setting property
##       OR
## returns hash ref when property set
##
sub _query_defaults {
  my ( $self, %args ) = @_;

  ## initialize property 'query_defaults' to hash ref
  unless( exists $self->{ 'query_defaults' } && ref $self->{ 'query_defaults' } eq 'HASH' ) {
    $self->{ 'query_defaults' } = {};
  }

  ## if there is a service_code setting load defaults
  if ( $args{ 'service_code' } =~ /\S/ ) {
      $self->{ 'query_defaults' } = IBEX::OE::load_query_defaults( $self->{ 'msh_site' }, $self->{ 'ibexdb' }, { $args{ 'service_code' } => 1 } );
  }

  return $self->{ 'query_defaults' };
}

1;
