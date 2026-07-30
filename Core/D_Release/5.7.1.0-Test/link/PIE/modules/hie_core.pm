package hie_core;

## HIE Core Module 
## Used for client requests and posts
## to the HIE service defined in the 
## options for the interface
##

use strict;
use POE;
use HIE;
use Config;
use corelib;
use TPED::DB;
use libcore02;
use File::Path;
use XML::XPATH;
use Win32::TieRegistry;
use outbound::CCDBuilder;
use outbound::TN_CDABuilder;

## global package variables
##
my $extension = {};

use constant {
	'FAIL'    => 0,
	'SUCCESS' => 1,
	'DAY_IN_SECONDS' => 86400,
	'CONFIDENTIALITY' => 'urn:uuid:f4f85eac-e6cb-4883-b524-f2705394840f'
}; 

sub new {
	my $class = shift;
	my $heap  = @_[HEAP];
	my $self  = {};

	bless( $self, $class );

	return (ref $self ? $self->_init($heap) : undef); 
}

sub _init {
	my $self = shift;
	my $heap = shift;

	$self->{'db'}         = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{'path'}       = $heap->{'path'};
	$self->{'paths'}      = $heap->{'paths'};
	$self->{'trace'}      = $heap->{'msgtrace'};
	$self->{'logger'}     = $heap->{'logger'};
	$self->{'options'}    = $heap->{'options'};
	$self->{'msh_site'}   = $heap->{'msh_site'};
	$self->{'message_id'} = $heap->{'message_id'} if ($heap->{'message_id'});

	## Tracing is set at this level due to the event loop
	##
	if ($heap->{msgtrace}->{trace_on}) {
		$heap->{'msgtrace'}->{'write'}->((caller(0))[1..3]);
		$heap->{trace_object}->reset_trace();
		$heap->{'message id'} = 'temp_trace';

		if (! $heap->{trace_object}->set_tracefile($heap)) {
			my $now = localtime();
			$self->{trace}->{trace_on}    = 0;
			$heap->{msgtrace}->{trace_on} = 0;
			print STDERR "[$now] Unable to set tracefile for $self->{message_id}\r\n";
		} else { 
			$self->{trace} = $heap->{'msgtrace'};
			$self->{trace}->{trace_on} = 1;
			$self->{logger}->{msgtrace}->{trace_on} = 1;
			$self->{trace}->{add}->("** START OUTBOUND MESSAGE TRACE **");
		  }
	} else {
		$self->{'trace'}->{'trace_on'} = 0;
	  }

	return $self;
}

## Main method called by POE
## all arguments are from $heap reference
##
sub process_message {
	my $self  = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my ($type,$parent_alias)  = (split/\_/,$alias)[0..1];

	my $now      = localtime();
	my $options  = $heap->{'options'};

	## Assign tls and atna options to heap
	## these will be used for arguments in HIE.pm and PrintFormat.pm
	##
	$heap->{'temp'}->{'tls_config'}  = $self->_set_tls_config($heap, $options);
	$heap->{'temp'}->{'atna_config'} = $self->_set_atna_config($heap, $options);

	## What Interface type is processing
	##
	if ( $heap->{'options'}->{'interfacetype'}->{'val'} =~ /^(t|r)/i) {
		my $adtqueue = $parent_alias.'hieadtqueue';

		## Triage and Patient refresh HIE Interface Section
		##
		my $triagefile = shift(@{$heap->{queuefiles}});

		my ($site,$acctnum,$medrec,$patfirstname,$patlastname,$personid) = split/\___/,$triagefile,6;

		## Must have personid, acctnum, $site to create file
		##
		unless($self->_check_args($heap,$site,$acctnum,$personid,$triagefile)) {
			if (scalar(@{$heap->{queuefiles}})) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			}			
			return;
		}

		$heap->{'triagefile'} = $heap->{paths}->{'hieadtqueue'}."\\\\".$triagefile;
		$heap->{'personid'}   = $personid;
		$heap->{'msh_site'}   = $site;
		$heap->{'acctnum'}    = $acctnum;
		$heap->{'medrec'}     = $medrec;
		$heap->{'logger'}->{'siteid'} = $heap->{'msh_site'};

		my $lasttranstime = $self->_get_last_transtime($site,$personid);
		my $directory     = $heap->{'paths'}->{'link'}.${IBEX::DIR}.$heap->{'path'}.${IBEX::DIR}.$site.${IBEX::DIR}.$personid.${IBEX::DIR}.$acctnum.${IBEX::DIR};

		$heap->{'convertto'} = corelib::drug_db( $site );
		$heap->{'directory'} = $directory;

		## Get Documents from HIE repository
		##
		my $result = $self->_get_documents($heap,$options,$personid,$lasttranstime);

		## If there are any ATNA critical errors stop processing
		## A critical error would be a failure from the channel class
		## to return a object.
		##
		if ( exists $self->{'atna_error'} && $self->{'atna_error'} ) {
			if ( $self->{'atna_error_code'} ) {
				$self->_set_sched($alias,$kernel);
				$heap->{'logger'}->add_info($heap->{'outbound_title'},'PE_111','Critical - '.$self->{'atna_error'});
				return;
			} else {
				$heap->{'logger'}->add_info($heap->{'outbound_title'},'PE_111',$self->{'atna_error'});
			  }
		}

		## If no results are returned for patient from query
		## go to next patient to process or reset session scedule run
		##
		if ( ! defined $result || ! scalar(@{$result}) ) {
			## extended logging appears under title entry
			##
			$self->_add_logging($heap->{'outbound_title'},$heap->{'logger'},$personid);

			if ( $heap->{'options'}->{'interfacetype'}->{'val'} =~ /^t/i) {
				corelib::remove_file("$heap->{'triagefile'}");
			}

			if (scalar(@{$heap->{queuefiles}})) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			  }

			return;
		}

		## Add logging entries
		##
		my $logtype = ($options->{'interfacetype'}->{'val'} =~ /^t/i ? ' Triage' : ' Refresh');

		my %other_data = (
			'patient_fname'   => $patfirstname,
			'patient_lname'   => $patlastname,
			'patient_medrec'  => $medrec,
			'patient_acctnum' => $acctnum,
			'message_type'    => uc($heap->{'path'}).$logtype
		);

		my ( $docs_processed, $docids );

		## Counter for all documents retrieved
		##
		$heap->{'docctr'} = 0;

		if (defined $result) {
			my $tmp = [];
			while( my $ref = shift(@{$result}) ) {
				next unless( ref $ref eq 'HASH' );

				$heap->{'docctr'}++;
				$docids .= $ref->{'documentid'}.', ' unless ($docids =~ /$ref->{'documentid'}/i);

				next unless ( $ref->{'docstatus'} );

				unless ( $ref->{'mimetype'} =~ /xml/i ) {
					unless ( $self->_write_alternate_file($ref, $heap) ) {
						print STDERR __PACKAGE__."::process_message() Could not create alternate file\r\n";
					}
					next;
				}

				## confidentiality code restrictions option "ccrestrictions"
				##
				if ( $options->{'ccrestrictions'}->{'val'} =~ /\S/ ) {
					unless ( $self->_check_ccd_restrictions( $options->{'ccrestrictions'}->{'val'}, $ref->{'content'}) ) {
						push(@{$self->{'request_errors'}},{$ref->{'documentid'} => {'doctype' => $ref->{'mimetype'},'error' => 'Document restricted by confidentiality code','msgtype' => 'PM_60'}});
						unless ( $self->_write_restricted_file( $ref->{'documentid'}, $heap ) ) {
							print STDERR __PACKAGE__."::process_message() Could not create confidentiality restricted file\r\n";
						}
						next;
					}
				}

				## Increment documents processed counter
				##
				$docs_processed++;
					
				if ( $heap->{'options'}->{'interfacetype'}->{'val'} =~ /^t/i) {
					corelib::remove_file("$heap->{'triagefile'}");
				}
					
				if ($self->{trace}->{trace_on}) {
					$self->{trace}->{add}->("personid: $personid doctime: $ref->{'doctime'} docid: $ref->{'documentid'}");
				}

				push(@{$tmp},$ref);
			}

			@{$result} = @{$tmp};

		} else {
			if ( $heap->{'options'}->{'interfacetype'}->{'val'} =~ /^t/i) {
				corelib::remove_file("$heap->{'triagefile'}");
			}
		  }

		$docids =~ s/\,\s$//;

		if ( $heap->{'docctr'} ) {
			unless($self->_update_hie_trans($site,$personid)) {
				$heap->{'logger'}->add_info($heap->{'outbound_title'},'PE_111',"Failed to update transaction table for $personid");
			}
		}

		if ($docids) {
			$heap->{'document_results'}->{$personid}      = $result;
			$heap->{'message id'} = $heap->{'message_id'} = $self->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});

			if ($self->{'trace'}->{'trace_on'}) {
				$heap->{'logger'}->add_info($heap->{'message_id'},'PM_60',"Repository Document Ids: [ $docids ] ");
				$self->{'trace'}->{'write'}->((caller(0))[1..3]);
				$self->_rename_trace_file($heap);
			}

			$heap->{'logger'}->update_hl7($heap->{'message_id'}, $heap->{'path'}, \%other_data );
			$heap->{'logger'}->add_info($heap->{'message_id'},'PM_54',"$personid Total Documents Retrieved: $heap->{'docctr'} -- Total Documents Processed: $docs_processed");
			$kernel->post($alias,'transform outbound');
		} else {
			if ($self->{'trace'}->{'trace_on'}) {
				$heap->{'message id'} = $heap->{'message_id'} = $self->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});
				$self->_rename_trace_file($heap);
				$heap->{'logger'}->update_hl7($heap->{'message_id'}, $heap->{'path'}, \%other_data );
				$heap->{'logger'}->add_info($heap->{'message_id'},'PM_60',"NO Documents Found For personID: $personid");
				$self->{'trace'}->{'write'}->((caller(0))[1..3]);
			}

			if ( $heap->{'options'}->{'interfacetype'}->{'val'} =~ /^t/i) {
				unless ($self->{'trace'}->{'trace_on'}) {
					$heap->{'message id'} = $heap->{'message_id'} = $self->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});
					$heap->{'logger'}->update_hl7($heap->{'message_id'}, $heap->{'path'}, \%other_data );
					$heap->{'logger'}->add_info($heap->{'message_id'},'PM_60',"NO Documents Found For personID: $personid");
				}
				corelib::remove_file("$heap->{'triagefile'}");
			}

			if ($self->{'trace'}->{'trace_on'}) {
				$self->{trace}->{write}->((caller(0))[1..3]);
			}

			if (scalar(@{$heap->{queuefiles}})) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			  }

		  }

		## Extended logging for patient request errors from HIE class
		##
		$self->_add_logging($heap->{'message_id'},$heap->{'logger'},$personid);

		return;
	}

	## Update HIE repository/registry
	##
	if ( $heap->{'options'}->{'interfacetype'}->{'val'} =~ /^u/i ) {
		## Update HIE Interface Section
		##
		## Queuefiles is different for update the
		## array is of hash refs like this [] = {site#} = [ibex#, ibex#]
		##
		($heap->{'msh_site'},my $currentibex) = each(%{shift(@{$heap->{queuefiles}})});

		$heap->{'current_ibex'}       = $currentibex;
		$heap->{'logger'}->{'siteid'} = $heap->{'msh_site'};
	
		my $patinfo         = $self->_get_patinfo($currentibex);
		my $queuefile       = "$heap->{queuelist}->{queue}\\\\$heap->{'msh_site'}\\\\$currentibex";
		$heap->{'personid'} = $patinfo->{'person'};

		$heap->{'temp'}->{'pix_list'} = $self->_get_pix_list($patinfo->{'person'},$heap->{'msh_site'});

		unless (exists $patinfo->{'person'} && $patinfo->{'person'} =~ /\S/) {
			if ($self->{trace}->{trace_on}) {
				my $identifier = ($patinfo->{'medrec'} || $patinfo->{'acctnum'})?
					"medrec $patinfo->{'medrec'} acctnum $patinfo->{'acctnum'} of site $heap->{'msh_site'}" :
					"PulseCheck id $heap->{'current_ibex'} of site $heap->{'msh_site'}";
				$self->{trace}->{add}->("ERROR: personID is missing for patient with $identifier");
				print STDERR "[$now] ERROR: personID is missing for patient with $identifier\r\n";
				$self->{trace}->{write}->((caller(0))[1..3]);
			}

			if ( scalar(@{$heap->{queuefiles}}) ) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			  }

			return;
		}

		## Keep ibex file for 3 days of time then purge
		##
		my $days_to_keep_ibex = ($options->{'ibexdel'}->{'val'} =~ /\d+/ ? $options->{'ibexdel'}->{'val'} : 3);
		unless( (time() - (stat("$queuefile"))[9]) < ($days_to_keep_ibex * DAY_IN_SECONDS ) ) {
			my $error = "Unable to process person: $patinfo->{'person'} - medrec: $patinfo->{'medrec'} - acctnum: $patinfo->{'acctnum'} queue file was older than $days_to_keep_ibex day(s)";
			print STDERR "$error \n";
			corelib::remove_file("$queuefile");

			if ( scalar(@{$heap->{queuefiles}}) ) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			  }

			return;
		}
	
		my @missing_fields = ();
		foreach my $field ('lname', 'dob', 'gender') {
			if ($patinfo->{$field} !~ /\S/) {
				push @missing_fields, $field;
			}
		}
		if (scalar(@missing_fields)) {
			my $missing_fields_info = sprintf "missing '%s' for Person %s",
				join("', '", @missing_fields), $patinfo->{'person'};
			print STDERR "[$now] ERROR: $missing_fields_info\r\n";			

			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("ERROR: $missing_fields_info");				
				$self->{trace}->{write}->((caller(0))[1..3]);
			}
			
			if ( scalar(@{$heap->{queuefiles}}) ) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			}

			return;
		}			
		my %other_data = (
			'patient_fname'   => $patinfo->{'fname'},
			'patient_lname'   => $patinfo->{'lname'},
			'patient_medrec'  => $patinfo->{'medrec'},
			'patient_acctnum' => $patinfo->{'acctnum'},
			'message_type'    => uc($heap->{'path'}).' Update'
		);

		$heap->{'message id'} = $heap->{'message_id'} = $self->{'message_id'} = $heap->{logger}->add_hl7('',$heap->{'path'});
		$heap->{'logger'}->update_hl7($heap->{'message_id'}, $heap->{'path'}, \%other_data );

		if ($self->{trace}->{trace_on}) {
			$self->_rename_trace_file($heap);
		}

		## Get the metadata and xml content
		##
		unless($self->_get_source_settings($heap,$currentibex,$options,$patinfo)) {
			## CCDBuilder returned empty results
			##
			$heap->{'logger'}->add_info($heap->{'message_id'},'PM_60',"NO CCD/CDA Content for Person: $patinfo->{'person'} removed from queue");

			## Remove queue file
			##
			corelib::remove_file("$queuefile");

			if (scalar(@{$heap->{queuefiles}})) {
				$kernel->post($alias,'process outbound');
			} else {
				$self->_set_sched($alias,$kernel);
			}
			return;
		}

		$heap->{'logger'}->update_hl7($heap->{'message_id'}, $heap->{'path'}, {'raw_message' => $heap->{'xmlcontent'}} );

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("yielding to transform");
			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		$kernel->post($alias,'transform outbound');

		return;
	}

	$self->_set_sched($alias,$kernel);
}

## This is main core method for retrieving data
## it will use the HIE module for the HIE service 
## request
##
## 2 arguments both required
##
## personid
## heap
##
## returns array ref of hash refs 
## 	each hash ref is either undef which is a failure
##	or docidtime with xmlcontent value
##
sub _get_source_settings {
	my $self    = shift;
	my $heap    = shift;
	my $ibex    = shift;
	my $options = shift;
	my $patinfo = shift;

	## Person ID is what all requests are based on
	##
	my $args = {
		    'heap'        => $heap,
		    'ibex'        => $ibex,
		    'patid'       => $patinfo->{'person'},
		    'options'     => $options,
		    'patinfo'     => $patinfo,
		    'multi_pix'   => 0,
		    'tls_config'  => $heap->{'temp'}->{'tls_config'},
		    'atna_config' => $heap->{'temp'}->{'atna_config'}
	};

	if (defined $heap->{'temp'}->{'pix_list'} && scalar(@{$heap->{'temp'}->{'pix_list'}}) ) {
		$args->{'multi_pix'} = 1;
	}

	## Is confidentiality in noderepmap hash, if so then this is a fixed configuration
	## If it is not then we generate a dynamic confidentiality rule here to be used.
	## The core level will have to delete the rule since it is stored on
	## the heap.  The map rule has a name attribute that must be set to "confidential"
	##
	my $delete_conf_flag = 0;

	unless ( exists $heap->{'noderepmap'}->{${\CONFIDENTIALITY}} ) {
		$self->_add_confidentiality_rule($heap,$patinfo);
		$delete_conf_flag = 1;
	}

	my $hie_object = HIE->new( {
		    	 	  'paths'       => $heap->{'paths'},
		    	 	  'options'     => $heap->{'options'},
		    	 	  'tls_config'  => $heap->{'temp'}->{'tls_config'},
		    	 	  'atna_config' => $heap->{'temp'}->{'atna_config'}
	} );

	## Sets two keys off constructor 
	## 	provider_metadata     - whats used for repository action
	## 	provider_content_type - reassign from constructor to heap content header for router
	##
	$heap->{'provider_metadata'}     = $hie_object->request($args);
	$heap->{'provider_content_type'} = $hie_object->{'provider_content_type'};

	## Delete the rule if it was adhoc created
	##
	unless ( $delete_conf_flag ) {
		$self->_delete_confidentiality_rule($heap);
	}

	## set confidentiality coding scheme values
	##
	$self->_set_confidentiality_code_values($heap);
	
	## Gets xml data from ccdbuilder 
	## 	xmlcontent - i.e. CCD xml build
	##
	my $ccd_object = (exists $heap->{'options'}->{'doctypes'} && 
			  $heap->{'options'}->{'doctypes'}->{'val'} =~ /CDA/i ?
			  TN_CDABuilder->new($heap) : CCDBuilder->new($heap));
	
	$heap->{'xmlcontent'} = $self->_strip_xml_chars( $ccd_object->process_ccd($heap,$ibex) );

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("## ".uc($heap->{'path'})." CONTENT ##\n");
		$self->{trace}->{add}->("$heap->{'xmlcontent'}\n");
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return (defined $heap->{'xmlcontent'} && defined $heap->{'provider_metadata'} ? SUCCESS : FAIL);
}

## _add_confidentiality_rule() - adds adhoc rule
##
## parameters 3
##	1. object
##	2. heap
##	3. patient info hash 
##
## no return
##
sub _add_confidentiality_rule {
	my $self = shift;
	my $heap = shift;
	my $patinfo = shift;

	## Get R - restricted or N - Normal
	##
	my $confidentiality_code = ( exists $patinfo->{'withdraw'} && $patinfo->{'withdraw'} =~ /\S/ ? 
				     $patinfo->{'withdraw'} =~ /y/i ? 'R' : 'N' : 'N' );

	## Get affinity domain published
	##
	my $codescheme_value;
	for my $rule (@{$heap->{'noderep rules'}->{$heap->{'path'}}->{'noderep'}}) {
		if ( $rule->{'codingscheme'}->{'name'} =~ /confidential/i ) {
			$codescheme_value = $rule->{'codingscheme'}->{'val'};
			last;
		}
	}
	
	## create confidentiality noderep map rule
	##
	my $rule =  {
		'noderepcode' => $confidentiality_code,
		'idtype' => 'docid',
		'codingscheme' => {
			'name' => 'Confidential',
			'val'  => $codescheme_value
		},
		'classscheme' => {
			'val' => ${\CONFIDENTIALITY}
		},
		'type'    => 'noderep',
		'section' => 'extrinsic',
		'description' => 'Affinity Domain Codes',
		'display' => {
			'val' => ( $confidentiality_code =~ /r/i ? 'Restricted' : 'Normal' )
		}
	};

	## Add rule to noderep rules and also to noderepmap hash
	##
	push(@{$heap->{'noderep rules'}->{$heap->{'path'}}->{'noderep'}},$rule);
	$heap->{'noderepmap'}->{${\CONFIDENTIALITY}} = $rule;

}


## _delete_confidentiality_rule() - deletes adhoc rule
## parameters 2
##	1. object
##	2. heap
##
## no return
##
sub _delete_confidentiality_rule {
	my $self = shift;
	my $heap = shift;

	## delete from noderepmap hash
	##
	delete $heap->{'noderepmap'}->{${\CONFIDENTIALITY}};

	## Loop through rules and delete new confidentiality rule
	##
	my @tmp;
	for my $rule (@{$heap->{'noderep rules'}->{$heap->{'path'}}->{'noderep'}}) {
		next if ( $rule->{'classcheme'}->{'val'} eq ${\CONFIDENTIALITY} );
		push(@tmp,$rule);
	}
	$heap->{'noderep rules'}->{$heap->{'path'}}->{'noderep'} = \@tmp;
}

## Get confidentiality coding system 
## i.e. HL7, SNOMED or LOINC are examples
## Value can be in OID form or a symbolic
## name like 'LOINC'.  The value is contained
## in a noderep map rule.
##
sub _set_confidentiality_code_values {
	my $self = shift;
	my $heap = shift;

	my $return_code = {};

	## Classification Scheme UUID
	##
	my $uuid = 'urn:uuid:f4f85eac-e6cb-4883-b524-f2705394840f';

	## Find confidentiality rule
	##
	for my $rule (@{$heap->{'noderep rules'}->{$heap->{'path'}}->{'noderep'}}) {	
		if ( $rule->{'classscheme'}->{'val'} eq "$uuid" ) {
			$heap->{'confidentiality_oid_code'}         = $rule->{'codingscheme'}->{'val'};
			$heap->{'confidentiality_code_system_name'} = $rule->{'codingscheme'}->{'name'};
			last;
		}
	}

	return $return_code;
}


## Get personid from PAT
## Used by update interface
##
sub _get_patinfo {
	my $self = shift;
	my $ibex = shift;
	my $patinfo;

	eval {$patinfo = $self->{'db'}->exec_sql(
			"SELECT person,fname,mname,lname,dob,gender,acctnum,medrec,ibex,withdraw ".
			"FROM pat WHERE ibex = '$ibex'",'ibex')->[0];
	};
	## If no pat table data select from history
	##
	unless(exists $patinfo->{'ibex'} && $patinfo->{'ibex'} =~ /\S/) {
		eval {$patinfo = $self->{'db'}->exec_sql(
			"SELECT person,fname,mname,lname,dob,gender,acctnum,medrec,ibex,withdraw ".
			"FROM hst WHERE ibex = '$ibex'",'ibex')->[0];
		};
	}

	if (exists $patinfo->{'medrec'} && $patinfo->{'medrec'} =~ /\S/) {
		eval {$patinfo->{'addressinfo'} = $self->{'db'}->exec_sql(
			"SELECT addr1,city,state,zip FROM adr WHERE medrec = '$patinfo->{'medrec'}'")->[0];

		};
	}
	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
	}

	return $patinfo;
}

## two arguments
## 
sub _update_hie_trans {
	my $self   = shift;
	my $site   = shift;
	my $person = shift;
	my $cttime = $self->_get_current_ntp();
	my $result;
	$person =~ s/\'/\'\'/g;

	## Does this patient and site already exist
	##
	eval {$result = $self->{'db'}->exec_sql(
			"SELECT last_transtime FROM hie_trans ".
			"WHERE person = '$person' AND site = '$site'",'touchpoint')->[0]->{'last_transtime'};
	};

	if ($result =~ /\S/ && length($result) == 14) {
		eval {$result = $self->{'db'}->exec_sql(
			"UPDATE hie_trans SET last_transtime = '$cttime' ".
			"WHERE person = '$person' AND site = '$site'",'touchpoint');
		};
	} else {
		eval {$result = $self->{'db'}->exec_sql(
			"INSERT INTO hie_trans (person, site, last_transtime) ".
			"VALUES ('$person', '$site', '$cttime')",'touchpoint');
	  	};
	  }

	if ($@ || $self->{'db'}->Error()) {
		my $now = localtime();
		print STDERR (caller(0))[3]." - $@\r\n"."[$now] Failed to update hie_trans for person:$person - site:$site - cttime:$cttime\r\n";
		return FAIL;
	}

	return SUCCESS;
}

## This is the method for getting metadata
## It will call the HIE module for and get
##
## Returns
##    metadata setting 
##    xml string setting 
##	*Both are referenced by heap 
##	$heap->{'metadata'}; 
##	$heap->{'xmlcontent'};
## 
## 2 arguments both required
##
## personid
## heap
##
sub _get_documents {
	my $self = shift;
	my $heap     = shift;
	my $options  = shift;
	my $personid = shift;
	my $lasttime = shift;

	## Person ID is what all requests are based on
	##
	my $results    = [];
	my $hie_object = HIE->new( {
		    	 	  'paths'       => $heap->{'paths'},
		    	 	  'options'     => $heap->{'options'},
		    	 	  'tls_config'  => $heap->{'temp'}->{'tls_config'},
		    	 	  'atna_config' => $heap->{'temp'}->{'atna_config'}
	} );

	## Account for person ID to be associcated with multiple OIDS
	## this is a hash with key of personid and array of hashes with pixid 
	## pointing to the OID domain val
	##
	my $pix_list      = $self->_get_pix_list($personid,$heap->{'msh_site'});
	my $tmp_idtype    = $options->{'idtype'}->{'val'};
	my $tmp_namespace = $options->{'namespace'}->{'val'};

	if (defined $pix_list) {
		$heap->{'temp'}->{'pixlist'} = $pix_list;

		for my $pix (@{$pix_list}) {
			$pix->{'domain'} =~ s/\&amp\;/&/gi;
			my @elements = split(/\&/,$pix->{'domain'});
			if ($options->{'pixnamespaceid'}->{'val'} eq 'Y' ) {
				$options->{'namespace'}->{'val'} = $elements[0];
			}
			$options->{'idtype'}->{'val'} = $elements[1];
			
			if ( $hie_object->atna_error() ) {
				$self->{'atna_error'}      = $hie_object->atna_error();
				$self->{'atna_error_code'} = $hie_object->atna_error_code();

				## If there is a "atna_error_code" setting it means
				## there was a critical failure, the channel object could
				## not be created therefore all processing stops
				##
				return undef;
			}

			my $return = $self->_init_request($hie_object,$heap,$options,$personid,$lasttime,$pix->{'pixid'});

			if (defined $results) {
				map{push(@{$results},$_)}@{$return};
			}
		}

		$options->{'idtype'}->{'val'}    = $tmp_idtype;
		$options->{'namespace'}->{'val'} = $tmp_namespace;		
	} else {
		if ( $hie_object->atna_error() ) {
			$self->{'atna_error'}      = $hie_object->atna_error();
			$self->{'atna_error_code'} = $hie_object->atna_error_code();

			## If there is a "atna_error_code" setting it means
			## there was a critical failure, the channel object could
			## not be created therefore all processing stops
			##
			return undef;
		}
		$results = $self->_init_request($hie_object,$heap,$options,$personid,$lasttime);
	  }

	## Add XCA errors to logger interface title
	##
	if ($options->{'endpoints'}->{'val'} =~ /xca/i &&
	    exists $hie_object->{'xca_errors'}               &&
	    scalar(@{$hie_object->{'xca_errors'}}) ) {
	    	for my $xca_error ( @{$hie_object->{'xca_errors'}} ) {
			$heap->{'logger'}->add_info($heap->{'outbound_title'},'PE_111',"XCA - $xca_error");
		}
	}

	## Array list of xml HIE file content
	##
	return $results;
}

sub _init_request {
	my $self       = shift;
	my $hie_object = shift;
	my $heap       = shift;
	my $options    = shift;
	my $personid   = shift;
	my $lasttime   = shift;
	my $pixid      = shift;

	my $person  = ( $pixid =~ /\S/ ? $pixid : $personid );
	my $results = [];

	eval {
		my $args = {
			 'patid'       => $person,
			 'options'     => $options,
			 'heap'        => $heap,
			 'lastreqtime' => $lasttime,
		    	 'tls_config'  => $heap->{'temp'}->{'tls_config'},
		    	 'atna_config' => $heap->{'temp'}->{'atna_config'}
		};
		## Do local repository first
		##
		if ($options->{'endpoints'}->{'val'} =~ /local/i) {
			$results = $hie_object->request($args);
		}

		## Do XCA gateway
		##
		if ($options->{'endpoints'}->{'val'} =~ /xca/i) {
			$args->{'xca'} = 1;
			my $return = $hie_object->request($args);
			if (defined $return) {
				for my $ref (@{$return}) {
					push(@{$results},$ref);
				}
			}
		}

		## Re-assign error array off hie_core object for log viewer reporting
		##
		$self->{'request_errors'} = $hie_object->{'request_errors'};
	};

	if ($@) {
		print STDERR __PACKAGE__."::_init_request() Failed for personid: $person $@\r\n";
		return undef;
	}

	return $results;
}

## Used to get a list of domain/pix IDS for person ID
##
sub _get_pix_list {
	my $self = shift;
	my $pid  = shift;
	my $site = shift;
	my $res;

	eval {$res = $self->{'db'}->exec_sql(
		"SELECT pixid,domain FROM pix_domain WHERE person = '$pid' AND site = '$site'");
	};
	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
		return undef;
	}
	
	return (scalar(keys %{$res->[0]}) ? $res : undef); 
}

## Must have personid, acctnum, $site to create file
##
sub _check_args {
	my $self       = shift;
	my $heap       = shift;
	my $site       = shift;
	my $acctnum    = shift;
	my $personid   = shift;
	my $triagefile = shift;

	unless($site =~ /\d+/ && $acctnum =~ /\S/ && $personid =~ /\S/) {
		my $now   = localtime();	
		my $error = "ERROR - HIE $heap->{'path'} Failed to process file $triagefile missing value from ADT triage message for ";
		if ($site !~ /\d+/) {
			$error .= '- SITE'; 
		}
		if ($acctnum !~ /\S/) {
			$error .= '- ACCOUNT NUMBER'; 
		}
		if ($personid !~ /\S/) {
			$error .= '- PERSON ID'; 
		}

		print STDERR "[$now] $error\r\n";

		return FAIL;
	}

	return SUCCESS;
}


## Returns current time from server
## Server should be synchronized with NTP 
##
sub _get_current_ntp {
	my ($ss,$mn,$hh,$dd,$mm,$yy,undef,undef,undef) = localtime();
	return sprintf("%04d%02d%02d%02d%02d%02d",$yy+1900,$mm+1,$dd,$hh,$mn,$ss);
}

## Queries hie_trans table for last transaction
## time for this particular patient id
##
sub _get_last_transtime {
	my $self  = shift;
	my $site  = shift;
	my $patid = shift;
	my $transtime;

	eval {$transtime = $self->{'db'}->exec_sql(
			"select last_transtime from hie_trans ".
			"WHERE person = '$patid' AND site = $site",'touchpoint')->[0]->{'last_transtime'};
	};
	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
		return undef;
	}

	return ($transtime =~ /\S/ ? $transtime : 0)
}

## Either no more patients to process or 
## error was encounter so reset interface
## for next interval
##
sub _set_sched {
	my $self   = shift;
	my $alias  = shift;
	my $kernel = shift;

	$kernel->post($alias,'schedule');

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Yielding To Schedule for $alias");
		$self->{trace}->{add}->("-- END TRACE MESSAGE --");
		$self->{trace}->{write}->((caller(0))[1..3]);
		$self->{trace}->{reset_trace}->();
	}

	return;
}

## Used from triage and refresh to add
## log messages to the log viewer 
##
sub _add_logging {
	my $self      = shift;
	my $msgid     = shift;
	my $logger    = shift; 
	my $personid  = shift;

	for my $item (@{$self->{'request_errors'}}) {
		next unless (ref $item eq 'HASH');
		for my $docid (keys %{$item}) {
			my $type    = $item->{$docid}->{'doctype'};
			my $error   = $item->{$docid}->{'error'};
			next unless ( defined $error );
			my $msgtype = ( exists $item->{$docid}->{'msgtype'} ? $item->{$docid}->{'msgtype'} : 'PE_111' );

			## This accounts for errors without a document id
			## this would be errors for findSubmissionSets
			##
			$docid = '' unless($docid);

			my $error_msg = "personid: $personid ";
			$error_msg .= "docid: $docid " if ( $docid );
			$error_msg .= "mimeType: $type " if ( $type =~ /\S/ );
			$error_msg .= $error;

			$logger->add_info($msgid,$msgtype,"$error_msg");
		}
	}
}

## removes all carriage return x0D, line feed x0A and multiple spaces from xml content
##
## 1. object
## 2. xml
##
## returns xml without multiple spaces and line feeds
##
sub _strip_xml_chars {
	my ( $self, $xml ) = @_;

	$xml =~ s/\x0D|\x0A/ /g;
	$xml =~ s/>\s+</></g;
	$xml =~ s/\s+/ /g;

	return $xml;
}

## The reason for this is that the message id is the main
## part of the trace file name.  The message id is not known
## until a entry is made which is why there is a trace temp file
## used to gather information up to the point of the message id 
## creation.  Once we have the message id we can rename the trace
## file.
##
## _rename_trace_file()
##
## parameters - 2
##	1. object
##	2. heap 
## calls pie_trace.pm method to rename temp file to correct filename
##
sub _rename_trace_file {
	my $self = shift;
	my $heap = shift;
	my $newname = $heap->{path}.'_'.$heap->{'message id'}.'_'.$heap->{'instance_id'};
	eval {
		$heap->{trace_object}->rename_tracefile($heap,$newname);
	};
}

## creates hash key/values for ATNA::Channel parameters 
##
## parameters 3
##	1. object
##	2. $heap (POE Session HEAP hash)
##	3. $options (XML Config interface options)
##
## returns hash ref
##
sub _set_atna_config {
	my $self    = shift;
	my $heap    = shift;
	my $options = shift;

	my $config = {};

	## Options from the XML configuration used to 
	## populate argument key/values for ATNA setup
	##
	if ($options->{'atnaenabled'}->{'val'} =~ /^y/i ) {
		$config = {
			'siteid'              => $heap->{'siteconfall'}->{$heap->{'msh_site'}}->{'name'},
			'password'            => $options->{'password'}->{'val'},
			'atnaport'            => $options->{'atnaport'}->{'val'},
			'locationid'          => $heap->{'siteconfall'}->{$heap->{'msh_site'}}->{'name'},
			'atnaenabled'         => $options->{'atnaenabled'}->{'val'},
			'atnaprotocol'        => $options->{'atnaprotocol'}->{'val'},
			'atnacachepath'       => $options->{'atnacachepath'}->{'val'},
			'atnatlscafile'       => $options->{'atnatlscafile'}->{'val'},
			'atnarepository'      => $options->{'atnarepository'}->{'val'},
			'atnatlsversion'      => $options->{'atnatlsversion'}->{'val'},
			'atnatlskeyfile'      => $options->{'atnatlskeyfile'}->{'val'},
			'atnatlsciphers'      => $options->{'atnatlscipher'}->{'val'},
			'atnatlscertfile'     => $options->{'atnatlscertfile'}->{'val'},
			'atnatlsusecertfiles' => $options->{'atnatlsusecertfiles'}->{'val'}
		};
	}

	return $config;
}

## Moved from HIE.pm, creates hash key/values for TLS arguments
##
## parameters 2
##	1. object
##	3. $options (XML Config interface options)
##
## returns hash ref
##
sub _set_tls_config {
	my $self    = shift;
	my $heap    = shift;
	my $options = shift;

	my $config = {};

	## Options from the XML configuration used to 
	## populate argument key/values for TLS setup
	##
	if ($options->{'protocol'}->{'val'} =~ /https/i ) {
		$config->{'tlsenabled'} = 'YES';
	
		my $xcaquery = ( $options->{'endpoints'}->{'val'} =~ /xca/i ? 1 : 0 );

		my $epkey    = ( exists $options->{'xdsquerytype'}          &&
				 $options->{'xdsquerytype'}->{'val'} =~ /\S/ ? 
				 'registry' : 'repository' ); 

		## Use Global Certificate settings or 
		## Individual settings for TLS connections
		##
		my $endpoint = ($options->{'certificateusage'}->{'val'} =~ /g/i ? 'global' : '');

		unless( $endpoint  =~ /global/i) {
			$endpoint  = ($xcaquery ? 'xca' : 'xds');
			$endpoint .= ($epkey =~ /^reg/ ? 'reg' : 'rep');
		}

		$config->{'tlsendpoint'} = $endpoint;

		## Only use if certificates have been supplied
		##	
		if ( $options->{$endpoint.'tlsusecertfiles'}->{'val'} =~ /^y/i || 
		   ( $endpoint =~ /global/i && $options->{'gloabaltlsusecertfiles'}->{'val'} =~ /y/i ) ) {
			$config->{'tlsversion'}  = $options->{$endpoint.'tlsversion'}->{'val'};
			$config->{'tlscipher'}   = $options->{$endpoint.'tlscipher'}->{'val'};
			$config->{'usecert'}     = 1;
			$config->{'tlscafile'}   = $options->{$endpoint.'tlscafile'}->{'val'};
			$config->{'tlskeyfile'}  = $options->{$endpoint.'tlskeyfile'}->{'val'};
			$config->{'tlscertfile'} = $options->{$endpoint.'tlscertfile'}->{'val'};
			$config->{'password'}    = $options->{'password'}->{'val'};
			$config->{'verifymode'}  = 1;
		}

		$config->{'perlsitelib'} = $heap->{'paths'}->{'perlsitelib'};
	}

	return $config;
}

## Parameters 3
##	1. object
##	2. document hash (keys)
##		content
##		mimetype
##		documentid
##	3. heap POE hash ref 
##
## return boolean
##	1. success 1
##	2. failed  0
##
sub _write_alternate_file {
	my ( $self, $fileinfo, $heap ) = @_;

	my $ext = $self->_get_extension( $fileinfo->{'mimetype'} );

	unless($ext) {
		print STDERR __PACKAGE__."::_write_alternate_file() -- Alternate File mimeType $fileinfo->{'mimetype'} has no defined file extension in registry\r\n";
		return FAIL;
	}

	## File directory and name
	##
	my $file_path = "$heap->{'paths'}->{'link'}\\ccd\\$heap->{'msh_site'}\\$heap->{'personid'}\\$heap->{'acctnum'}\\";
	my $file_name = $fileinfo->{'documentid'}.'.'.$ext;
	eval{mkpath("$file_path")};
	if ($@) { 
		print STDERR __PACKAGE__."::_write_alternate_file() $@ $!\r\n";
		return FAIL;
	}

	unless ( open(OUT,">$file_path\\$file_name") ) {
		print STDERR __PACKAGE__."::_write_alternate_file() -- Alternate File Type - Failed to open file $file_path $!\r\n";
		return FAIL;
	}

	binmode OUT;
	print OUT $fileinfo->{'content'};
	close OUT;

	return SUCCESS;	
}

## Parameters 2
##	1. object
##	2. mime/type 
##
## returns ( file extension )
##
sub _get_extension {
	my ($self, $mime_type) = @_;
    
	if ($mime_type && (! exists $extension->{$mime_type})) {
		my $key = $Registry->{"HKEY_CLASSES_ROOT\\MIME\\Database\\Content Type\\$mime_type"};
		if ($key) {
			$extension->{$mime_type} = $key->{'Extension'};
			$extension->{$mime_type} =~ tr/\.//d;
		} else {
			return FAIL;
		  }
	}

	return $extension->{$mime_type}; 
}

## Parses ccd/cda confidentiality code and
## validates code against ccrestriction option
##
## parameters 2
##	1. object
##	2. cc restrictions list
##	3. xml contents
##
## returns boolean
##	1. TRUE  1
##	2. FALSE 0
##
sub _check_ccd_restrictions {
	my $self    = shift;
	my $cc_list = shift;
	my $xml     = shift;

	## xpath to confidentiality node
	##
	my $xpath  = '/ClinicalDocument/confidentialityCode/';

	my $parser_obj = $self->_get_xpath_parser($xml);

	unless(defined $parser_obj) {
		print STDERR __PACKAGE__."::_check_ccd_restrictions() xpath object request failed\r\n";
		return FAIL;
	}

	my $cc_code;

	eval {$cc_code = lc($parser_obj->find("$xpath/\@code")->string_value);};

	if ( $@ ) {
		print STDERR __PACKAGE__."::_check_ccd_restrictions() $@\r\n";
		return FAIL;
	}

	## N is Normal
	##
	unless ( $cc_code eq 'n' ) {
		for my $restrict_code ( split/\||\,/,$cc_list ) {
			$restrict_code =~ s/\s+//;
			return FAIL if ( $cc_code eq lc($restrict_code) );
		}
	}

	return SUCCESS;
}

## parameters 2
##	1. object
##	2. xml content
##
## returns
##	failure - undef
##	success - XML::XPath parser object
##
sub _get_xpath_parser {
	my $self = shift;
	my $xml  = shift;

	my $parser;

	eval{
		$parser = XML::XPath->new(xml => $xml);
	};

	if ($@) {
		print STDERR __PACKAGE__."::_get_xpath_parser() failed to create xpath object $@\r\n";
		return undef;	
	}

	return $parser;
}

## Parameters 3
##	1. object
##	2. document id (name)
##	3. heap hash ref 
##
## return boolean
##	1. success 1
##	2. failed  0
##
sub _write_restricted_file {
	my ( $self, $docid, $heap ) = @_;

	## File directory and name
	##
	my $file_path = "$heap->{'paths'}->{'link'}\\ccd\\$heap->{'msh_site'}\\$heap->{'personid'}\\$heap->{'acctnum'}";
	my $file_name = "$docid\.txt";

	unless( -d "$file_path" ) {
		eval{mkpath("$file_path")};
		if ($@) { 
			print STDERR __PACKAGE__."::_write_restricted_file() $@ $!\r\n";
			return FAIL;
		}
	}

	unless ( open(OUT,">$file_path\\$file_name") ) {
		print STDERR __PACKAGE__."::_write_restricted_file() Restricted File Type - Failed to open replacement file $file_path\\$file_name $!\r\n";
		return FAIL;
	}

	print OUT "Document Contents Restricted By Confidentiality";
	close OUT;

	return SUCCESS;	
}

1;
