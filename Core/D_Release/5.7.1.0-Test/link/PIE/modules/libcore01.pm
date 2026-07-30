## This is a common library module used by all
## PIE core modules
##
BEGIN {
	use Win32;
	Win32::GetFullPathName($0) =~ /^(.*)\\+/;
	push @INC,$1;
	my $root = $1;
	$root =~ s/\\root$//;
	push @INC, $root."\\link\\pie", $root."\\link\\pie\\modules", $root."\\link\\pie\\TPED";
}

package PIE::CORELIBS;

use strict;
use lib41;
use Config;
use corelib;
use TPED::DB;
use File::Path;
use File::Spec;

use constant {
    YES => 1,
    NO  => 0,
    FAILED  => 0,
    SUCCESS => 1,
    ORD_DIRECTORY => 'ord',
    SLASHES_SUB_DIRECTORIES => [ qw{ord alg ins} ],
};

sub new {
	my $class  = shift;
	my $self   = {};

	bless($self,$class);

	$self->{__PACKAGE__} = (caller(0))[0];

	ref($self) ? $self: undef;
}

sub process_options {
	my $self  = shift;
	my $heap  = shift;

	my $result = [];

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('PROCESS OPTIONS FOR : '.$self->{__PACKAGE__}."\n");
	}

	$self->_set_siteconf_opts();

	if ($self->{__PACKAGE__} =~ /^adt_/i) { ## ADT OPTIONS ##
		for my $index (1..8) {
			$self->{anynames}->{$index} = $self->{siteconf}->{'anyname' . $index };
			$self->{anycs}->{$index}    = $self->{siteconf}->{'anycs' . $index };
		}


		if ( $self->{event_match} eq 'N' ) {
			$self->{logger}->add_info($self->{message_id}, 'PE_30', $self->{fields}->{'event'}->{'type'} );
			$self->{trace}->{add}->("PIE_INVALID_MESSAGE_TYPE: $self->{fields}->{'event'}->{'type'}") if ($self->{trace}->{trace_on});
		}

		if ( $self->{site_match} eq 'N' ) {
			$self->{logger}->add_info($self->{message_id}, 'PE_31', $self->{fields}->{'message'}->{'facility'} );
			$self->{logger}->add_info($self->{message_id}, 'PE_20', $self->{siteconf}->{'name'} );
			$self->{trace}->{add}->( "PIE_ERROR_INVALID_SITE: $self->{fields}->{'message'}->{'facility'}",
						"PIE_ERROR_DEFAULT_SITE: $self->{siteconf}->{name}"
			) if ($self->{trace}->{trace_on});
		}

		## process middle name
		##
		$self->{siteconf}->{'gotmiddlename'}    = substr( $self->{siteconf}->{opts}, 238, 1 );

		$self->{fields}->{'patient'}->{'mname'} = ( $self->{siteconf}->{'gotmiddlename'} eq 'Y' )
						        ? $self->{fields}->{'patient'}->{'mname'}
						        : substr( $self->{fields}->{'patient'}->{'mname'}, 0, 1 );

		## take all necessary idx code-value pairs for writing to chart
		## language - L, race - R, payment - F, ttranscode - 6, and custom codes
		## admit source - A, ethnicity - EC
		eval { $result = $self->{'db'}->exec_sql("
			SELECT id,name,type,site,misc
			FROM idx
			WHERE type IN ('L','F','R','6','AD','AE','AF','AG','AR','AS','AT','AU','A','EC')
			AND status <> 'I'");
		};

		if ($@) {
			print STDERR __PACKAGE__."::process_options() $@".(caller())[0]."\r\n";
		}

		for my $row (@$result) {
			$self->{idx}->{ $row->{'site'} }->{ $row->{'type'} }->{ $row->{'id'} }  = $row->{name};
			$self->{misc}->{ $row->{'site'} }->{ $row->{'type'} }->{ $row->{'id'} } = $row->{misc};
		}

		## replace A08 with A04 option  ##

		if ($self->{options}->{'A08eqA04'}->{'val'} eq 'Y' && $self->{fields}->{'event'}->{'type'} eq 'A08') {
			eval { $result = $self->{'db'}->exec_sql("
				SELECT COUNT(*) AS record_count
				FROM pat
				WHERE acctnum = '$self->{fields}->{'patient'}->{'acctnum'}'
				AND site  = $self->{msh_site}");
			};

			if ($@) {
				print STDERR __PACKAGE__."::process_options() $@".(caller())[0]."\r\n";
			}

			if (scalar(@{$result}) && (! exists $result->[0]->{record_count} || ! $result->[0]->{record_count}) ) {
				eval { $result = $self->{'db'}->exec_sql("
					SELECT COUNT(*) AS record_count
					FROM adt
					WHERE acctnum = '$self->{fields}->{'patient'}->{'acctnum'}'
					AND site  = $self->{msh_site} ");
				};

				if ($@) {
					print STDERR __PACKAGE__."::process_options() $@".(caller())[0]."\r\n";
				}

				if (scalar(@{$result}) && exists $result->[0]->{record_count} &&
				    ! $result->[0]->{record_count}) {
					$self->{fields}->{'event'}->{'type'} = 'A04';
				}
			}
		}

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('SET HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'});
		}

	} elsif ($self->{__PACKAGE__} =~ /^mfu_/i) { ## MFU OPTIONS ##

		$self->{trace}->{add}->("VAR UPDATEORDCODES: $self->{updateordcodes}",
					"VAR SITE_MATCH: $self->{site_match}"
		) if ($self->{trace}->{trace_on});

		if ( (
			$self->{fields}->{'version'}->{'identifier'} eq 'CM'
		     && $self->{options}->{'meditech'}->{'val'} eq 'Y' )
        	     || $self->{options}->{'ordcodes'}->{'val'} eq 'Y' ) {
			$self->{updateordcodes} = 'Y';
		}

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("VAR UPDATEORDCODES: $self->{updateordcodes}",
					'HASH %INTERFACES'
			);
			for my $key (keys %{$self->{interfaces}}) {
				$self->{trace}->{add}->("\t\tKEY: $key\tVALUE: $self->{interfaces}->{$key}");
			}
		}
	} elsif ($self->{__PACKAGE__} =~ /^status_/i) { ## STATUS OPTIONS ##
		## Nothing here only the global settings that apply to all cores
		$self->{siteconf}->{'inboundorders'} = substr( $self->{siteconf}->{'opts'}, 217, 1 );
		$self->{siteconf}->{'gotmedint'}     = substr( $self->{siteconf}->{'opts'}, 193, 1 );
		$self->{siteconf}->{'configresults'} = substr( $self->{siteconf}->{'opts'}, 203, 1 );

		## ASSIGN FIELDS FROM MEDICATIONS TO RESULTS ##
		if($self->{fields}->{'results'}->[0]->{'source'} eq $self->{options}->{'PHARMACY'}->{'val'}) {
			my $ix = 0;
			foreach my $res ( @{ $self->{fields}->{'medications'} } ) {
				for my  $fd ( sort keys %{ $self->{fields}->{'medications'}->[$ix] } ) {
					$self->{fields}->{'results'}->[$ix]->{$fd} = $self->{fields}->{'medications'}->[$ix]->{$fd};
				}

				$ix++;
			}
		}

	} elsif ($self->{__PACKAGE__} =~ /^order_num_/i) { ## ORDER NUM OPTIONS ##
		## Nothing here only the global settings that apply to all cores

	} elsif ($self->{__PACKAGE__} =~ /^results_/i) {   ## RESULTS OPTIONS ##
		## ABNORMAL AND OBX COMMENT FLAG OPTIONS ##

		$self->{siteconf}->{'inboundorders'} = substr( $self->{siteconf}->{'opts'}, 217, 1 );
		$self->{siteconf}->{'gotmedint'}     = substr( $self->{siteconf}->{'opts'}, 193, 1 );
		$self->{siteconf}->{'configresults'} = substr( $self->{siteconf}->{'opts'}, 203, 1 );

		## Find the Abnormal Results that are created in PulseCheck
		eval { $result = $self->{'db'}->exec_sql(
				"SELECT id,name,misc ".
				"FROM idx ".
				"WHERE site = $self->{msh_site} ".
				"AND type IN ('BA') ".
				"AND status = 'A'");
		};

		if ($@) {
			print STDERR __PACKAGE__."::process_options() $@".(caller())[0]."\r\n";
		}

		for my $row (@$result) {
			$self->{'flags'}->{$row->{'id'}} = $row->{'misc'};
			$self->{'abnormal_res'}->{ uc($row->{'id'}) } = $row->{'misc'};
		}

		$self->{obxcommentflag} = 'Y' if $self->{fields}->{tests};

		my $ix = 0;
		foreach my $test ( @{$self->{'fields'}->{'tests'}} ) {
			$test->{'flag'} =~ s/ //g;
			$self->{'fields'}->{'tests'}->[$ix]->{'flag'} =~ s/ //g;

			## If this matches an Abnormal Result, mark the patient's ord27 field, which says it's either 'C'riticl or 'R'ed (with a default of 'G'reen)
			if (exists $self->{'flags'}->{ $test->{'flag'} }) {
				my $flag_val = lc $self->{'flags'}->{ $test->{'flag'} };
				if ($self->{'ord27flag'} ne 'C') {
					$self->{'ord27flag'} = $flag_val eq 'hh' || $flag_val eq 'll' ? 'C' : 'R';
				}
			}

			if ( $test->{'value type'} ne 'TX' ) {
				$self->{'obxcommentflag'} = 'N';
			}

			$ix++;
		}
	} elsif ($self->{__PACKAGE__} =~ /^rcr_/i) { ## Meditech history ##
		## Nothing here only the global settings that apply to all cores
	  }

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on} );

	return;
}

sub _set_siteconf_opts {
	my $self    = shift;
	my $pathkey = ($self->{__PACKAGE__} =~ /(status_|results_)/i ? 'result' : 'message');
	my @site_columns;

	if ($self->{__PACKAGE__} =~ /^adt_/i) {
		@site_columns = (
			'anyname1',  'anyname2', 'anyname3', 'anyname4',
			'anyname5',  'anyname6', 'anyname7', 'anyname8',
			'admdoc',    'attdoc',   'refdoc',   'langcs',
			'paycs',     'racecs',   'ttrancs',  'admitcs',
			'anycs1',    'anycs2',   'anycs3',   'anycs4',
			'anycs5',    'anycs6',   'anycs7',   'anycs8',
			'gottriadt', 'opts',     'name',     'pedage',
			'frmcs'
		);
	} elsif ($self->{__PACKAGE__} =~ /^mfu_/i) {
		@site_columns = ( 'orderentry', 'frmcs', 'name' );
	} elsif ($self->{__PACKAGE__} =~ /^order_num_/i) {
		@site_columns = ( 'svccs', 'orderentry', 'gotord', 'gotrad', 'name' );
	} elsif ($self->{__PACKAGE__} =~ /^results_/i) {
		@site_columns = (
			'svccs',  'opts',     'orderentry', 'gotord',
			'gotrad', 'mailroot', 'smtpserver', 'smtpport','name'
		);
	} elsif ($self->{__PACKAGE__} =~ /^status_/i) {
		@site_columns = ( 'svccs', 'opts', 'orderentry', 'gotord', 'gotrad', 'name','frmcs','mailroot', 'smtpserver', 'smtpport',);
	} elsif ($self->{__PACKAGE__} =~ /^rcr_/i) {
		@site_columns = qw(opts);
	} elsif ($self->{__PACKAGE__} =~ /^lynxinbound_/i) {
		@site_columns = ( 'mailroot', 'smtpserver', 'smtpport','name' );
	} elsif ($self->{__PACKAGE__} =~ /^facility_billing_/i) {
		@site_columns = qw(gotchg name);
	} elsif ($self->{__PACKAGE__} =~ /^physician_billing_/i) {
		@site_columns = qw(gotbil name);
	} elsif ($self->{__PACKAGE__} =~ /^emr_text_/i) {
		@site_columns = qw(gottxt name);
	} else {
		@site_columns = ();
	}

	for my $opt (keys %{$self->{options}} ) {
		next if (ref($self->{options}->{$opt}) ne 'HASH');
	  if (   $opt =~ /^s\d+$/
		    && $self->{options}->{$opt}->{'val'} eq $self->{fields}->{$pathkey}->{'facility'} ) {
			$self->{site_match} = 'Y';
		}

		if (   $self->{__PACKAGE__} =~ /^adt_/i
		    && $opt =~ /msgs$/i
		    && $self->{options}->{$opt}->{val} =~ /:$self->{fields}->{event}->{type}:/i ) {
				$self->{event_match} = 'Y';
		}

		if ($self->{__PACKAGE__} =~ /^status_/i) {
			if ( $opt =~ /^status\-/i ) {
				my ( $nm1, $desc, $ind ) = split( /-/, $opt, 3 );
				$desc =~ s/_/ /g;
				$ind = ' ' if ( $ind le ' ' );
				$self->{stats}->{ $self->{options}->{$opt}->{'val'} }      = $ind;
				$self->{statusdesc}->{ $self->{options}->{$opt}->{'val'} } = $desc;
			}
			if ( $opt =~ /^medstatus\-/i ) {
				my ( $nm1, $desc, $ind ) = split( /-/, $opt , 3);
				$ind = ' ' if ( $ind le ' ' );
				$self->{medstats}->{ $self->{options}->{$opt}->{'val'} }      = $ind;
				$self->{medstatusdesc}->{ $self->{options}->{$opt}->{'val'} } = $desc;
			}
		}

		if ($self->{__PACKAGE__} =~ /^mfu_/i) {
			my $event = $opt;

			if ( $opt =~ /^type\-/i ) {
				$event =~ s/^type\-//ig;
				$self->{msgtypes}->{ $self->{options}->{$opt}->{'val'} } = $event;
			}

			if ( $opt =~ /^medtype\-/i ) {
				$event =~ s/^medtype\-//ig;
				$self->{medtypes}->{ $self->{options}->{$opt}->{'val'} } = $event;
			}

			if ( $opt =~ /^depts-/ ) {
				$event =~ s/^depts-//ig;
				foreach ( split( /:/, $self->{options}->{$opt}->{'val'}) ) {
					$self->{interfaces}->{$_} = $event;
				}
			}
		}
	}
	if ($self->{__PACKAGE__} =~ /^mfu_/i) {
	   if ( $self->{trace}->{trace_on} && ref($self->{medtypes}) ) {
		   $self->{trace}->{add}->('MEDTYPES HASH: '.$self->{__PACKAGE__});
		   for my $key (keys %{$self->{medtypes}}) {
		    $self->{trace}->{add}->( "\t".'KEY: '.$key."\t".'VALUE: '.$self->{medtypes}->{$key} );
		   }
	   }
	}
	## SET SITECONF HASH ##
	$self->{siteconf} = {IBEX::OE::load_site_settings( $self->{msh_site}, @site_columns )};

	if ( $self->{trace}->{trace_on} && ref($self->{siteconf}) ) {
		$self->{trace}->{add}->('SITE CONFIG HASH: IBEX::OE - '.$self->{__PACKAGE__});
		for my $key (keys %{$self->{siteconf}}) {
			$self->{trace}->{add}->( "\t".'KEY: '.$key."\t".'VALUE: '.$self->{siteconf}->{$key} );
		}
	}
}

### status and results methods ###
##
## print_result() creates the ord file
## under \ibex\link\ord\
## filename is site + accountnumber .txt
##
sub print_result {
	my $self = shift;
	my $heap = shift;
	my $obr_flag;
	my $config;
	my @chartlns;
	my $line_counter = 0;
	if($self->{__PACKAGE__} =~ /^results_/i) {
		if($self->{options}->{'obxvaluetypes'}->{'val'} gt ' ') {
			my @types = split(/:/, $self->{options}->{'obxvaluetypes'}->{'val'});
			for my $tmp (@types) {
				if ($tmp gt ' ') {
					$self->{comment_value_types}->{$tmp} = 1;
				}
			}
		}
	}

	if ( $self->{siteconf}->{'configresults'} eq 'Y' ){
		my $site = ($self->{msh_site} ? $self->{msh_site} : 1);
    my $configxml = $self->{root} . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'configresults.xml';
    if (! -e $configxml) {
       $configxml = $self->{root} . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'configresults.xml';
    }
    $self->{trace}->{add}->('VAR $configxml: '.$configxml) if ($self->{trace}->{trace_on});

    $config = new IBEX::Results::Config( { config_file => $configxml } );

		if ($config) {
			$self->config_results($config);
		} else {
			$self->{logger}->add_info($self->{message_id},'PE_9');
			$self->{logger}->add_info($self->{message_id},'PE_11', "$configxml" );
			$self->{trace}->{add}->('PIE_ERROR_CANNOT_LOAD_RESULTS_CONFIG',
					'PIE_ERROR_CANNOT_OPEN_FILE',
					'VAR $configxml: '.$configxml
			) if ($self->{trace}->{trace_on});
		  # Write message to file and attempt to process message later
			$self->{logger}->add_info($self->{message_id},'PE_111', "Caching message, restart the instance to process" );
			corelib::write_message_to_file( $heap->{'paths'}->{'hl7'},$heap->{'instance_id'}, $heap->{'message'}->{'raw'});
			return;
		}
	}

	my $link_directory = File::Spec->canonpath( $self->{root} . 'link'. $IBEX::DIR . 'ord' . $IBEX::DIR);
	my $source_directory = File::Spec->canonpath( $link_directory . "\\" . $self->{msh_site} . $self->{pid_acctnum} . '.txt');
	my $ordfile = $source_directory;
	unless(-e $ordfile){
		$source_directory = File::Spec->canonpath( $link_directory . "\\" . $self->{msh_site} . '-' . $self->{pid_acctnum} . '.txt');
		$ordfile = $source_directory;
	}
	if(-e $ordfile && $self->{__PACKAGE__} =~ /^results_/i && $self->{options}->{'autoprint'}->{'val'} eq 'Y'){
		if( open( ORD, $ordfile) ){
			while(<ORD>){ $line_counter++; }
			close(ORD);
		}	else {
		  # Write message to file and attempt to process message later
		  corelib::write_message_to_file( $heap->{'paths'}->{'hl7'},$heap->{'instance_id'}, $heap->{'message'}->{'raw'});
		  $self->{logger}->add_info($self->{message_id},'PE_111', "Caching message, restart the instance to process" );
		  return;
		}
	}
	open( ORD, ">>$ordfile" )
		|| $self->{logger}->add_info($self->{message_id}, 'PE_11', $ordfile );

	if (! -e "$ordfile") {
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_CANNOT CREATE ORD FILE: '.$ordfile);
		}
		# Write message to file and attempt to process message later
		corelib::write_message_to_file( $heap->{'paths'}->{'hl7'},$heap->{'instance_id'}, $heap->{'message'}->{'raw'});
		$self->{logger}->add_info($self->{message_id},'PE_111', "Caching message, restart the instance to process" );
		return;
	} else {
		$self->{trace}->{add}->("CREATING ORDFILE: $ordfile") if ($self->{trace}->{trace_on});
	}

	if ($self->{__PACKAGE__} =~ /^status_/i) {
		foreach my $val1 ( @{$self->{lns}} ) {
			$val1 =~ s/\"//g;
			$val1 =~ s/\'//g;
			$self->{trace}->{add}->("\tVAR val1: $val1") if ($self->{trace}->{trace_on});

			for my $fd (split /\|/, $val1 ) {
				print ORD $fd, '|';
			}

			print ORD "\n";
		}

		close(ORD);

		$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
	} elsif($self->{__PACKAGE__} =~ /^results_/i) {
		my $testcounter = -1;
		my $resultcounter = -1;
		my $commentcounter = -1;
		my $obrtestctr = 0;
		foreach my $val1 ( @{$self->{lns}} ) {
			$val1 =~ s/(\"|\')//g;
			my @flds = split( /$self->{delim1}/, $val1 );
			my $seg = $flds[0];
			$resultcounter++ if ($seg eq $self->{resultsegment});
			$testcounter++ if ($seg eq $self->{testsegment});
			my $testctrkey = sprintf( '%05d', ($testcounter + 1) );
			my $resultctrkey = sprintf( '%05d', ($resultcounter + 1) );

			## if there are no OBX/test segments (only comment segments in result) we insert one
			##
			$obrtestctr = 0 if ($seg eq $self->{resultsegment});
			$obrtestctr++ if ($seg eq $self->{testsegment});

			if ($seg eq $self->{commentsegment} && $obrtestctr == 0){
				my (@testflds, @testsubflds);
				$testflds[0] = $self->{testsegment};
				my $max  = $self->{testnamefld} + 1;
				my $max1 = $self->{testnamesubfld} + 1;
				for(my $ix = 0;$ix < $max;$ix++) { push(@testflds,''); }
				for(my $jx = 0;$jx < $max1;$jx++) { push(@testsubflds,''); }
				$testsubflds[ $self->{testnamesubfld} ] = $self->{options}->{'commentheader'}{'val'};
				$testcounter++;
				$testctrkey = sprintf( '%05d', ($testcounter + 1) );
				$obrtestctr++;
				#$self->{fields}->{'tests'}->[$testcounter]->{'name'} = $self->{options}->{'commentheader'}{'val'};

				$self->{'result_fields'}->{$resultctrkey}->{'OBX'}->{$testctrkey}->{'fields'}->{'tests'}->[$testcounter]->{'name'} = $self->{options}->{'commentheader'}{'val'};

				$testflds[ $self->{testnamefld} ] = join($self->{subdelim}, @testsubflds);
				my $val2 = join($self->{delim}, @testflds);
				print ORD $val2,"\n";
				push(@chartlns, $val2);
			}

			$val1 = join($self->{delim}, @flds);
			print ORD $val1,"\n";
			push(@chartlns, $val1);
			$self->{trace}->{add}->("ARG LN2: $val1") if ($self->{trace}->{trace_on});
			$commentcounter++;
			if ($seg eq $self->{commentsegment}){
				my $comment = $self->{fields}->{'tests'}[$commentcounter]{'comment'};
				$self->{fields}->{'tests'}[$commentcounter]{'comment'} = '';
				if( $self->{fields}->{'tests'}[$testcounter]{'comment'} gt ' '){
					$self->{fields}->{'tests'}[$testcounter]{'comment'} .= $self->{repetition};
				}

				if ($comment gt ' ') {
        				$self->{fields}->{'tests'}[$testcounter]{'comment'} .= $comment;
        			}
			}

			## logic to convert OBX(measurement/test) free-text segment to NTE(comment) segment
			##
			if(  $seg eq $self->{testsegment} &&
			     $self->{comment_value_types}->{ $self->{fields}->{'tests'}->[$testcounter]->{'value type'} } &&
			     $self->{labrads}->{ $self->{fields}->{'results'}->[0]->{'source'} } eq 'LAB') {
					# needs to use the 10th element of the array until custom mapping is changed.
					$self->{'result_fields'}->{$resultctrkey}->{'OBX'}->{$testctrkey}->{'fields'}->{'tests'}->[10]->{'result'} = $self->{options}->{'commentheader'}{'val'};
					$self->{'result_fields'}->{$resultctrkey}->{'OBX'}->{$testctrkey}->{'fields'}->{'tests'}->[0]->{'comment'} = $self->{fields}->{'tests'}->[$testcounter]->{'comment'};

					my @cmtsubflds;
					my @cmtflds;
					$cmtflds[0] = $self->{commentsegment};
					$commentcounter++;
					my $max  = $self->{commentfld} + 1;
					my $max1 = $self->{commentsubfld} + 1;
					for(my $ix = 0;$ix < $max;$ix++) { push(@cmtflds,''); }
					for(my $jx = 0;$jx < $max1;$jx++) { push(@cmtsubflds,''); }

					$cmtsubflds[ $self->{commentsubfld} ] = $self->{fields}->{'tests'}->[$testcounter]->{'comment'};
					$cmtflds[ $self->{commentfld} ] = join($self->{subdelim}, @cmtsubflds);
					my $val2 = join($self->{delim}, @cmtflds);
					print ORD $val2,"\n";
					push(@chartlns, $val2);

					if ($self->{trace}->{trace_on}) {
						$self->{trace}->{add}->("ARG LN2a: $self->{commentfld} ".
								"$self->{commentsubfld} $val2 $testcounter ".
								"$self->{fields}->{'tests'}->[$testcounter]->{'comment'}"
						);
					}
			}
		}
	}

	close(ORD);

	if ($self->{trace}->{trace_on} ) {
		if (-e "$ordfile") {
			$self->{trace}->{add}->('VAR $ordfile: '.$ordfile);
		} else {
      			$self->{trace}->{add}->('PIE_ERROR_CANNOT_OPEN_FILE'.
						"\n\t".'ORDFILE :'.$ordfile
			);
		  }

		$self->{trace}->{write}->((caller(0))[1..3]);
	}
	return($config, \@chartlns, $line_counter);
}

sub config_results {
	my $self   = shift;
	my $config = shift;
	my ($lncounter, %segmax, %fldmax, %segnums, %segmentcounter, @testtypes);
	my $sourcesegment = 'MSH';

	my $obralias = $self->{options}->{'obralias'}->{'val'};
	my $obxalias = $self->{options}->{'obxalias'}->{'val'};
	my $ntealias = $self->{options}->{'ntealias'}->{'val'};

	my $dtypes = $config->{'config_info'}->{'default'}->{'global_settings'}->{'entry'}->{'message types'}->{'entry_key'};
	foreach my $msgtype ( keys %{$dtypes} ) {
		my $mt = $dtypes->{$msgtype};
		$self->{trace}->{add}->("VAR FIELDS MESSAGE TYPE: ".$mt->{'value'}.','.$msgtype) if ($self->{trace}->{trace_on});
		if ( $self->{__PACKAGE__} =~ /^status_/i && $msgtype eq 'status') {
			$self->{fields}->{'result'}->{'message type'} = $mt->{'value'};
		} elsif ( $self->{__PACKAGE__} =~ /^results_/i && $msgtype eq 'result') {
			$self->{fields}->{'result'}->{'message type'} = $msgtype;
		}
	}

	my $displaytypes = $config->{'config_info'}->{'site'}->{'global_settings'}->{'entry'}->{'lab sources'}->{'entry_key'};
	foreach my $dept ( keys %{$displaytypes} ) {
		my $dt = $displaytypes->{$dept};
		for ( my $ix = 0 ; $ix < @{ $self->{fields}->{'results'} } ; $ix++ ) {
			$testtypes[$ix] = $dt->{'value'} if $dept eq $self->{fields}->{'results'}[$ix]{'source'};
			$self->{labrads}->{$dept} = $dt->{'value'} if $self->{__PACKAGE__} =~ /^results_/i;
		}
	}

	my $deptnames = $config->{'config_info'}->{'site'}->{'global_settings'}->{'entry'}->{'dept names'}->{'entry_key'};
	foreach my $dept ( keys %{$deptnames} ) {
		my $dt = $deptnames->{$dept};
		$self->{deptnames}->{$dept} = $dt->{'value'} if $self->{__PACKAGE__} =~ /^results_/i;
		$self->{trace}->{add}->("VAR FIELDS MESSAGE TYPE: ".$dt->{'value'}.','.$dept) if ($self->{trace}->{trace_on});
	}

	## convert lab OBX freetext segments to comments ###########
	my $ix = 0;
	my $NTEadded = 0;
	foreach my $test ( @{ $self->{fields}->{'tests'} } ) {
    		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('ARG tests value type: '.$ix.'-'.$self->{fields}->{'tests'}[$ix]{'value type'},
			'ARG result src: '.$self->{fields}->{'results'}[0]{'source'});
		}

		if ($self->{comment_value_types}->{$self->{fields}->{'tests'}[$ix]{'value type'}} &&
		    $self->{labrads}->{$self->{fields}->{'results'}[0]{'source'} } eq 'LAB') {
			if ( $self->{fields}->{'tests'}[$ix]{'comment'} gt ' ') {
				$self->{fields}->{'tests'}[$ix]{'comment'} .= $self->{repetition};
        		}
        		$self->{fields}->{'tests'}[$ix]{'comment'} = $self->{fields}->{'tests'}[$ix]{'result'};
        		$self->{fields}->{'tests'}[$ix]{'result'}  = $self->{options}->{'commentheader'}{'val'};
        		if ($self->{fields}->{'tests'}[$ix]{'name'} le ' ') {
        			$self->{fields}->{'tests'}[$ix]{'name'} = $self->{fields}->{'results'}[0]{'name'};
        		}

    			if ($self->{trace}->{trace_on}) {
        			$self->{trace}->{add}->('ARG tests comt: '.$ix.'-'.$self->{fields}->{'tests'}[$ix]{'comment'},
    				'ARG result name: '.$self->{fields}->{'results'}[0]{'name'});
			}

    			$NTEadded++;
        	}

		$ix++;
	}

	foreach my $ln (@{$self->{lns}}) {
		my $seg = ( split( /$self->{delim1}/, $ln ) )[0];
		$segnums{$seg} = 1;
	}

	## if an NTE is added for comment header - need to add to segnum hash so duplicates are not generated.
	##
	if ($NTEadded) {
		$segnums{'NTE'} = 1;
	}

	my $h      = $config->{'config_info'}->{'site'}->{'HL7_settings'}->{'HL7_entry'};
	my $hsegs  = $config->{'config_info'}->{'site'}->{'HL7_settings'}->{'HL7_entry'};

	my $hd     = $config->{'config_info'}->{'default'}->{'HL7_settings'}->{'HL7_entry'};
	my $hdsegs = $config->{'config_info'}->{'default'}->{'HL7_settings'}->{'HL7_entry'};

	## determine maximum fields for each segment and
	## maximum subfields for each field for default settings

	foreach my $hl7name ( keys %{$hd} ) {
		my $hname = $hd->{$hl7name};
		if ( $hname->{'field'} >= $segmax{ $hname->{'segment'} } ) {
			$segmax{ $hname->{'segment'} } = $hname->{'field'};
		}
		if ( $hname->{'subfield'} >= $fldmax{ $hname->{'segment'} . '-' . $hname->{'field'} } ) {
			$fldmax{ $hname->{'segment'} . '-' . $hname->{'field'} } = $hname->{'subfield'};
		}
	}

	## for site settings
	for my $hl7name ( keys %{$h} ) {
		my $hname = $h->{$hl7name};
		if ( $hname->{'field'} >= $segmax{ $hname->{'segment'} } ) {
			$segmax{ $hname->{'segment'} } = $hname->{'field'};
		}
		if ( $hname->{'subfield'} >= $fldmax{ $hname->{'segment'} . '-' . $hname->{'field'} } ) {
			$fldmax{ $hname->{'segment'} . '-' . $hname->{'field'} } = $hname->{'subfield'};
		}
	}

	##
	## add segments which are not found
	## in the message but are in default settings
	## for alias processing
	for my $sg ( keys %{$hdsegs} ) {
		my $sgnode = $hdsegs->{$sg};
		my $seg    = $sgnode->{'segment'};
		unless ( $segnums{$seg} ) {
			my $ln = $seg . $self->{delim};
			for ( my $ix = 1 ; $ix <= $segmax{$seg} ; $ix++ ) {
				if ( $fldmax{ $seg . '-' . $ix } > 1 ) {
					for (
						my $jx = 0 ;
						$ix <= $fldmax{ $seg . '-' . $ix } ;
						$ix++
						) {
						$ln .= $self->{subdelim};
					}
				}

				$ln .= $self->{delim};
			}

			push( @{$self->{lns}}, $ln );
			$segnums{$seg} = 1;
		}
	}

	## add segments which are not found in the message but are in site settings
	## for alias processing
	##
	for my $sg ( keys %{$hsegs} ) {
		my $sgnode = $hdsegs->{$sg};
		my $seg    = $sgnode->{'segment'};
		unless ( $segnums{$seg} ) {
			my $ln = $seg . $self->{delim};
			for ( my $ix = 1 ; $ix <= $segmax{$seg} ; $ix++ ) {
				if ( $fldmax{ $seg . '-' . $ix } > 1 ) {
					for (
						my $jx = 0 ;
						$ix <= $fldmax{ $seg . '-' . $ix } ;
						$ix++
						) {

						$ln .= $self->{subdelim};
					}
				}

				$ln .= $self->{delim};
			}

 		  push( @{$self->{lns}}, $ln );
			$segnums{$seg} = 1;
		}
	}

	## ACTUAL REPLACEMENT OF VALUES IN THE MESSAGE
	for my $ln (@{$self->{lns}}) {
		my @flds = split( /$self->{delim1}/, $ln );
		my $seg = $flds[0];

		if ($obralias =~ /$seg/) { $seg = 'OBR';$flds[0] = 'OBR'; }
		if ($obxalias =~ /$seg/) { $seg = 'OBX';$flds[0] = 'OBX'; }
		if ($ntealias =~ /$seg/) { $seg = 'NTE';$flds[0] = 'NTE'; }

		$segmax{$seg} = @flds if ( @flds > $segmax{$seg} );

		if ( exists $segmentcounter{$seg} ) {
			$segmentcounter{$seg}++;
		} else {
			$segmentcounter{$seg} = 0;
		}

		foreach ( my $ctr = 0 ; $ctr <= $segmax{$seg} ; $ctr++ ) {
			my @subflds = split( /$self->{subdelim1}/, $flds[$ctr] );
			if ( @subflds > $fldmax{ $seg . '-' . $ctr } ) {
				$fldmax{ $seg . '-' . $ctr } = @subflds;
			}
			foreach ( my $subctr = 0; $subctr <= $fldmax{ $seg . '-' . $ctr }; $subctr++ ) {
				my $placer = $seg . '-' . $ctr . '.' . $subctr;
				my $configfield;
				if ( $configfield = $config->get_hl7_field(
				     $testtypes[ $segmentcounter{$sourcesegment} ], $placer ) ) {
					my ( $hl7name, $size ) = split( /:/, $configfield );
					$sourcesegment = $seg if $hl7name eq 'source';
					$self->{resultsegment} = $seg if $hl7name eq 'name';
					if ( $hl7name !~ /\^/ ) {
						if ( $self->{fields}->{'result'}->{$hl7name} ) {
							$subflds[$subctr] = $self->{fields}->{'result'}->{$hl7name};
						} else {
							$subflds[$subctr] = $self->{fields}->{'results'}[ $segmentcounter{$seg} ]{$hl7name};
						}
					} else {
						my ( $type, $hl7name1 ) = split( /\^/, $hl7name );
						$self->{testsegment} = $seg if $hl7name1 eq 'name' && $type eq 'tests';
						$self->{testnamefld} = $ctr if $hl7name1 eq 'name' && $type eq 'tests';
						$self->{testnamesubfld} = $subctr if $hl7name1 eq 'name' && $type eq 'tests';
						$self->{commentsegment} = $seg if $hl7name1 eq 'comment' && $type eq 'tests';
						$self->{commentfld} = $ctr if $hl7name1 eq 'comment' && $type eq 'tests';
						$self->{commentsubfld} = $subctr if $hl7name1 eq 'comment' && $type eq 'tests';
						unless ($seg =~ /nte/i && $hl7name1 =~ /comment/i) {
							$subflds[$subctr] = $self->{fields}->{$type}[ $segmentcounter{$seg} ]{$hl7name1};
						}
					}
				}
			}

			$flds[$ctr] = join( $self->{subdelim}, @subflds );
		}
		$self->{lns}->[$lncounter] = join( $self->{delim}, @flds );
		$lncounter++;
	}

	## exclude additional segments without values ##
	my @lns = @{$self->{lns}};
	$self->{lns} = [];
	for my $item ( @lns ) {
		my @flds = split( /$self->{delim1}/, $item );
		my $ix;my $nonempty = 0;
		foreach (@flds){
			$ix++;
			if($ix == 1){ next; }
			if($_ le ' ' || $_ =~ /^[$self->{subdelim1}]+$/){ next; }
			$nonempty = 1;
		}
		if($nonempty == 1){ push( @{ $self->{lns} }, $item ); }
		$self->{trace}->{add}->("VAR \@lns:  $item") if ($self->{trace}->{trace_on});
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

}

sub pat_update {
	my $self  	 = shift;
	my $color 	 = shift;
	my $face  	 = shift;
	my $result       = [];
	my $custom_depts = $self->custom_depts();

	$self->{trace}->{add}->("ARG FACE: $face","ARG COLOR: $color") if ($self->{trace}->{trace_on});

	if (($self->{__PACKAGE__} =~ /^status_/i) ||($self->{__PACKAGE__} =~ /^order_/i)) {
		## LOAD ORD NUMBERS/CUSTOM DEPTS FOR PAT UPDATE ##
		my %deptfaces = (
			$self->{options}->{'LABORATORY'}->{'val'}   => 'L',
			$self->{options}->{'MICROBIOLOGY'}->{'val'} => 'L',
			$self->{options}->{'BLOODBANK'}->{'val'}    => 'L',
			$self->{options}->{'PATHOLOGY'}->{'val'}    => 'L',
			$self->{options}->{'RADIOLOGY'}->{'val'}    => 'X',
			$self->{options}->{'NURSING'}->{'val'}   => 'Q',
			$self->{options}->{'EKG'}->{'val'}          => 'E',
			$self->{options}->{'EEG'}->{'val'}          => 'N',
			$self->{options}->{'CARDIOLOGY'}->{'val'}   => 'C',
			$self->{options}->{'RESPIRATORY'}->{'val'}  => 'R',
			$self->{options}->{'DIETARY'}->{'val'}  => 'D',
			$self->{options}->{'PHYSICAL_THERAPY'}->{'val'}  => 'H',
			$self->{options}->{'CONSULTS'}->{'val'}  => 'Z'
		);

		$face = $deptfaces{$self->{msh_source}} unless ($face);
		my %deptnumber = (
			'L' => '1',
			'X' => '0',
			'C' => '20',
			'R' => '2',
			'Q' => '4',
			'D' => '25',
			'H' => '26',
			'E' => '3',
			'N' => '22',
			'Z' => '46'
		);

		my $number = $deptnumber{$face};
		my $letter = '';
		if ( $custom_depts->{$self->{obr_dept}}) {
			$number = ( split( /\|/, $custom_depts->{$self->{obr_dept}} ) )[0];
			$letter = ( split( /\|/, $custom_depts->{$self->{obr_dept}} ) )[1];
		}
		## if status not specified, we update indicator to green
		##except for grey which we update when OE is enabled ####
		unless ($color gt ' ') {
			$color = 'D';
			if ( ( $self->{statusdesc}->{$self->{stattype}} eq 'Status Change' )
			&& (   $self->{siteconf}->{'gotrad'} eq 'S'
			|| $self->{siteconf}->{'gotord'}        eq 'S'
			|| $self->{siteconf}->{'inboundorders'} eq 'Y' ) ) {
				$color = 'A';
			}
		}

		$self->{trace}->{add}->(
				"VAR NUMBER: $number",
				"HASH VAR STATUSDESC: ".$self->{statusdesc}->{$self->{stattype}},
				"VAR COLOR: $color"
		) if ($self->{trace}->{trace_on});

		## UPDATE RESULT/STATUS PAT INDICATORS ##
		if ( $number gt ' ' ) {
			eval { $result = $self->{'db'}->exec_sql(
						     'UPDATE pat SET ord'.$number." = '".$color.$letter."' ".
						     "WHERE acctnum = '".$self->{pid_acctnum}."' ".
						     "AND site = ".$self->{msh_site});
			};

			if ($@) {
				print STDERR __PACKAGE__."::pat_update() $@".(caller())[0]."\r\n";
			}
		}

	} elsif ($self->{__PACKAGE__} =~ /^results_/i) {
		## LOAD ORD NUMBERS/CUSTOM DEPTS FOR PAT UPDATE ##
		my %deptnumber = (
			$self->{options}->{'LABORATORY'}->{'val'}   => '1',
			$self->{options}->{'MICROBIOLOGY'}->{'val'} => '1',
			$self->{options}->{'BLOODBANK'}->{'val'}    => '1',
			$self->{options}->{'PATHOLOGY'}->{'val'}    => '1',
			$self->{options}->{'RADIOLOGY'}->{'val'}    => '0',
			$self->{options}->{'NURSING'}->{'val'}   => '4',
			$self->{options}->{'EEG'}->{'val'}   		=> '22',
			$self->{options}->{'EKG'}->{'val'}   		=> '3',
			$self->{options}->{'CARDIOLOGY'}->{'val'}   => '20',
			$self->{options}->{'RESPIRATORY'}->{'val'}  => '2',
			$self->{options}->{'DIETARY'}->{'val'}  => '25',
			$self->{options}->{'PHYSICAL_THERAPY'}->{'val'}  => '26',
			$self->{options}->{'CONSULTS'}->{'val'}  => '46'
		);

		my $number = $deptnumber{$self->{msh_source}};
		$self->{trace}->{add}->("VAR DEPT NUMBER: $deptnumber{$self->{msh_source}}") if ($self->{trace}->{trace_on});
		my $letter = '';
		if ( $custom_depts->{$self->{obr_dept}} ) {
			$number = ( split( /\|/, $custom_depts->{$self->{obr_dept}} ) )[0];
			$letter = ( split( /\|/, $custom_depts->{$self->{obr_dept}} ) )[1];
		}

		## if status not specified, we update indicator to green,
		## except for grey which we update when OE is enabled

		$color = 'D' unless($color);
		my $ord27sql = ",ord27 = '$self->{ord27flag}' ";

		## UPDATE RESULT/STATUS PAT INDICATORS ##
		if ( $number gt ' ' ) {
			eval { $result = $self->{'db'}->exec_sql(
					"UPDATE pat SET ord".$number." = '".$color.$letter."'".$ord27sql.
					"WHERE acctnum = '$self->{pid_acctnum}' ".
					"AND site = $self->{msh_site}");
			};

			if ($@) {
				print STDERR __PACKAGE__."::pat_update() $@".(caller())[0]."\r\n";
			}
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	return;
}

##
## SAME FOR BOTH STAUS_CORE AND RESULTS_CORE ##
##
sub custom_depts {
	my $self        = shift;
	my %customdepts = ();
	my $result      = [];

	eval { $result = $self->{'db'}->exec_sql(
				      "SELECT id,misc,misc2 ".
				      "FROM idx ".
				      "WHERE site = $self->{siteconf}->{'svccs'} ".
				      "AND type = '8'");
	};

	if ($@) {
		print STDERR __PACKAGE__."::custom_depts() $@".(caller())[0]."\r\n";
	}

	for my $row (@$result) {
		if ( $row->{'misc'} gt ' ' ) {
			my $number = $row->{'misc'};
			if ( $number ) {
				$number = $number + 47;
				$customdepts{ $row->{'id'} } = $number . '|' . $row->{'misc2'};
				if ($self->{trace}->{trace_on}) {
					$self->{trace}->{add}->("HASH VAR CUSTOMDEPTS: $number".'|'.$row->{'misc2'});
				};
			}
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	return \%customdepts;
}

sub update_order {
	my $self = shift;
	my $ibx  = shift;
	my $sql;

	my $results  = [];
	my $ordtable = ( substr( $self->{siteconf}->{'orderentry'}, 1, 1 ) eq 'Y' ? 'ord_details' : 'ord');

	eval { $results = $self->{'db'}->exec_sql(
		"SELECT losecs, dteorder, status, face ".
		"FROM $ordtable ".
		"WHERE unit = '$self->{obr_inv_no}' ".
		"AND site = $self->{msh_site} ".
		"AND ibex = '$ibx'");
	};

	if ($@) {
		print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
	}

	my $los     = $results->[0]->{'losecs'};
	my $trxdate = $results->[0]->{'dteorder'};
	my $trxface = $results->[0]->{'face'};

	$self->{trace}->{add}->(
			"ARG IBX: $ibx",
			"ARG OBR_INV_NO: $self->{obr_inv_no}",
			"VAR LOS: $los",
			"VAR TRXDATE: $trxdate",
			"VAR TRXFACE: $trxface"
	) if ($self->{trace}->{trace_on});

	unless ($los) {
		$self->{logger}->add_info($self->{message_id},
					  'PE_44',
					  "$self->{obr_test} ($self->{obr_inv_no})"
		);

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_ORDER_NOT_FOUND',
						'VAR $self->{obr_test}: '.$self->{obr_test},
						'VAR $self->{obr_inv_no}: '.$self->{obr_inv_no},
						'RETURN L ,$trxface = '.$trxface
			);

			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return ( 'L', $trxface );
	}

	if ( $results->[0]->{'status'} eq '10') {
		if ($self->{stats}->{$self->{stattype}} eq 'A' ) { ## status_core
			$self->{logger}->add_info($self->{message_id},
					  'PE_18',
					  "$self->{obr_test} ($self->{obr_inv_no})"
			);
		} else {  ## results_core
			$self->{logger}->add_info($self->{message_id},
						  'PE_18',
						  "$self->{obr_inv_no} $self->{obr_test}"
			);
		  }

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_CANNOT_UPDATE_UNSENT_ORDER',
					'VAR $self->{obr_test}: '.$self->{obr_test},
					'VAR $self->{obr_inv_no}: '.$self->{obr_inv_no},
					'RETURN X ,$trxface = '.$trxface
			);
			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return ( 'X', $trxface );
	}

	if ( $results->[0]->{'status'} eq '40' ) {
		$self->{logger}->add_info($self->{message_id},
					  'PE_15',
					  "$self->{obr_test} ($self->{obr_inv_no})"
		);

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_CANNOT_UPDATE_COMPLETED_ORDER',
						'VAR $self->{obr_test}: '.$self->{obr_test},
						'VAR $self->{obr_inv_no}: '.$self->{obr_inv_no},
						'RETURN X ,$trxface = '.$trxface
			);

			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		return ( 'X', $trxface );
	}

	my $minsperiod = corelib::diff_minutes( $trxdate, $self->{systime} );
	eval { my $val = $self->{'db'}->exec_sql('SET ANSI_WARNINGS OFF'); };
	if ($@) {
		print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
	}

	eval { my $val = $self->{'db'}->exec_sql('BEGIN TRANSACTION'); };

	if ($@) {
		print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
	}

	if ( $minsperiod < 0 ) {
		eval { my $val = $self->{'db'}->exec_sql( 'ROLLBACK' ); };
		if ($@) {
			print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
		}

		$self->{logger}->add_info($self->{message_id},
				  'PE_17',
				  "$self->{obr_test} ($self->{obr_inv_no})"
		);

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PIE_ERROR_CANNOT_UPDATE_ORDER',
						'VAR $self->{obr_test}: '.$self->{obr_test},
						'VAR $self->{obr_inv_no}: '.$self->{obr_inv_no},
						'VAR $minsperiod: '.$minsperiod,
						'RETURN VAL: X , $trxface = '.$trxface
			);

			$self->{trace}->{write}->((caller(0))[1..3]);
		}
		eval { my $val = $self->{'db'}->exec_sql('SET ANSI_WARNINGS ON'); };
		if ($@) {
			print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
		}
		return ( 'X', $trxface );
	}

	if ($self->{__PACKAGE__} =~ /^results_/i) {
		$sql =  "UPDATE $ordtable ".
			"SET status = '40', dtedone = '$self->{systime}' , usrdone = 0 ".
			"WHERE losecs = $los ".
			"AND site = $self->{msh_site} ".
			"AND ibex = '$ibx' ".
			"AND status > '10'";

		eval { $results = $self->{'db'}->exec_sql( $sql ); };
		if ($@) {
			print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
		}

		if ( $self->{'db'}->Error() ) {
			eval { $results = $self->{'db'}->exec_sql( 'ROLLBACK' ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
			eval { $results = $self->{'db'}->exec_sql( 'SET ANSI_WARNINGS ON' ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
			return 'X';
		}

		$sql =  "UPDATE trx ".
			"SET thrudate = '$self->{systime}', mins = $minsperiod, usrchg = 0 ".
			"WHERE site = $self->{msh_site} ".
			"AND ibex = '$ibx' ".
			"AND losecs = $los";

		eval { $results = $self->{'db'}->exec_sql( $sql ); };
		if ($@) {
			print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
		}

		if ( $self->{'db'}->Error() ) {
			eval { $results = $self->{'db'}->exec_sql( 'ROLLBACK' ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
			eval { $results = $self->{'db'}->exec_sql( 'SET ANSI_WARNINGS ON' ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
			return 'X';
		}

	} elsif (($self->{__PACKAGE__} =~ /^status_/i) ||($self->{__PACKAGE__} =~ /^order_/i)) {

		if ( $self->{stats}->{$self->{stattype}} eq ' ' ) {
			$sql =  "UPDATE $ordtable ".
				"SET status = '52', dtedone = '".$self->{systime}."',usrdone = 0 ".
				"WHERE losecs = $los ".
				"AND site = $self->{msh_site} ".
				"AND ibex = '$ibx'";
			eval { $results = $self->{'db'}->exec_sql( $sql ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}

			if ( $self->{'db'}->Error() ) {
				$self->{trace}->{add}->('RETURN VAL: X , '.$trxface) if ($self->{trace}->{trace_on});
				$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
				eval { $results = $self->{'db'}->exec_sql( 'ROLLBACK' ); };
				if ($@) {
					print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
				}
				eval { $results = $self->{'db'}->exec_sql( 'SET ANSI_WARNINGS ON' ); };
				if ($@) {
					print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
				}
				return ( 'X', $trxface );
			}
		}

		if ( $self->{stats}->{$self->{stattype}} eq 'A' ) {
			$sql =  "UPDATE $ordtable ".
				"SET specdate = '".$self->{systime}."',specminutes = $minsperiod ".
				"WHERE site = $self->{msh_site} ".
				"AND ibex = '$ibx' ".
				"AND losecs = $los ".
				"AND status > '10'";
		} elsif ( $self->{stats}->{$self->{stattype}} eq 'S' ) {
			$sql =  "UPDATE $ordtable ".
				"SET status = '30', dtesend = '".$self->{systime}."',".
				     "usrsend = 0, sendminutes = $minsperiod,".
				     "dtestart = '$self->{systime}' ".
				"WHERE losecs = $los ".
				"AND site = $self->{msh_site} ".
				"AND ibex = '$ibx'";
		} elsif ( $self->{stats}->{$self->{stattype}} eq ' ' ) {
			$sql =  "UPDATE trx ".
				"SET status = 'I',datechg='$self->{systime}', usrchg = 0 ".
				"WHERE site = $self->{msh_site} ".
				"AND ibex = '$ibx' ".
				"AND losecs = $los";
		}

		if ( $sql =~ /\S/ ) {
			eval {
				$results = $self->{'db'}->exec_sql( $sql );

				if ($self->{__PACKAGE__} =~ /^status_/i &&
					$self->{'orc_cancelreason'} &&
					$ordtable eq 'ord_details') {
					my $reason = $self->{'db'}->quote($self->{'orc_cancelreason'});
					$self->{'db'}->exec_sql(
						"UPDATE ord_details SET cancelreason = $reason ".
						"WHERE ibex = '$ibx' ".
						"AND losecs = $los ".
						"AND site   = $self->{'msh_site'}"
					);
				}
			};
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
		}

		if ( $self->{'db'}->Error() ) {
			$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
			eval { $results = $self->{'db'}->exec_sql( 'ROLLBACK' ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
			eval { $results = $self->{'db'}->exec_sql( 'SET ANSI_WARNINGS ON' ); };
			if ($@) {
				print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
			}
			return ( 'X', $trxface );
		}

		$self->set_task_indicator( $ordtable, $ibx );

	}

	eval { $results = $self->{'db'}->exec_sql( 'COMMIT' ); };
	if ($@) {
		print STDERR __PACKAGE__."::update_order() $@".(caller())[0]."\r\n";
	}

	if ( $self->{stats}->{$self->{stattype}} gt ' ' ) {
		$self->{logger}->add_info(
					$self->{message_id},
					'PM_32',
					"$self->{obr_test} ( $ibx )"
		);
		$self->{trace}->{add}->( 'PIE_UPDATED_ORDER') if ($self->{trace}->{trace_on});

	} elsif ( $self->{stats}->{$self->{stattype}} eq ' ' ) {
		$self->{logger}->add_info($self->{message_id},'PM_4', "$self->{obr_test} ( $ibx )");
		$self->{trace}->{add}->( 'PIE_CANCELLED_ORDER') if ($self->{trace}->{trace_on});
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('VAR $self->{obr_test}: '.$self->{obr_test},
					'VAR $ibx: '.$ibx,
					'VAR $dber: '.$self->{'db'}->Error(),
					'VAR $los: '.$los,
					'VAR $trxface: '.$trxface
		);

		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return ( $los, $trxface );
}

sub set_task_indicator {
	my $self      = shift;
	my $ordtable  = shift;
	my $ibx       = shift;
	my $sql;

	$self->{trace}->{add}->("ARG ORDTABLE: $ordtable","ARG ibx: $ibx") if ($self->{trace}->{trace_on});

	my $task_count = 0;
	my $results    = [];
	eval { $results = $self->{'db'}->exec_sql(
				"SELECT COUNT(ibex) AS task_count ".
				"FROM $ordtable ".
				"WHERE ibex = '$ibx' ".
				"AND site = $self->{msh_site} ".
				"AND status = '10'");
	};

	if ($@) {
		print STDERR __PACKAGE__."::set_task_indicator() $@".(caller())[0]."\r\n";
	}

	$task_count += (exists $results->[0]->{'task_count'} ? $results->[0]->{'task_count'} : 0);

	$self->{trace}->{add}->("VAR TASK_COUNT: $task_count") if ($self->{trace}->{trace_on});
	if ( ! $task_count ) {
		$sql =  "UPDATE pat ".
			"SET ord47 = 'N' ".
			"WHERE ibex = '$ibx' ".
			"AND site = $self->{msh_site}";
	} else {
		$sql =  "UPDATE pat ".
			"SET ord47 = 'Y' ".
			"WHERE ibex = '$ibx' ".
			"AND site = $self->{msh_site}";
	}

	eval { $results = $self->{'db'}->exec_sql( $sql );};
	if ($@) {
		print STDERR __PACKAGE__."::set_task_indicator() $@".(caller())[0]."\r\n";
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}


## Supported Fields for all message types ###
## Used in CGI programs
##
## ibex6i.ibx
## ibex6o.ibx
## ibex6p.ibx
##

sub supported_fields {
	my $self    = shift;
	my $type    = shift;
	my $product = shift || 'PulseCheck';
        my $site_labels = shift || {'gender' => 'Gender', # Historical defaults
                                   };

	my %fields;

	if (lc($type) =~ /^adt/i && lc($product) eq 'pulsecheck') { ## ADT
		%fields = (
			'@allergy.type_code'       => 'Allergy Type',
        		'@allergy.code'            => 'Allergy Code',
        		'@allergy.name'            => 'Allergy Name',
        		'@allergy.parent_type_code' => 'Allergy Parent Drug Code Type',
        		'@allergy.parent_code'      => 'Allergy Parent Drug Code',
        		'@allergy.parent_name'      => 'Allergy Parent Drug Name',
        		'@allergy.reaction'        => 'Allergy Reaction',
        		'@allergy.severity'        => 'Allergy Severity',
        		'@allergy.cmt'             => 'Allergy Comment',
        		'@allergy.source'          => 'Allergy Source',
        		'@allergy.action'          => 'Allergy Action Code (A60)',
        		'@allergy.cat_type'        => 'Allergy Identifier',
                        '@custom_indicators.observation_identifier_id' => 'Custom Indicator Type',
                        '@custom_indicators.observation_identifier_text' => 'Custom Indicator Description',
                        '@custom_indicators.observation_sub_id' => 'Custom Indicator Observation Sub ID',
                        '@custom_indicators.observation_value_id' => 'Custom Indicator Code Set Value',
                        '@custom_indicators.observation_value_text' => 'Custom Indicator Code Set Description',
        		'@medication.cat_type'     => 'Medication Identifier',
        		'@medication.type_code'    => 'Medication Type',
        		'@medication.code'         => 'Medication Code',
        		'@medication.name'         => 'Medication Name',
        		'@medication.alternate_code'  => 'Alternate Medication Code',
        		'@medication.alternate_name'  => 'Alternate Medication Name',
        		'@medication.alternate_type_code' => 'Alternate Medication Type',
        		'@medication.reaction'     => 'Medication Comment',
        		'@medication.route'        => 'Medication Route',
        		'@medication.dose'         => 'Medication Dose',
        		'@medication.dose_form_code' => 'Medication Dose Form Code',
        		'@medication.units'        => 'Medication Units',
        		'@medication.schedule'     => 'Medication Schedule',
        		'@medication.last_taken'   => 'Medication Last Taken',
			'@medication.action'       => 'Medication Action Code',
        		'message.facility'         => 'Site Code',
        		'message.controlid'        => 'Message Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
        		'event.type'               => 'Message Event',
        		'message.type'             => 'Message Type',
        		'message.source'           => 'Message Source',
			'patient.regtime'          => 'Registration Time',
        		'patient.class'            => "Patient Class",
        		'patient.dob'              => "Patient's Date of Birth",
        		'patient.fname'            => "Patient's First Name",
        		'patient.mname'            => "Patient's Middle Name",
        		'patient.lname'            => "Patient's Last Name",
        		'patient.suffix'           => "Patient's Suffix",
        		'patient.acctnum'          => "Patient Account Number",
        		'patient.medrec'           => "Patient's Medical Record Number",
        		'patient.person'           => "Patient's Person ID",
        		'patient.assignauthority'  => "Patient's Assigning Authority",
        		'patient.race'             => "Patient's Race",
			'patient.ethnicity'        => "Patient's Ethnicity",
			'patient.gender_identity'   => "Patient's Gender Identity",
			'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.gender'           => "Patient's $site_labels->{'gender'}",
        		'patient.language'         => "Patient's Language",
        		'patient.addr1'            => "Patient's Street Address 1",
        		'patient.addr2'            => "Patient's Street Address 2",
        		'patient.city'             => "Patient's City",
        		'patient.state'            => "Patient's State",
        		'patient.zip'              => "Patient's Zip Code",
        		'patient.county'           => "Patient's County",
        		'patient.homephone'        => "Patient's Home Phone",
        		'patient.workphone'        => "Patient's Work Phone",
        		'patient.ssn'              => "Patient's Social Security Number",
        		'patient.admitarea'        => "Patient's Admit Area",
        		'patient.admitroom'        => "Patient's Admit Room",
        		'patient.admitcode'        => "Patient's Admission Source",
        		'patient.attdrid'          => "Attending Doctor ID",
        		'patient.attdrfirst'       => "Attending Doctor First Name",
        		'patient.attdrlast'        => "Attending Doctor Last Name",
        		'patient.admdrid'          => "Admitting Doctor ID",
        		'patient.admdrfirst'       => "Admitting Doctor First Name",
        		'patient.admdrlast'        => "Admitting Doctor Last Name",
        		'patient.refdrid'          => "Referring Doctor ID",
        		'patient.refdrfirst'       => "Referring Doctor First Name",
        		'patient.refdrlast'        => "Referring Doctor Last Name",
        		'patient.paycode'          => "Patient's Payment Code",
        		'patient.complaint'        => "Patient's Admitting Diagnosis",
        		'patient.ttranscode'       => "Patient's Triage Transport",
        		'patient.withdraw'         => "Patient's Consent to Withdraw Information",
        		'patient.mergeacctnum'     => "Patient Merge Account Number",
        		'patient.mergemedrec'      => "Patient's Merge Medical Record Number",
        		'patient.custom_insurance_id' => "Patient's Custom Insurance ID",
        		'patient.unit'             => "Patient's Visit Number",
        		'patient.anotes'           => "Triage Notes",
        		'patient.anycode1'         => "Patient Custom Code 1",
        		'patient.anycode2'         => "Patient Custom Code 2",
        		'patient.anycode3'         => "Patient Custom Code 3",
        		'patient.anycode4'         => "Patient Custom Code 4",
        		'patient.anycode5'         => "Patient Custom Code 5",
        		'patient.anycode6'         => "Patient Custom Code 6",
        		'patient.anycode7'         => "Patient Custom Code 7",
			'patient.anycode8'         => "Patient Custom Code 8",
            'patient.altvisitnum'      => "Patient's Alternate Visit Number",
			'guarantor.name'           => "Guarantor Name",
			'guarantor.address'        => "Guarantor Address",
			'guarantor.homephone'      => "Guarantor Home Phone Number",
			'guarantor.relation'       => "Guarantor Relationship",
			'guarantor.ssn'            => "Guarantor Social Security Number",
			'guarantor.employer'       => "Guarantor Employer Name",
			'guarantor.empaddress'     => "Guarantor Employer Address",
			'guarantor.empphone'       => "Guarantor Employer Phone Number",
			'nextofkin.name'           => "Next-of-Kin Name",
			'nextofkin.relation'       => "Next-of-Kin Relationship",
			'nextofkin.address'        => "Next-of-Kin Address",
			'nextofkin.homephone'      => "Next-of-Kin Home Phone Number",
			'nextofkin.workphone'      => "Next-of-Kin Business Phone Number",
			'insurance.planid'         => "Insurance Plan ID",
			'insurance.companyname'    => "Insurance Company Name",
			'insurance.companyaddress' => "Insurance Company Address",
			'insurance.companyphone'   => "Insurance Company Phone Number",
			'insurance.groupnumber'    => "Group Number",
			'insurance.authorization'  => "Authorization Information",
			'insurance.name'           => "Insured's Name",
			'insurance.relation'       => "Insured's Relationship to Patient",
			'insurance.policynumber'   => "Policy Number",
			'insurance.planexpiration' => "Insurance Expiration Date",
			'insurance.planeffective'  => "Insurance Effective Date"
		);
	} elsif (lc($type) =~ /^problemlist/i && lc($product) eq 'pulsecheck') { ## PPR - Problem List
		%fields = (
        		'message.facility'         => 'Site Code',
        		'message.controlid'        => 'Message Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
        		'message.event'            => 'Message Event',
        		'message.source'           => 'Message Source',
        		'patient.class'            => "Patient Class",
        		'patient.fname'            => "Patient's First Name",
        		'patient.lname'            => "Patient's Last Name",
        		'patient.acctnum'          => "Patient Account Number",
        		'patient.medrec'           => "Patient's Medical Record Number",
        		'patient.attdrid'          => "Attending Doctor ID",
        		'patient.attdrfirst'       => "Attending Doctor First Name",
        		'patient.attdrlast'        => "Attending Doctor Last Name",
        		'patient.admdrid'          => "Admitting Doctor ID",
        		'patient.admdrfirst'       => "Admitting Doctor First Name",
        		'patient.admdrlast'        => "Admitting Doctor Last Name",
        		'patient.refdrid'          => "Referring Doctor ID",
        		'patient.refdrfirst'       => "Referring Doctor First Name",
        		'patient.refdrlast'        => "Referring Doctor Last Name",
			'@problem.actioncode'	   => 'Problem Action Code',
			'@problem.actiondate'	   => 'Problem Action Date',
			'@problem.code' 	   => 'Problem Code',
			'@problem.description' 	   => 'Problem Description',
			'@problem.codesource' 	   => 'Problem Source ID',
			'@problem.instanceid' 	   => 'Problem Instance ID',
			'@problem.episodeid' 	   => 'Problem Episode ID',
			'@problem.resolutiondate'  => 'Problem Resolution Date',
			'@problem.statuscode'      => 'Problem Status Code',
			'@problem.statusdesc'      => 'Problem Status Description',
			'@problem.statussource'    => 'Problem Status Source',
			'@problem.onsetdate'       => 'Problem Onset Date',
			'@problem.comment'         => 'Problem Comment',
			'linked.problemcomments'   => 'Problem Comment Segment Link'
                );
	} elsif (lc($type) =~ /^mfu/i && lc($product) eq 'pulsecheck') { ## MFU
		%fields = (
			'message.type'        => 'Message Type',
			'message.facility'    => 'Site Code',
			'message.event'       => 'Master File Type',
			'message.controlid'   => 'Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
        		'message.source'           => 'Message Source',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
			'masterfile.event'    => 'Entry Action Type',
			'entry.primaryid'     => 'Entry Primary ID',
			'svc.code'            => 'Service Code',
			'svc.department'      => 'Service Department Code',
			'svc.department_name' => 'Service Department Description',
			'svc.chgcode'         => 'Service Charge Code',
			'svc.name'            => 'Service Description',
			'svc.cpt'             => 'Service CPT Code',
			'svc.status'          => 'Service Active/Inactive Status',
			'svc.amt'             => 'Service Cost',
			'svc.maxqty'          => 'Service Maximum Quantity',
			'@query.screen'       => 'Meditech Query Screen Mnemonic',
			'@query.mnemonic'     => 'Query Mnemonic',
			'@query.description'  => 'Query Description',
			'@query.required'     => 'Query Is Required Flag',
			'@query.type'         => 'Query Display Type',
			'@query.maxlength'    => 'Query Maximum Length',
			'@query.value'        => 'Query Default Value',
			'ordcodes.typename'   => 'Order Code Set Description',
			'@ordcode.id'         => 'Order Code ID',
			'@ordcode.name'       => 'Order Code Description',
			'fax.hospid'          => 'Physician Hospital ID',
			'fax.last'            => 'Physician Last Name',
			'fax.first'           => 'Physician First Name',
			'fax.status'          => 'Physician Active/Inactive Status',
			'fax.email'           => 'Physician E-mail Address',
			'fax.phone'           => 'Physician Office Phone Number',
			'fax.fax'             => 'Physician Office Fax Number',
			'fax.page'            => 'Physician Pager Number',
			'fax.apager'          => 'Physician Alpha-Pager',
			'fax.addr1'           => 'Physician Office Street Address 1',
			'fax.addr2'           => 'Physician Office Street Address 2',
			'fax.city'            => 'Physician Office City',
			'fax.state'           => 'Physician Office State',
			'fax.zip'             => 'Physician Office Zip Code',
			'fax.faxtype'         => 'Physician Specialty Code',
			'fax.direct_address'  => 'Physician Direct Address',
			'frm.ndc'             => 'Formulary Drug NDC/DIN Code',
			'frm.drugname'        => 'Formulary Drug Description',
			'frm.alienkey'        => 'Formulary Drug Client Code',
			'frm.multum'          => 'Formulary Drug Multum Code',
			'frm.type'            => 'Formulary Drug Type',
        		'patient.class'       => "Patient Class"
		);
	} elsif (lc($type) =~ /^order/i && lc($product) eq 'pulsecheck') { ## ORDER NUMBER
		%fields = (
			'message.type'          => 'Message Type',
			'message.event'         => 'Message Event',
			'message.facility'      => 'Site Code',
			'message.controlid'   => 'Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
        	'message.source'           => 'Message Source',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
			'order.acctnum'	=> 'Patient Account Number',
			'order.errormessage'    => 'Order Failed Error Message',
			'order.HISordernumber'  => 'HIS Order Number',
			'order.ibexordernumber' => 'Pulsecheck Order Number',
        	'patient.class'       => "Patient Class"
		);

	} elsif (lc($type) =~ /^results/i && lc($product) eq 'pulsecheck') { ## RESULTS
		%fields = (
			'result.message type'              => 'Message Type',
			'message.event'                    => 'Message Event',
			'message.facility'      => 'Site Code',
			'message.controlid'   => 'Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
        		'message.source'           => 'Message Source',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
			'result.facility'                  => 'Site Code',
			'result.medrec'                    => 'Medical Record Number',
			'result.lastname'                  => "Patient's Last Name",
			'result.firstname'                 => "Patient's First Name",
			'result.account number'            => 'Account Number',
			'@results.source'                  => 'Result Type',
			'@results.status'                  => 'Order Status Code',
			'@results.status description'      => 'Order Status Description',
			'@results.order number'            => 'Result Order Number',
			'@results.code'                    => 'Result Code',
			'@results.name'                    => 'Result Description',
			'@results.department'              => 'Result Department',
			'@results.alternate code'          => 'Result Alternate Code',
			'@results.alternate text'          => 'Result Alternate Text',
			'@results.alternate code system name' => 'Result Alternate Code System Name',
			'@results.observation date'        => 'Result Collected Date and Time',
			'@results.specimen date'           => 'Specimen Received Date and Time',
			'@results.ordering provider ID'    => 'Ordering Provider Hospital ID',
			'@results.ordering provider lname' => 'Ordering Provider Last Name',
			'@results.ordering provider fname' => 'Ordering Provider First Name',
			'@tests.code'                      => 'Measurement Code',
			'@tests.code system name'          => 'Measurement Code System Name',
			'@tests.alternate code'            => 'Measurement Alternate Code',
			'@tests.alternate description'     => 'Measurement Alternate Description',
			'@tests.alternate code system name'=> 'Measurement Alternate Code System Name',
			'@tests.organization name'         => 'Measurement Performing Organization Name',
			'@tests.organization street1'      => 'Measurement Performing Organization Street1',
			'@tests.organization street2'      => 'Measurement Performing Organization Street2',
			'@tests.organization city'      => 'Measurement Performing Organization City',
			'@tests.organization state'      => 'Measurement Performing Organization State',
			'@tests.organization zip'      => 'Measurement Performing Organization Zip',
			'@tests.name'                      => 'Measurement Description',
			'@tests.range'                     => 'Measurement Range',
			'@tests.result'                    => 'Measurement Value',
			'@tests.status'                    => 'Measurement Status',
			'@tests.units'                     => 'Measurement Units',
			'@tests.text'                      => 'Result Text Line',
			'@tests.flag'                      => 'Measurement Abnormal Flag',
			'@tests.date'                      => 'Measurement Date and Time',
			'@tests.comment'                   => 'Result Comment Line',
        		'patient.class'       		   => "Patient Class"
		);
	} elsif (lc($type) =~ /^stats/i && lc($product) eq 'pulsecheck') { ## STATUS
		%fields = (
			'result.message type'      => 'Message Type',
			'message.event'            => 'Message Event',
			'message.facility'         => 'Site Code',
			'message.controlid'        => 'Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
        	'message.source'           => 'Message Source',
			'result.facility'          => 'Site Code',
			'result.medrec'            => 'Medical Record Number',
			'result.lastname'          => "Patient's Last Name",
			'result.firstname'         => "Patient's First Name",
			'result.account number'    => 'Account Number',
			'@results.source'          => 'Result Type',
			'@results.status'          => 'Order Status Code',
			'@results.status description'  => 'Order Status Description',
			'@results.order date'      => 'Order Placed Date and Time',
			'@results.order number'    => 'Result Order Number',
			'@results.code'            => 'Result Code',
			'@results.name'            => 'Result Description',
			'@results.department'      => 'Result Department',
			'@results.specimen date'   => 'Specimen Received Date and Time',
			'@results.entry user ID'	       => 'Entry User Hospital ID', 
			'@results.entry user lname'	       => 'Entry User Last Name', 
			'@results.entry user fname'        => 'Entry User First Name', 
			'@results.ordering provider ID'        => 'Ordering Provider Hospital ID',
			'@results.ordering provider lname'     => 'Ordering Provider Last Name',
			'@results.ordering provider fname'     => 'Ordering Provider First Name',
			'@results.cancelreason'                => 'Reason for Cancel',
			'@medications.order number'            => 'Medication Order Number',
			'@medications.code'                    => 'Medication Code',
			'@medications.name'                    => 'Medication Description',
			'@medications.department'              => 'Medication Order Department',
			'@medications.specimen date'           => 'Medication Order Date and Time',
			'@medications.ordering provider ID'    => 'Ordering Provider Hospital ID',
			'@medications.ordering provider lname' => 'Ordering Provider Last Name',
			'@medications.ordering provider fname' => 'Ordering Provider First Name',
			'@medications.entry user ID'	       => 'Entry User Hospital ID',
			'@medications.entry user lname'	       => 'Entry User Last Name',
			'@medications.entry user fname'        => 'Entry User First Name',
			'@medications.dose'                    => 'Medication Order Dosage',
			'@medications.units'                   => 'Medication Order UOM',
			'@medications.notes'                   => 'Medication Order Comments',
			'@medications.repeat'                  => 'Medication Order Repeat',
			'@medications.route'                   => 'Medication Order Route',
			'@medications.schedule'                => 'Medication Order Schedule',
			'patient.class'       		           => "Patient Class"
		);
	} elsif (lc($type) =~ /^rcr/i && lc($product) eq 'pulsecheck') { ## RCR
		%fields = (
        	'message.event'            => 'MSG event',
		'message.facility'         => 'Site Code',
		'message.controlid'        => 'Control ID',
		'message.fieldseparator'   => 'Field Separator',
		'message.delimiters'       => 'HL7 Delimiters',
		'message.sendapp'          => 'Sending Application',
		'message.receivefacility'  => 'Receiving Facility',
		'message.datetime'         => 'Message Date Time',
		'message.type'             => 'Message type',
		'message.processid'        => 'Process ID',
		'message.versionid'        => 'HL7 Version',
		'message.ackcode'          => 'ACK Code',
		'message.textmsg'          => 'HL7 Response Message',
        	'message.source'           => 'Message Source',
        	'patient.dob'              => "Patient's Date of Birth",
        	'patient.fname'            => "Patient's First Name",
        	'patient.mname'            => "Patient's Middle Name",
        	'patient.lname'            => "Patient's Last Name",
        	'patient.acctnum'          => "Patient Account Number",
        	'patient.pidmedrec'        => "Patient's Medical Record Number",
        	'patient.medrec'           => "Patient's Medical Record Number",
        	'patient.person'           => "Patient's Person ID",
        	'patient.race'             => "Patient's Race",
		'patient.ethnicity'        => "Patient's Ethnicity",
        	'patient.gender'           => "Patient's $site_labels->{'gender'}",
		'patient.gender_identity'   => "Patient's Gender Identity",
		'patient.sexual_orientation' => "Patient's Sexual Orientation",
        	'patient.language'         => "Patient's Language",
        	'patient.addr1'            => "Patient's Street Address 1",
        	'patient.addr2'            => "Patient's Street Address 2",
        	'patient.city'             => "Patient's City",
        	'patient.state'            => "Patient's State",
        	'patient.zip'              => "Patient's Zip Code",
        	'patient.county'           => "Patient's County",
        	'patient.homephone'        => "Patient's Home Phone",
        	'patient.workphone'        => "Patient's Work Phone",
        	'patient.ssn'              => "Patient's Social Security Number",
        	'patient.admitarea'        => "Patient's Admit Area",
        	'patient.admitroom'        => "Patient's Admit Room",
        	'patient.admitcode'        => "Patient's Admission Source",
        	'patient.attdrid'          => "Attending Doctor ID",
        	'patient.attdrfirst'       => "Attending Doctor First Name",
        	'patient.attdrlast'        => "Attending Doctor Last Name",
        	'patient.attdrmid'         => "Attending Doctor Middle Name",
        	'patient.admdrid'          => "Admitting Doctor ID",
        	'patient.admdrfirst'       => "Admitting Doctor First Name",
        	'patient.admdrlast'        => "Admitting Doctor Last Name",
        	'patient.admdrmid'         => "Admitting Doctor Middle Name",
        	'patient.refdrid'          => "Referring Doctor ID",
        	'patient.refdrfirst'       => "Referring Doctor First Name",
        	'patient.refdrlast'        => "Referring Doctor Last Name",
        	'patient.refdrmid'         => "Referring Doctor Middle Name",
        	'patient.othdrid'          => "Other Doctor ID",
        	'patient.othdrfirst'       => "Other Doctor First Name",
        	'patient.othdrlast'        => "Other Doctor Last Name",
        	'patient.othdrmid'         => "Other Doctor Middle Name",
        	'patient.admitdt'          => "Admit Date/time",
        	'patient.mtechvisit'       => "Mtech Visit Num",
        	'patient.class'            => "Patient Class",
        	'patient.dischargedttime'  => "Discharge Date and time",
        	'patient.visitreason'      => "Visit Reason",
        	'@tests.name'              => 'Measurement Description',
        	'@tests.range'             => 'Measurement Range',
        	'@tests.result'            => 'Measurement Value',
        	'@tests.status'            => 'Measurement Status',
        	'@tests.units'             => 'Measurement Units',
        	'@tests.text'              => 'Result Text Line',
        	'@tests.flag'              => 'Measurement Abnormal Flag',
        	'@tests.date'              => 'Measurement Date and Time',
        	'@tests.comment'           => 'Result Comment Line',
        	'result.facility'          => 'Site Code',
        	'result.medrec'            => 'Medical Record Number',
        	'result.lastname'          => "Patient's Last Name",
        	'result.firstname'                 => "Patient's First Name",
        	'result.account number'            => 'Account Number',
        	'results.source'                   =>'Result Type',
        	'results.status'                   => 'Order Status Code',
        	'results.order date'			 => 'Result Order Date',
        	'results.order control'	       => 'Result Order Control',
        	'results.order number'             => 'Result Order Number',
        	'results.code'                     => 'Result ID',
        	'results.result code'              => 'Result Code',
        	'results.report'                   => 'Result Report',
        	'results.name'                     => 'Result Description',
        	'results.department'               => 'Result Department',
        	'results.observation date'         => 'Result Collected Date and Time',
        	'results.specimen date'            => 'Specimen Received Date and Time',
        	'results.ordering provider ID'     => 'Ordering Provider Hospital ID',
        	'results.ordering provider lname'  => 'Ordering Provider Last Name',
        	'results.ordering provider fname'  => 'Ordering Provider First Name',
        	'results.ordering provider mname'  => 'Ordering Provider Middle Name',
        	'results.lab prefix'               => 'Lab Prefix',
        	'@medication.type_code'    		 => "Medication Type",
        	'@medication.code'         		 => "Medication Code",
        	'@medication.name'         		 => "Medication Name",
        	'@ordcode.id'				 => "Order code id",
        	'@ordcode.name'				 => "Order code name",
        	'@allergy.type_code'               => "Allergy type Code",
        	'department.type'                  => "Department",
        	'department.unique doc num'        => "Unique Doctor Number",
        	'department.dictatedid'            => "Dictating DR ID",
        	'department.dictatedlast'          => "Dictating DR Last",
        	'department.dictatedfirst'         => "Dictating DR FIRST",
        	'department.dictatedmid'           => "Dictating DR Middle",
        	'department.origindate'            => "Origin Date",
        	'department.transcriptdate'        => "Transcription Date",
        	'department.contenttype'           => "Content Type",
        	'order.givecode'                   => "Order Give Code",
        	'order.giveamt'                    => "Order Give Amt",
        	'order.giveunit'                   => "Order Give Unit",
        	'order.orderid'                    => "Order ID",
        	'order.orderidlast'                => "Order ID Last",
        	'order.orderidfirst'               => "Order ID First",
        	'order.givepertimeunit'            => "Give Per Time Unit",
        	'order.code'                       => "Order Code",
        	'order.name'                       => "Order Name",
        	'order.route'                      => "Order Route"
		);
	} elsif ($type =~ /^ecd/i && lc($product) eq 'pulsecheck' ) {
		%fields = (
		        'message.fieldseparator'   => 'Field Separator',
		        'message.delimiters'       => 'Message Delimiters',
		        'message.encodechars'      => 'Encoding Characters',
		        'message.sendapp'          => 'Sending Application',
		        'message.sendapplication'  => 'Sending Application',
		        'message.facility'         => 'Sending Facility',
		        'message.sendfacility'     => 'Sending Facility',
		        'message.receiveapplication' => 'Receiving Application',
		        'message.receivefacility'  => 'Receiving Facility',
		        'message.datetime'         => 'Date and Time',
        		'message.processid'        => 'Process ID',
        		'message.controlid'        => 'Message Control ID',
        		'message.event'            => 'Message Event',
        		'message.ackcode'          => 'ACK Code',
        		'message.type'             => 'Message Type',
			'message.txtmsg'           => 'HL7 Response Message',
			'message.versionid'        => 'Version ID',
			'message.sequencenumber'   => 'Sequence Number',
			'message.continuation'     => 'Continuation Pointer',
        		'event.typecode'           => "Event type code",
        		'event.planneddatetime'    => "Event planned date and time",
        		'event.reasoncode'         => "Event reason code",
        		'event.operatorid'         => "Event operator id",
        		'event.occured'            => "Event occured",
        		'event.recorddatetime'     => "Event recorded date",
        		'patient.setid'            => "Patient set id",
        		'patient.dob'              => "Patient's Date of Birth",
        		'patient.fname'            => "Patient's First Name",
        		'patient.mname'            => "Patient's Middle Name",
        		'patient.lname'            => "Patient's Last Name",
        		'patient.suffix'           => "Patient's Suffix",
        		'patient.acctnum'          => "Patient Account Number",
        		'patient.medrec'           => "Patient's Medical Record Number",
        		'patient.person'           => "Patient's Person ID",
        		'patient.race'             => "Patient's Race",
			'patient.ethnicity'        => "Patient's Ethnicity",
        		'patient.gender'           => "Patient's $site_labels->{'gender'}",
         		'patient.gender_identity'   => "Patient's Gender Identity",
                	'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.language'         => "Patient's Language",
        		'insurance.addr1'            => "Patient's Street Address 1",
        		'insurance.addr2'            => "Patient's Street Address 2",
        		'insurance.city'             => "Patient's City",
        		'insurance.state'            => "Patient's State",
        		'patient.zip'              => "Patient's Zip Code",
        		'patient.homephone'        => "Patient's Home Phone",
        		'patient.ssn'              => "Patient's Social Security Number",
        		'patient.admitarea'        => "Patient's Admit Area",
        		'patient.admitroom'        => "Patient's Admit Room",
        		'patient.admitcode'        => "Patient's Admission Source",
        		'patient.paycode'          => "Patient's Payment Code",
        		'patient.complaint'        => "Patient's Admitting Diagnosis",
        		'patient.unit'             => "Patient's Visit Number",
			'patient.doctor'           => "Patient's ER Doctor",
        		'patient.resident'         => "Patient's ER Resident",
        		'patient.ward'             => "Patient's Ward",
        		'patient.bed'              => "Patient's Bed",
        		'patient.exitcode'         => "Patient's Exit Code",
        		'patient.exitdate'         => "Patient's Exit Date",
        		'patient.exittype'         => "Patient's Exit Type",
       			'patient.setpv1id'         => "Patient visit set id",
       			'patient.admittype'        => "Patient visit admit type",
       			'patient.vip'              => "Patient VIP",
       			'patient.service'          => "Patient service",
       			'patient.servicingfacility'=> "Patient servicing Facility",
       			'patient.admitdatetime'    => "Patient admit date and time",
       			'patient.dischargeddatetime' => "Patient discharged date and time",
       			'@hgtwgt.setid'               => "Patient weight setid",
       			'@hgtwgt.desc'                => "Patient weight description",
       			'@hgtwgt.value'               => "Patient weight value",
       			'@hgtwgt.units'               => "Patient weight units",
       			'@hgtwgt.status'              => "Patient weight status",
        		'@transaction.setid'         => "Transaction setid",
        		'@transaction.transactionid' => "Transaction id",
        		'@transaction.batchid'       => "Batch setid",
        		'@transaction.transactiondate' => "Transaction date",
        		'@transaction.postingdate'     => "Posting Date",
        		'@transaction.transactiontype' => "Transaction type",
        		'@transaction.alienkey'        => "Transaction key",
        		'@transaction.name'            => "Transaction name",
        		'@transaction.descriptionalt'  => "Transaction alternate description",
        		'@transaction.qty'         => "Transaction qty",
        		'@transaction.amt'         => "Transaction amt",
        		'@transaction.unitamount'  => "Transaction unit amount",
        		'@transaction.dept'        => "Transaction department",
        		'@transaction.insuranceamount' => "Transaction insurance amout",
        		'@transaction.cptmods'         => "Transaction cpt mods",
        		'@transaction.feeschedule'     => "Transaction fee schedule",
        		'@transaction.patienttype'     => "Transaction patient type",
        		'@transaction.diagnosis_code'  => "Transaction diagnosis code",
			'@transaction.diagnosis_code_name'  => "Transaction diagnosis code description",
			'@transaction.diagnosis_code_type'  => "Transaction diagnosis code system",
        		'@transaction.performedbycode' => "Transaction performed by",
        		'@transaction.orderedbycode'   => "Transaction ordered by",
        		'@transaction.unitcost'        => "Transaction unit cost",
        		'@transaction.fillerordernum'  => "Transaction filler order number",
        		'@transaction.enteredbycode'   => "Transaction entered by code",
        		'@transaction.procedurecode'   => "Transaction procedure code",
        		'@transaction.modifier'        => "Transaction modifier",
        		'insurance.class'           => "Patient Class",
        		'insurance.hospitalservice' => "Hospital Service",
        		'insurance.ambulatorystatus' => "Ambulatory Status",
        		'insurance.type'            => "Patient Type",
        		'insurance.admitdoctor'     => "Admitting Doctor Full Name",
        		'patient.erdoctor'          => "ER Attending Doctor Full Name",
        		'insurance.referdoctor'     => "Referring Doctor Full Name",
        		'insurance.consultdoctor'   => "Consulting Doctor Full Name",
          		'@diagnosis.setid'          => "Diagnosis setid",
          		'@diagnosis.method'         => "Diagnosis method",
          		'@diagnosis.code'           => "Diagnosis code",
          		'@diagnosis.name'           => "Diagnosis description",
			'@diagnosis.code_type'      => "Diagnosis code system",
          		'@diagnosis.trxdate'        => "Diagnosis date/time",
          		'@diagnosis.type'           => "Diagnosis type",
          		'@diagnosis.category'       => "Diagnosis category",
          		'@diagnosis.approvalindicator' => "Diagnosis approval indicator",
          		'@diagnosis.reviewcode'     => "Diagnosis review code",
          		'@diagnosis.outtype'        => "Diagnosis outlier type",
          		'@diagnosis.outdays'        => "Diagnosis outlier days",
          		'@diagnosis.outcost'        => "Diagnosis outlier cost",
          		'@diagnosis.versiontype'    => "Diagnosis version type/time",
          		'@diagnosis.priority'       => "Diagnosis priority",
          		'@diagnosis.clinician'       => "Diagnosis clinician",
          		'@diagnosis.classification' => "Diagnosis classification",
          		'@diagnosis.confidential'   => "Diagnosis confidential",
          		'@diagnosis.attestdatetime' => "Diagnosis attestation date/time",
          		'@diagnosis.identifier'     => "Diagnosis identifier",
          		'@diagnosis.actioncode'     => "Diagnosis action code",
 	        	'@procedure.setid'         => "Procedure setid",
          		'@procedure.method'        => "Procedure method",
          		'@procedure.alienkey'      => "Procedure code",
          		'@procedure.name'          => "Procedure description",
          		'@procedure.trxdate'       => "Procedure date/time",
          		'@procedure.type'          => "Procedure type",
          		'@procedure.minutes'       => "Procedure minutes",
          		'@procedure.anesthesiologist' => "Procedure anesthesiologist",
          		'@procedure.anesthesiacode'   => "Procedure anesthesia code",
          		'@procedure.anesthesiamins'   => "Procedure anesthesia minutes",
          		'@procedure.surgeon'        => "Procedure surgeon",
          		'@procedure.practitioner'   => "Procedure practitioner",
          		'@procedure.consentcode'    => "Procedure consent code",
          		'@procedure.priority'       => "Procedure priority",
          		'@procedure.diagnosis_code'       => "Procedure diagnosis code",
			'@procedure.diagnosis_code_name'       => "Procedure diagnosis code description",
			'@procedure.diagnosis_code_type'       => "Procedure diagnosis code system",
          		'@procedure.codemodifier'   => "Procedure code modifier",
          		'@procedure.drgtype'        => "Procedure DRG type",
          		'@procedure.tissuetypecode' => "Procedure tissue type code",
          		'@procedure.identifier'     => "Procedure identifier",
          		'@procedure.actioncode'     => "Procedure action code",
           		'@lynxpat.ibex'             => "Lynx Patient ID",
           		'@lynxpat.user'             => "Lynx User",
           		'@lynxpat.problem_id01'     => "Lynx Problem 01",
           		'@lynxpat.problem_id02'     => "Lynx Problem 02",
           		'@lynxpat.problem_id03'     => "Lynx Problem 03",
           		'@lynxpat.problem_id04'     => "Lynx Problem 04",
           		'@lynxpat.problem_id05'     => "Lynx Problem 05",
           		'@lynxpat.assessment_group' => "Lynx Assessment Group",
           		'@lynxpat.assessment_count' => "Lynx Assessment Count",
           		'@lynxpat.arrival_group'    => "Lynx Arrival Group",
           		'@lynxpat.disposition_group'=> "Lynx Disposition Group",
           		'@lynxpat.critical_care01'  => "Lynx Critical Care 01",
           		'@lynxpat.orders_group01'   => "Lynx Orders Group 01",
           		'@lynxpat.orders_group02'   => "Lynx Orders Group 02",
           		'@lynxpat.orders_group03'   => "Lynx Orders Group 03",
           		'@lynxpat.orders_group04'   => "Lynx Orders Group 04",
           		'@lynxpat.orders_group05'   => "Lynx Orders Group 05",
            		'@lynxpat.process_group01'  => "Lynx Process Group 01",
           		'@lynxpat.process_group02'  => "Lynx Process Group 02",
           		'@lynxpat.process_group03'  => "Lynx Process Group 03",
           		'@lynxpat.process_group04'  => "Lynx Process Group 04",
           		'@lynxpat.trxdate'          => "Lynx Transaction Date",
           		'@lynxpat.calc_lynx_level'  => "Lynx Calculate Lynx Level",
           		'@lynxpat.calc_level'       => "Lynx Calculate Level",
           		'@lynxpat.pick_level'       => "Lynx Pick Level",
           		'@lynxpat.calc_equal_pick'  => "Lynx Calculate Equal Pick",
           		'@lynxpat.override_description'  => "Lynx Override Description",
			'result.facility'                  => 'Site Code',
        		'result.medrec'                    => 'Medical Record Number',
        		'result.lastname'                  => "Patient's Last Name",
        		'result.firstname'                 => "Patient's First Name",
        		'result.account number'            => 'Account Number',
        		'@results.source'                  => 'Result Type',
        		'@results.status'                  => 'Order Status Code',
        		'@results.order number'            => 'Result Order Number',
        		'@results.code'                    => 'Result Code',
        		'@results.name'                    => 'Result Description',
        		'@results.department'              => 'Result Department',
        		'@results.observation date'        => 'Result Collected Date and Time',
        		'@results.specimen date'           => 'Specimen Received Date and Time',
        		'@results.ordering provider ID'    => 'Ordering Provider Hospital ID',
        		'@results.ordering provider lname' => 'Ordering Provider Last Name',
        		'@results.ordering provider fname' => 'Ordering Provider First Name',
			'@observation.setid'       => "Observation setid",
			'@observation.type'        => "Observation type",
			'@observation.code'        => "Observation code",
			'@observation.description' => "Observation description",
			'@observation.value'       => "Observation value",
			'@observation.units'       => "Observation units",
			'@observation.status'      => "Observation status",
			'insurance.planid'         => "Insurance Plan ID",
			'insurance.companyname'    => "Insurance Company Name",
			'insurance.companyaddress' => "Insurance Company Address",
			'insurance.companyphone'   => "Insurance Company Phone Number",
			'insurance.groupnumber'    => "Group Number",
			'insurance.authorization'  => "Authorization Information",
			'insurance.name'           => "Insured's Name",
			'insurance.relation'       => "Insured's Relationship to Patient",
			'insurance.policynumber'   => "Policy Number",
			'insurance.planexpiration' => "Insurance Expiration Date",
			'insurance.planeffective'  => "Insurance Effective Date",
          # 		'@signature.message'       => "Signature message",
           		'@signature.name'           => "Signature data",
		);
	} elsif ($type =~ /^bil/i && lc($product) eq 'pulsecheck' ) {
		%fields = (
		        'message.fieldseparator'   => 'Field Separator',
		        'message.delimiters'       => 'Message Delimiters',
		        'message.encodechars'      => 'Encoding Characters',
		        'message.sendapp'          => 'Sending Application',
		        'message.sendapplication'  => 'Sending Application',
		        'message.facility'         => 'Sending Facility',
		        'message.sendfacility'     => 'Sending Facility',
		        'message.receiveapplication' => 'Receiving Application',
		        'message.receivefacility'  => 'Receiving Facility',
		        'message.datetime'         => 'Date and Time',
        		'message.processid'        => 'Process ID',
        		'message.controlid'        => 'Message Control ID',
        		'message.event'            => 'Message Event',
        		'message.ackcode'          => 'ACK Code',
        		'message.type'             => 'Message Type',
        		'message.txtmsg'           => 'HL7 Response Message',
        		'message.versionid'        => 'Version ID',
        		#'message.sequencenumber'   => 'Sequence Number',
        		#'message.continuation'     => 'Continuation Pointer',
        		#'patient.setid'            => "Patient Set ID",
        		'patient.dob'              => "Patient's Date of Birth",
        		'patient.fname'            => "Patient's First Name",
        		'patient.mname'            => "Patient's Middle Name",
        		'patient.lname'            => "Patient's Last Name",
        		'patient.suffix'           => "Patient's Suffix",
        		'patient.acctnum'          => "Patient's Account Number",
        		'patient.medrec'           => "Patient's Medical Record Number",
        		'patient.person'           => "Patient's Person ID",
        		'patient.race'             => "Patient's Race",
			'patient.ethnicity'        => "Patient's Ethnicity",
        		'patient.gender'           => "Patient's $site_labels->{'gender'}",
  			'patient.gender_identity'   => "Patient's Gender Identity",
         		'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.language'         => "Patient's Language",
        		'insurance.addr1'          => "Patient's Street Address 1",
        		'insurance.addr2'          => "Patient's Street Address 2",
        		'insurance.city'           => "Patient's City",
        		'insurance.state'          => "Patient's State",
        		'patient.zip'              => "Patient's Zip Code",
        		'patient.homephone'        => "Patient's Home Phone",
        		'patient.ssn'              => "Patient's Social Security Number",
        		'patient.admitarea'        => "Patient's Admit Area",
        		'patient.admitroom'        => "Patient's Admit Room",
        		'patient.admitcode'        => "Patient's Admission Source",
        		'patient.paycode'          => "Patient's Payment Code",
        		'patient.complaint'        => "Patient's Admitting Diagnosis",
        		#'patient.unit'             => "Patient's Visit Number",
        		'patient.doctor'           => "Patient's ER Doctor",
        		'patient.resident'         => "Patient's ER Resident",
        		'patient.ward'             => "Patient's Ward",
        		'patient.bed'              => "Patient's Bed",
        		'patient.exitcode'         => "Patient's Exit Code",
        		'patient.exitdate'         => "Patient's Exit Date",
        		'patient.exittype'         => "Patient's Exit Type",
       			#'patient.setpv1id'         => "Patient Visit Set ID",
       			#'patient.admittype'        => "Patient Visit Admit Type",
       			#'patient.vip'              => "Patient VIP",
       			'patient.service'          => "Patient Service",
       			'patient.servicingfacility'=> "Patient Servicing Facility",
       			'patient.admitdatetime'    => "Patient Admit Date/Time",
       			'patient.dischargeddatetime' => "Patient Discharged Date/Time",
        		'@transaction.setid'         => "Transaction Set ID",
        		#'@transaction.transactionid' => "Transaction ID",
        		'@transaction.batchid'       => "Batch ID",
        		'@transaction.transactiondate' => "Transaction Date",
        		'@transaction.postingdate'     => "Posting Date",
        		'@transaction.transactiontype' => "Transaction Type",
        		'@transaction.alienkey'        => "Transaction Key",
        		'@transaction.name'            => "Transaction Name",
        		'@transaction.descriptionalt'  => "Transaction Alternate Description",
        		'@transaction.qty'             => "Transaction Quantity",
        		'@transaction.amt'             => "Transaction Amount",
        		#'@transaction.unitamount'      => "Transaction Unit Amount",
        		'@transaction.dept'            => "Transaction Department",
        		#'@transaction.insuranceamount' => "Transaction Insurance Amount",
        		'@transaction.cptmods'         => "Transaction CPT Mods",
        		#'@transaction.feeschedule'     => "Transaction Fee Schedule",
        		#'@transaction.patienttype'     => "Transaction Patient Type",
        		'@transaction.diagnosislist'   => "Transaction Diagnosis List",
        		'@transaction.performedbycode' => "Transaction Performed By",
        		'@transaction.orderedbycode'   => "Transaction Ordered By",
        		#'@transaction.unitcost'        => "Transaction Unit Cost",
        		#'@transaction.fillerordernum'  => "Transaction Filler Order Number",
        		#'@transaction.enteredbycode'   => "Transaction Entered by Code",
        		'@transaction.procedurecode'   => "Transaction Procedure Code",
        		'@transaction.modifier'        => "Transaction Modifier",
        		'@diagnosis.setid'          => "Diagnosis Set ID",
        		#'@diagnosis.method'         => "Diagnosis Method",
        		'@diagnosis.alienkey'       => "Diagnosis Code",
        		'@diagnosis.name'           => "Diagnosis Description",
        		'@diagnosis.trxdate'        => "Diagnosis Date/Time",
        		'@diagnosis.type'           => "Diagnosis Type",
        		#'@diagnosis.category'       => "Diagnosis Category",
        		#'@diagnosis.approvalindicator' => "Diagnosis Approval Indicator",
        		#'@diagnosis.reviewcode'     => "Diagnosis Review Code",
        		#'@diagnosis.outtype'        => "Diagnosis Outlier Type",
        		#'@diagnosis.outdays'        => "Diagnosis Outlier Days",
        		#'@diagnosis.outcost'        => "Diagnosis Outlier Cost",
        		#'@diagnosis.versiontype'    => "Diagnosis Version Type/Time",
        		'@diagnosis.priority'       => "Diagnosis Priority",
        		'@diagnosis.clinician'       => "Diagnosis Clinician",
        		'@diagnosis.classification' => "Diagnosis Classification",
         		#'@diagnosis.confidential'   => "Diagnosis Confidential",
        		#'@diagnosis.attestdatetime' => "Diagnosis Attestation Date/Time",
         		#'@diagnosis.identifier'     => "Diagnosis Identifier",
         		#'@diagnosis.actioncode'     => "Diagnosis Action Code",
 	        	'@procedure.setid'         => "Procedure Set ID",
 	        	#'@procedure.method'        => "Procedure Method",
 	        	'@procedure.alienkey'      => "Procedure Code",
 	        	'@procedure.name'          => "Procedure Description",
 	        	'@procedure.trxdate'       => "Procedure Date/Time",
 	        	#'@procedure.type'          => "Procedure Type",
 	        	#'@procedure.minutes'       => "Procedure Minutes",
 	        	#'@procedure.anesthesiologist' => "Procedure Anesthesiologist",
 	        	#'@procedure.anesthesiacode'   => "Procedure Anesthesia Code",
 	        	#'@procedure.anesthesiamins'   => "Procedure Anesthesia Minutes",
 	        	#'@procedure.surgeon'        => "Procedure Surgeon",
 	        	'@procedure.practitioner'   => "Procedure Practitioner",
 	        	#'@procedure.consentcode'    => "Procedure Consent Code",
 	        	#'@procedure.priority'       => "Procedure Priority",
 	        	#'@procedure.diagcode'       => "Procedure Diagnosis Code",
 	        	'@procedure.codemodifier'   => "Procedure Code Modifier",
 	        	#'@procedure.drgtype'        => "Procedure DRG Type",
 	        	#'@procedure.tissuetypecode' => "Procedure Tissue Type Code",
 	        	#'@procedure.identifier'     => "Procedure Identifier",
 	        	#'@procedure.actioncode'     => "Procedure Action Code",
 	        	'@observation.setid'       => "Observation Setid",
 	        	'@observation.type'        => "Observation Type",
 	        	#'@observation.code'        => "Observation Code",
 	        	'@observation.description' => "Observation Description",
 	        	'@observation.value'       => "Observation Value",
 	          '@observation.units'       => "Observation Units",
 	          '@observation.status'      => "Observation Status",
        		'insurance.class'           => "Patient Class",
        		'insurance.hospitalservice' => "Hospital Service",
        		'insurance.ambulatorystatus' => "Ambulatory Status",
        		'insurance.type'            => "Patient Type",
        		'insurance.admitdoctor'     => "Admitting Doctor Full Name",
        		'insurance.attenddoctor'    => "Attending Doctor Full Name",
        		'insurance.referdoctor'     => "Referring Doctor Full Name",
        		'insurance.consultdoctor'   => "Consulting Doctor Full Name",
 	          'insurance.planid'         => "Insurance Plan ID",
 	          'insurance.companyname'    => "Insurance Company Name",
 	          'insurance.companyaddress' => "Insurance Company Address",
 	          'insurance.companyphone'   => "Insurance Company Phone Number",
 	          'insurance.groupnumber'    => "Group Number",
 	          'insurance.authorization'  => "Authorization Information",
 	          'insurance.name'           => "Insured's Name",
 	          'insurance.relation'       => "Insured's Relationship to Patient",
 	          'insurance.policynumber'   => "Policy Number",
 	          'insurance.planexpiration' => "Insurance Expiration Date",
 	          'insurance.planeffective'  => "Insurance Effective Date",
 	          #'@signature.message'       => "Signature Message",
 	          '@signature.name'           => "Signature Data",
		);
	} elsif ($type =~ /^chg/i && lc($product) eq 'pulsecheck' ) {
		%fields = (
		        'message.fieldseparator'   => 'Field Separator',
		        'message.delimiters'       => 'Message Delimiters',
		        'message.encodechars'      => 'Encoding Characters',
		        'message.sendapp'          => 'Sending Application',
		        'message.sendapplication'  => 'Sending Application',
		        'message.facility'         => 'Sending Facility',
		        'message.sendfacility'     => 'Sending Facility',
		        'message.receiveapplication' => 'Receiving Application',
		        'message.receivefacility'  => 'Receiving Facility',
		        'message.datetime'         => 'Date and Time',
        		'message.processid'        => 'Process ID',
        		'message.controlid'        => 'Message Control ID',
        		'message.event'            => 'Message Event',
        		'message.ackcode'          => 'ACK Code',
        		'message.type'             => 'Message Type',
        		'message.txtmsg'           => 'HL7 Response Message',
        		'message.versionid'        => 'Version ID',
        		#'message.sequencenumber'   => 'Sequence Number',
        		#'message.continuation'     => 'Continuation Pointer',
        		#'patient.setid'            => "Patient Set ID",
        		'patient.dob'              => "Patient's Date of Birth",
        		'patient.fname'            => "Patient's First Name",
        		'patient.mname'            => "Patient's Middle Name",
        		'patient.lname'            => "Patient's Last Name",
        		'patient.suffix'           => "Patient's Suffix",
        		'patient.acctnum'          => "Patient's Account Number",
        		'patient.medrec'           => "Patient's Medical Record Number",
        		'patient.person'           => "Patient's Person ID",
        		'patient.race'             => "Patient's Race",
			'patient.ethnicity'        => "Patient's Ethnicity",
        		'patient.gender'           => "Patient's $site_labels->{'gender'}",
			'patient.gender_identity'   => "Patient's Gender Identity",
           		'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.language'         => "Patient's Language",
        		'insurance.addr1'          => "Patient's Street Address 1",
        		'insurance.addr2'          => "Patient's Street Address 2",
        		'insurance.city'           => "Patient's City",
        		'insurance.state'          => "Patient's State",
        		'patient.zip'              => "Patient's Zip Code",
        		'patient.homephone'        => "Patient's Home Phone",
        		'patient.ssn'              => "Patient's Social Security Number",
        		'patient.admitarea'        => "Patient's Admit Area",
        		'patient.admitroom'        => "Patient's Admit Room",
        		'patient.admitcode'        => "Patient's Admission Source",
        		'patient.paycode'          => "Patient's Payment Code",
        		'patient.complaint'        => "Patient's Admitting Diagnosis",
        		#'patient.unit'             => "Patient's Visit Number",
        		'patient.doctor'           => "Patient's ER Doctor",
        		'patient.resident'         => "Patient's ER Resident",
        		'patient.ward'             => "Patient's Ward",
        		'patient.bed'              => "Patient's Bed",
        		'patient.exitcode'         => "Patient's Exit Code",
        		'patient.exitdate'         => "Patient's Exit Date",
        		'patient.exittype'         => "Patient's Exit Type",
       			#'patient.setpv1id'         => "Patient Visit Set ID",
       			#'patient.admittype'        => "Patient Visit Admit Type",
       			#'patient.vip'              => "Patient VIP",
       			'patient.service'          => "Patient Service",
       			'patient.servicingfacility'=> "Patient Servicing Facility",
       			'patient.admitdatetime'    => "Patient Admit Date/Time",
       			'patient.dischargeddatetime' => "Patient Discharged Date/Time",
        		'@transaction.setid'         => "Transaction Set ID",
        		#'@transaction.transactionid' => "Transaction ID",
        		'@transaction.batchid'       => "Batch Set ID",
        		'@transaction.transactiondate' => "Transaction Date",
        		'@transaction.postingdate'     => "Posting Date",
        		'@transaction.transactiontype' => "Transaction Type",
        		'@transaction.alienkey'        => "Transaction Key",
        		'@transaction.name'            => "Transaction Name",
        		'@transaction.descriptionalt'  => "Transaction Alternate Description",
        		'@transaction.qty'         => "Transaction Quantity",
        		'@transaction.amt'         => "Transaction Amount",
        		#'@transaction.unitamount'  => "Transaction Unit Amount",
        		'@transaction.dept'        => "Transaction Department",
        		#'@transaction.insuranceamount' => "Transaction Insurance Amount",
        		'@transaction.cptmods'         => "Transaction CPT Mods",
        		#'@transaction.feeschedule'     => "Transaction Fee Schedule",
        		#'@transaction.patienttype'     => "Transaction Patient Type",
        		'@transaction.diagnosislist'   => "Transaction Diagnosis List",
        		'@transaction.performedbycode' => "Transaction Performed By",
        		'@transaction.orderedbycode'   => "Transaction Ordered By",
        		#'@transaction.unitcost'        => "Transaction Unit Cost",
        		#'@transaction.fillerordernum'  => "Transaction Filler Order Number",
        		#'@transaction.enteredbycode'   => "Transaction Entered by Code",
        		'@transaction.procedurecode'   => "Transaction Procedure Code",
        		'@transaction.modifier'        => "Transaction Modifier",
        		'@diagnosis.setid'          => "Diagnosis Setid",
        		#'@diagnosis.method'         => "Diagnosis Method",
        		'@diagnosis.alienkey'       => "Diagnosis Code",
        		'@diagnosis.name'           => "Diagnosis Description",
        		'@diagnosis.trxdate'        => "Diagnosis Date/Time",
        		'@diagnosis.type'           => "Diagnosis Type",
        		#'@diagnosis.category'       => "Diagnosis Category",
        		#'@diagnosis.approvalindicator' => "Diagnosis Approval Indicator",
        		#'@diagnosis.reviewcode'     => "Diagnosis Review Code",
        		#'@diagnosis.outtype'        => "Diagnosis Outlier Type",
        		#'@diagnosis.outdays'        => "Diagnosis Outlier Days",
        		#'@diagnosis.outcost'        => "Diagnosis Outlier Cost",
        		#'@diagnosis.versiontype'    => "Diagnosis Version Type/Time",
        		'@diagnosis.priority'       => "Diagnosis Priority",
        		'@diagnosis.clinician'       => "Diagnosis Clinician",
        		'@diagnosis.classification' => "Diagnosis Classification",
        		#'@diagnosis.confidential'   => "Diagnosis Confidential",
        		#'@diagnosis.attestdatetime' => "Diagnosis Attestation Date/Time",
        		#'@diagnosis.identifier'     => "Diagnosis Identifier",
        		#'@diagnosis.actioncode'     => "Diagnosis Action Code",
 	        	'@procedure.setid'         => "Procedure Setid",
 	        	#'@procedure.method'        => "Procedure Method",
 	        	'@procedure.alienkey'      => "Procedure Code",
 	        	'@procedure.name'          => "Procedure Description",
 	        	'@procedure.trxdate'       => "Procedure Date/Time",
 	        	#'@procedure.type'          => "Procedure Type",
 	        	#'@procedure.minutes'       => "Procedure Minutes",
 	        	#'@procedure.anesthesiologist' => "Procedure Anesthesiologist",
 	        	#'@procedure.anesthesiacode'   => "Procedure Anesthesia Code",
 	        	#'@procedure.anesthesiamins'   => "Procedure Anesthesia Minutes",
 	        	#'@procedure.surgeon'        => "Procedure Surgeon",
 	        	'@procedure.practitioner'   => "Procedure Practitioner",
 	        	#'@procedure.consentcode'    => "Procedure Consent Code",
 	        	#'@procedure.priority'       => "Procedure Priority",
 	        	#'@procedure.diagcode'       => "Procedure Diagnosis Code",
 	        	'@procedure.codemodifier'   => "Procedure Code Modifier",
 	        	#'@procedure.drgtype'        => "Procedure DRG Type",
 	        	#'@procedure.tissuetypecode' => "Procedure Tissue Type Code",
 	        	#'@procedure.identifier'     => "Procedure Identifier",
 	        	#'@procedure.actioncode'     => "Procedure Action Code",
        		'@observation.setid'       => "Observation Set ID",
        		'@observation.type'        => "Observation Type",
        		#'@observation.code'        => "Observation Code",
        		'@observation.description' => "Observation Description",
        		'@observation.value'       => "Observation Value",
        		'@observation.units'       => "Observation Units",
        		'@observation.status'      => "Observation Status",
        		'insurance.class'           => "Patient Class",
        		'insurance.hospitalservice' => "Hospital Service",
        		'insurance.ambulatorystatus' => "Ambulatory Status",
        		'insurance.type'            => "Patient Type",
        		'insurance.admitdoctor'     => "Admitting Doctor Full Name",
        		'insurance.attenddoctor'    => "Attending Doctor Full Name",
        		'insurance.referdoctor'     => "Referring Doctor Full Name",
        		'insurance.consultdoctor'   => "Consulting Doctor Full Name",
        		'insurance.planid'         => "Insurance Plan ID",
        		'insurance.companyname'    => "Insurance Company Name",
        		'insurance.companyaddress' => "Insurance Company Address",
        		'insurance.companyphone'   => "Insurance Company Phone Number",
        		'insurance.groupnumber'    => "Group Number",
        		'insurance.authorization'  => "Authorization Information",
        		'insurance.name'           => "Insured's Name",
        		'insurance.relation'       => "Insured's Relationship to Patient",
        		'insurance.policynumber'   => "Policy Number",
        		'insurance.planexpiration' => "Insurance Expiration Date",
        		'insurance.planeffective'  => "Insurance Effective Date",
            #'@signature.message'       => "Signature Message",
            '@signature.name'           => "Signature Data",
		);
	} elsif ($type =~ /^txt/i && lc($product) eq 'pulsecheck' ) {
		%fields = (
		        'message.fieldseparator'   => 'Field Separator',
		        'message.delimiters'       => 'Message Delimiters',
		        'message.encodechars'      => 'Encoding Characters',
		        'message.sendapp'          => 'Sending Application',
		        'message.sendapplication'  => 'Sending Application',
		        'message.facility'         => 'Sending Facility',
		        'message.sendfacility'     => 'Sending Facility',
		        'message.receiveapplication' => 'Receiving Application',
		        'message.receivefacility'  => 'Receiving Facility',
		        'message.datetime'         => 'Date and Time',
        		'message.processid'        => 'Process ID',
        		'message.controlid'        => 'Message Control ID',
        		'message.event'            => 'Message Event',
        		'message.ackcode'          => 'ACK Code',
        		'message.type'             => 'Message Type',
        		'message.txtmsg'           => 'HL7 Response Message',
        		'message.versionid'        => 'Version ID',
        		#'message.sequencenumber'   => 'Sequence Number',
        		'message.continuation'     => 'Continuation Pointer',
        		'event.typecode'           => "Event Type Code",
        		'event.planneddatetime'    => "Event Planned Date/Time",
        		#'event.reasoncode'         => "Event Reason Code",
        		#'event.operatorid'         => "Event Operator ID",
        		#'event.occured'            => "Event Occured",
        		#'event.recorddatetime'     => "Event Recorded Date",
        		#'patient.setid'            => "Patient Set Id",
        		'patient.dob'              => "Patient's Date of Birth",
        		'patient.fname'            => "Patient's First Name",
        		'patient.mname'            => "Patient's Middle Name",
        		'patient.lname'            => "Patient's Last Name",
        		'patient.suffix'           => "Patient's Suffix",
        		'patient.acctnum'          => "Patient's Account Number",
        		'patient.medrec'           => "Patient's Medical Record Number",
        		'patient.person'           => "Patient's Person ID",
        		'patient.race'             => "Patient's Race",
			'patient.ethnicity'        => "Patient's Ethnicity",
        		'patient.gender'           => "Patient's $site_labels->{'gender'}",
			'patient.gender_identity'   => "Patient's Gender Identity",
        		'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.language'         => "Patient's Language",
        		'insurance.addr1'          => "Patient's Street Address 1",
        		'insurance.addr2'          => "Patient's Street Address 2",
        		'insurance.city'           => "Patient's City",
        		'insurance.state'          => "Patient's State",
        		'patient.zip'              => "Patient's Zip Code",
        		'patient.homephone'        => "Patient's Home Phone",
        		'patient.ssn'              => "Patient's Social Security Number",
        		'patient.admitarea'        => "Patient's Admit Area",
        		'patient.admitroom'        => "Patient's Admit Room",
        		#'patient.admitcode'        => "Patient's Admission Source",
        		'patient.paycode'          => "Patient's Payment Code",
        		'patient.complaint'        => "Patient's Admitting Diagnosis",
        		'patient.unit'             => "Patient's Visit Number",
        		'patient.doctor'           => "Patient's ER Doctor",
        		'patient.resident'         => "Patient's ER Resident",
        		'patient.ward'             => "Patient's Ward",
        		'patient.bed'              => "Patient's Bed",
        		'patient.exitcode'         => "Patient's Exit Code",
        		'patient.exitdate'         => "Patient's Exit Date",
        		'patient.exittype'         => "Patient's Exit Type",
       			#'patient.setpv1id'         => "Patient Visit Set ID",
       			#'patient.admittype'        => "Patient Visit Admit Type",
       			#'patient.vip'              => "Patient VIP",
       			'patient.service'          => "Patient Service",
       			'patient.servicingfacility'=> "Patient Servicing Facility",
       			'patient.admitdatetime'    => "Patient Admit Date/Time",
       			'patient.dischargeddatetime' => "Patient Discharged Date/Time",
       			'@hgtwgt.setid'               => "Patient Hgt/Wgt Set ID",
       			'@hgtwgt.desc'                => "Patient Hgt/Wgt Description",
       			'@hgtwgt.value'               => "Patient Hgt/Wgt Value",
       			'@hgtwgt.units'               => "Patient Hgt/Wgt Units",
       			'@hgtwgt.status'              => "Patient Hgt/Wgt Status",
       			'request.setid'               => 'Set Id - Observation Request',
       			'request.placer'              => 'Placer Order Number',
       			'request.filler'              => 'Filler Order Number',
        		'request.serviceid'           => 'Service ID',
        		'request.triagedatetime'      => "Observation Date/Time",
        		'request.dispodatetime'       => "Observation End Date/Time",
        		'request.provider'            => 'Ordering Provider',
        		#'request.code'              => 'Result Code',
        		'request.status'             => 'Result Status',
        		'request.erattendingdoc'     => 'Principal Result Interpreter',
        		'request.erattendingdocsign' => 'Principal Result Interpreter Date',
        		'request.residentdoc'        => 'Assistant Result Interpreter',
        		'request.residentdocsign'    => 'Assistant Result Interpreter Date',
         		'@observation.setid'       => "Observation Setid",
        		'@observation.type'        => "Observation Type",
        		'@observation.code'        => "Observation Code",
        		#'@observation.description' => "Observation Description",
        		'@observation.value'       => "Observation Value",
        		#'@observation.units'       => "Observation Units",
        		'@observation.status'      => "Observation Status",
        		'insurance.class'           => "Patient Class",
        		'insurance.hospitalservice' => "Hospital Service",
        		'insurance.ambulatorystatus' => "Ambulatory Status",
        		'insurance.type'            => "Patient Type",
        		'insurance.admitdoctor'     => "Admitting Doctor Full Name",
        		'insurance.attenddoctor'    => "Attending Doctor Full Name",
        		'insurance.referdoctor'     => "Referring Doctor Full Name",
        		'insurance.consultdoctor'   => "Consulting Doctor Full Name",
        		'insurance.planid'         => "Insurance Plan ID",
        		'insurance.companyname'    => "Insurance Company Name",
        		'insurance.companyaddress' => "Insurance Company Address",
        		'insurance.companyphone'   => "Insurance Company Phone Number",
        		'insurance.groupnumber'    => "Group Number",
        		'insurance.authorization'  => "Authorization Information",
        		'insurance.name'           => "Insured's Name",
        		'insurance.relation'       => "Insured's Relationship to Patient",
        		'insurance.policynumber'   => "Policy Number",
        		'insurance.planexpiration' => "Insurance Expiration Date",
        		'image.path'               => "Image Path",
        		'image.desc'               => "Image Description",
        		#'document.path'            => "Document Path",
        		'document.desc'            => "Document Description",
        		'@signature.message'       => "Signature Message",
        		'@signature.name'          => "Signature Data",
		);
	} elsif (lc($type) eq 'monitors' && lc($product) eq 'pulsecheck') { ## PATIENT MONITORS
		%fields = (
			'message.event'            => 'Message Event',
			'message.facility'         => 'Site Code',
			'message.controlid'        => 'Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
        		'message.source'           => 'Message Source',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
			'monitor.medrec'    => 'Medical Record Number',
			'monitor.lastname'  => "Patient's Last Name",
			'monitor.firstname' => "Patient's First Name",
			'monitor.account'   => 'Account Number',
			'monitor.dept'      => 'Assigned Department',
			'monitor.ward'      => 'Assigned Ward',
			'monitor.bed'       => 'Assigned Bed',
			'monitor.monitor'   => 'Assigned Monitor',
			'monitor.time'      => 'Measurement Date/Time',
			'@vitals.type'      => 'Measurement Value Type',
			'@vitals.code'      => 'Measurement Code',
			'@vitals.name'      => 'Measurement Description',
			'@vitals.vendor'    => 'Monitor Vendor ID',
			'@vitals.bpcode'    => 'Blood Pressure Code',
			'@vitals.value'     => 'Measurement Value',
			'@vitals.units'     => 'Measurement Units',
        		'patient.class'     => "Patient Class"
		);
	} elsif (lc($type) eq 'lynxinbound' && lc($product) eq 'pulsecheck') { ## ORDER NUMBER
		%fields = (
			'billing.message type'     => 'Message Type',
			'message.event'            => 'Message Event',
			'message.facility'         => 'Site Code',
			'message.controlid'        => 'Control ID',
			'message.fieldseparator'   => 'Field Separator',
			'message.delimiters'       => 'HL7 Delimiters',
			'message.sendapp'          => 'Sending Application',
			'message.receivefacility'  => 'Receiving Facility',
			'message.datetime'         => 'Message Date Time',
			'message.type'             => 'Message type',
			'message.processid'        => 'Process ID',
			'message.versionid'        => 'HL7 Version',
			'message.ackcode'          => 'ACK Code',
			'message.textmsg'          => 'HL7 Response Message',
			'billing.medrec'           => 'Patient Medical Record Number',
			'billing.account number'   => 'Patient Account Number',
			'billing.firstname'        => 'Patient First Name',
			'billing.lastname'         => 'Patient Last Name',
			'billing.source'           => 'Billing Message Flag',
			'billing.type'             => 'Type of Message',
			'billing.status'           => 'Billing Status',
			'billing.statusdate'       => 'Billing Status Date/Time Stamp',
			'billing.comment'          => 'Billing Comment',
        		'patient.class'            => "Patient Class"
		);
	} elsif (lc($type) =~ /^(omadt|stadt)/i && (lc($product) eq 'or manager' ||
		 lc($product) eq 'smartrack') ) { ## OR Manager and SmarTrack
		%fields = (
			'@allergy.setid'             => 'Allergy Set Id',
			'@allergy.type_code'         => 'Allergy Type',
        		'@allergy.mnemonic'          => 'Allergy Mnemonic',
        		'@allergy.description'       => 'Allergy description',
        		'@allergy.severity'          => 'Allergy Severity',
        		'@allergy.reaction'          => 'Allergy Reaction',
		        'message.fieldseparator'     => 'Field Separator',
		        'message.encodechars'        => 'Encoding Characters',
		        'message.sendapplication'    => 'Sending Application',
		        'message.sendfacility'       => 'Sending Facility',
		        'message.receiveapplication' => 'Receiving Application',
		        'message.receivefacility'    => 'Receiving Facility',
		        'message.datetime'           => 'Date and Time',
			'message.controlid'          => 'Message Control ID',
			'message.type'               => 'Message Type',
			'message.versionid'          => 'Version ID',
			'message.sequencenumber'     => 'Sequence Number',
			'message.facility'           => 'Site Code',
			'message.delimiters'         => 'HL7 Delimiters',
			'message.sendapp'            => 'Sending Application',
			'message.receivefacility'    => 'Receiving Facility',
			'message.processid'          => 'Process ID',
			'message.ackcode'            => 'ACK Code',
			'message.textmsg'            => 'HL7 Response Message',
        		'event.typecode'             => 'Event type code',
        		'event.datetime'	     => 'Event date and time',
        		'event.reasoncode'           => 'Event reason code',
        		'event.operatorid'           => 'Event operator id',
			'patient.datatype'           => 'Temporary for test',
			'patient.healthcareid'       => 'Patient Health Care Id',
        		'patient.dob'                => "Patient's Date of Birth",
        		'patient.fname'              => "Patient's First Name",
        		'patient.mname'              => "Patient's Middle Name",
        		'patient.lname'              => "Patient's Last Name",
        		'patient.acctnum'            => "Patient Account Number",
        		'patient.medrec'             => "Patient's Medical Record Number",
        		'patient.race'               => "Patient's Race code",
			'patient.ethnicity'          => "Patient's Ethnicity",
        		'patient.gender'             => "Patient's $site_labels->{'gender'}",
			'patient.gender_identity'   => "Patient's Gender Identity",
         		'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.addr1'              => "Patient's Street Address 1",
        		'patient.addr2'              => "Patient's Street Address 2",
        		'patient.city'               => "Patient's City",
        		'patient.state'              => "Patient's State",
        		'patient.zip'                => "Patient's Zip Code",
        		'patient.homephone'          => "Patient's Home Phone",
        		'patient.workphone'          => "Patient's Work Phone",
        		'patient.ssn'                => "Patient's Social Security Number",
        		'patient.suffix'             => "Patient's Suffix",
        		'patient.prefix'             => "Patient's Prefix",
        		'patient.maritalstatus'      => "Patient's Marital Status",
        		'patient.mothersmaidenname'  => "Patient's Mothers Maiden Name",
        		'patient.religion'           => "Patient's Religion",
        		'patient.admitarea'          => 'Patient Admit Area',
        		'patient.admitroom'          => 'Patient Admit Room',
        		'patient.bed'               => 'Patient Bed',
        		'patient.facility'          => 'Patient Facility',
			'patient.admittype'         => 'Patient visit admit type',
			'patient.attdrid'           => 'Attending Doctor ID',
       			'patient.attdrfirst'        => 'Attending Doctor First Name',
       			'patient.attdrlast'         => 'Attending Doctor Last Name',
       			'patient.admdrid'           => 'Admitting Doctor ID',
       			'patient.admdrfirst'        => 'Admitting Doctor First Name',
       			'patient.admdrlast'         => 'Admitting Doctor Last Name',
       			'patient.refdrid'           => 'Referring Doctor ID',
       			'patient.refdrfirst'        => 'Referring Doctor First Name',
       			'patient.refdrlast'         => 'Referring Doctor Last Name',
       			'patient.consdrid'          => 'Consulting Doctor ID',
       			'patient.consdrfirst'       => 'Consulting Doctor First Name',
       			'patient.consdrlast'        => 'Consulting Doctor Last Name',
       			'patient.hospitalservice'   => "Patient's Hospital Service",
       			'patient.admitsource'       => "Patient's Admint Source",
       			'patient.vipindicator'      => "Patient's Vip Indicator",
       			'patient.paycode'           => "Patient's Pay Code",
       			'patient.status'            => "Patient's Status",
       			'patient.admitdatetime'     => "Patient's Admit Date Time",
       			'patient.dischargedatetime' => "Patient's Discharge Date Time",
        		'patient.complaint'         => "Patient's Admitting Diagnosis",
        		'patient.setid'             => 'Patient set id',
        		'@observe.setid'            => 'Observation Set Id',
        		'patient.class'             => 'Patient Class',
        		'@observe.valuetype'        => 'Observation Value Type',
        		'@observe.identifier'       => 'Observation Identifier',
        		'@observe.results'          => 'Observation Results',
        		'@observe.units'            => 'Observation Units',
			'insurance.setid'           => 'Insurance Set ID',
			'insurance.planid'          => 'Insurance Plan ID',
			'insurance.companyid'       => 'Insurance Company Id',
			'insurance.companyname'     => 'Insurance Company Name',
			'insurance.companyaddress'  => 'Insurance Company Address',
			'insurance.groupname'       => 'Group Name',
			'insurance.groupnumber'     => 'Group Number',
			'insurance.authorization'   => 'Authorization Information',
			'insurance.name'            => "Insured's Name",
			'insurance.relation'        => "Insured's Relationship to Patient",
			'insurance.policynumber'    => 'Policy Number',
			'insurance.planexpiration'  => 'Insurance Expiration Date',
			'insurance.planeffective'   => 'Insurance Effective Date',
			'nextofkin.setid'           => 'Next-of-Kin Set Id',
			'nextofkin.lastname'        => 'Next-of-Kin Last Name',
			'nextofkin.firstname'       => 'Next-of-Kin First Name',
			'nextofkin.middlename'      => 'Next-of-Kin Middle Name',
			'nextofkin.relation'        => 'Next-of-Kin Relationship',
			'nextofkin.address'         => 'Next-of-Kin Address',
			'nextofkin.address2'        => 'Next-of-Kin Address Line 2',
			'nextofkin.city'            => 'Next-of-Kin City',
			'nextofkin.state'           => 'Next-of-Kin State',
			'nextofkin.zipcode'         => 'Next-of-Kin Zip Code',
			'nextofkin.homephone'       => 'Next-of-Kin Home Phone Number',
			'guarantor.lastname'        => 'Guarantor Last Name',
			'guarantor.firstname'       => 'Guarantor First Name',
			'guarantor.middlename'      => 'Guarantor Middle Name',
			'guarantor.address'         => 'Guarantor Address',
			'guarantor.address2'        => 'Guarantor Address Line 2',
			'guarantor.city'            => 'Guarantor City',
			'guarantor.state'           => 'Guarantor State',
			'guarantor.zipcode'         => 'Guarantor Zip Code',
			'guarantor.relation'        => 'Guarantor Relationship to Patient',
			'guarantor.homephone'       => 'Guarantor Home Phone Number',
			'guarantor.ssn'             => 'Guarantor Social Security Number',
			'guarantor.employer'        => 'Guarantor Employer Name',
			'guarantor.empaddress1'     => 'Guarantor Employer Address Line 1',
			'guarantor.empaddress2'     => 'Guarantor Employer Address Line 2',
			'guarantor.empcity'         => 'Guarantor Employer City',
			'guarantor.empstate'        => 'Guarantor Employer State',
			'guarantor.empzipcode'      => 'Guarantor Employer Zip Code',
			'guarantor.empphone'        => 'Guarantor Employer Phone Number',
			'merge.oldpatientid'        => 'Old Patient Id',
			'picis.bookingnumber'      => 'Picis Booking Number'
		);
	} elsif (lc($type) =~ /^(pmadt|amadt|pacuadt|ccmadt)/i && (
		 lc($product) eq 'preop manager' || lc($product) eq 'anesthesia manager' ||
		 lc($product) eq 'pacu manager' || lc($product) eq 'critical care manager') ) { ## PreOp Manager
		%fields = (
			'@allergy.type_code'         => 'Allergy Type',
        		'@allergy.mnemonic'          => 'Allergy Mnemonic',
        		'@allergy.reaction'          => 'Allergy Reaction',
		        'message.fieldseparator'     => 'Field Separator',
		        'message.encodechars'        => 'Encoding Characters',
		        'message.sendapplication'    => 'Sending Application',
		        'message.sendfacility'       => 'Sending Facility',
		        'message.receiveapplication' => 'Receiving Application',
		        'message.receivefacility'    => 'Receiving Facility',
		        'message.datetime'           => 'Date and Time',
			'message.controlid'          => 'Message Control ID',
			'message.type'               => 'Message Type',
			'message.versionid'          => 'Version ID',
			'message.acktype'            => 'Accept Acknowledgement Type',
			'message.appack'             => 'Application Acknowledgement',
			'message.facility'           => 'Site Code',
			'message.delimiters'         => 'HL7 Delimiters',
			'message.sendapp'            => 'Sending Application',
			'message.processid'          => 'Process ID',
			'message.ackcode'            => 'ACK Code',
			'message.textmsg'            => 'HL7 Response Message',
        		'event.typecode'             => 'Event type code',
        		'event.datetime'	     => 'Event date and time',
        		'patient.prefix'             => "Patient's Prefix",
        		'patient.dob'                => "Patient's Date of Birth",
        		'patient.fname'              => "Patient's First Name",
        		'patient.mname'              => "Patient's Middle Name",
        		'patient.lname'              => "Patient's Last Name",
        		'patient.acctnum'            => "Patient Account Number",
        		'patient.altid'              => "Alternate Patient ID",
        		'patient.medrec'             => "Patient's Medical Record Number",
        		'patient.race'               => "Patient's Race",
			'patient.ethnicity'          => "Patient's Ethnicity",
        		'patient.gender'             => "Patient's $site_labels->{'gender'}",
			'patient.gender_identity'   => "Patient's Gender Identity",
        		'patient.sexual_orientation' => "Patient's Sexual Orientation",
        		'patient.addr1'              => "Patient's Street Address 1",
        		'patient.city'               => "Patient's City",
        		'patient.state'              => "Patient's State",
        		'patient.zip'                => "Patient's Zip Code",
        		'patient.country'            => "Patient's Country",
        		'patient.homephone'          => "Patient's Home Phone",
        		'patient.email'              => "Patient's Email",
        		'patient.workphone'          => "Patient's Work Phone",
        		'patient.maritalstatus'      => "Patient's Marital Status",
        		'patient.religion'           => "Patient's Religion",
        		'patient.ssn'                => "Patient's Social Security Number",
        		'patient.mothersmaidenname'  => "Patient's Mothers Maiden Name",
			'patient.admitarea'         => 'Patient visit admit area',
			'patient.admittype'         => 'Patient visit admit type',
       			'patient.ambulatorystatus'  => "Patient's Ambulatory Status",
       			'patient.vipindicator'      => "Patient's Vip Indicator",
       			'patient.visitnumber'       => "Patient's Visit Number",
       			'patient.paycode'           => "Patient's Pay Code",
       			'patient.status'            => "Patient's Status",
       			'patient.admitdatetime'     => "Patient's Admit Date Time",
       			'patient.dischargedatetime' => "Patient's Discharge Date Time",
       			'patient.alternatevisitid'  => "Patient's Alternate Visit Id",
        		'patient.precautioncode'    => "Patient's Admitting Diagnosis",
        		'patient.setid'             => 'Patient set id',
        		'patient.class'             => 'Patient Class',
          		'@diagnosis.alienkey'       => "Diagnosis code",
          		'@diagnosis.trxdate'        => "Diagnosis date/time",
          		'@diagnosis.type'           => "Diagnosis type",
          		'@diagnosis.priority'       => "Diagnosis Priority",
          		'@procedure.name'           => "Procedure description",
          		'@procedure.trxdate'        => "Procedure date/time",
          		'@procedure.priority'       => "Procedure Priority",
        		'@observe.setid'            => 'Observation Set Id',
        		'@observe.identifier'       => 'Observation Identifier',
        		'@observe.results'          => 'Observation Results',
        		'@observe.units'            => 'Observation Units',
			'insurance.companyname'     => 'Insurance Company Name',
			'insurance.companyaddress'  => 'Insurance Company Address',
			'insurance.phonenumber'     => 'Insurance Company Phone Number',
			'insurance.policynumber'    => 'Policy Number',
			'nextofkin.setid'           => 'Next-of-Kin Set Id',
			'nextofkin.lastname'        => 'Next-of-Kin Last Name',
			'nextofkin.firstname'       => 'Next-of-Kin First Name',
			'nextofkin.address'         => 'Next-of-Kin Address',
			'nextofkin.address2'        => 'Next-of-Kin Address Line 2',
			'nextofkin.city'            => 'Next-of-Kin City',
			'nextofkin.state'           => 'Next-of-Kin State',
			'nextofkin.zipcode'         => 'Next-of-Kin Zip Code',
			'nextofkin.homephone'       => 'Next-of-Kin Home Phone Number',
			'nextofkin.email'           => 'Next-of-Kin Email',
			'nextofkin.buisnessphone'   => 'Next-of-Kin Buisness Phone Number',
			'guarantor.lastname'        => 'Guarantor Last Name',
			'guarantor.homephone'       => 'Guarantor Home Phone Number',
			'guarantor.employer'        => 'Guarantor Employer Name',
			'guarantor.empphone'        => 'Guarantor Employer Phone Number',
			'merge.oldpatientid'        => 'Old Patient Id'
		);
	}

	return %fields;
}

## NOTE: This routine was migrated to TPED::DB class.  This
##	 function remains for customized modules at client sites.
##
sub exec_sql {
	my $self   = shift;
	my $sql    = shift;
	my $altdsn = shift; ## alternate DSN

	my $results = [];
	eval {
		$results =  $self->{'db'}->exec_sql("$sql",$altdsn);
	};

	if ($@) {
		print STDERR __PACKAGE__."::exec_sql() $@\r\n";
	}

	return $results;
}

## Immutable Fields for all message types
##
sub immutable_segments {
	my $self = shift;
	my $type = shift;

	my %segments;

	if (lc($type) eq 'adt') { ## ADT
		%segments = (
        		'GT1' => "Guarantor (GT1)",
        		'NK1' => "Next of Kin (NK1)",
        		'IN1' => "Insurance 1 (IN1)",
        		'IN1' => "Insurance 1 (IN1)"
		);
	} elsif (lc($type) =~ /^mfu/i) {   ## MFU
		%segments = ();
	} elsif (lc($type) eq 'order') {   ## ORDER_NUMBER
		%segments = ();
	} elsif (lc($type) eq 'results') {   ## RESULTS
		%segments = ();
	} elsif (lc($type) eq 'stats') { ## STATUS
		%segments = ();
	} elsif (lc($type) eq 'rcr')  {   ## RCR
		%segments = ('GT1' => "Guarantor (GT1)");
	} elsif (lc($type) eq 'lynxinbound')  { ## e/code
		%segments = (
			'MSH' => "Message Segment Header",
			'PID' => "Patient Id",
			'OBR' => "Observation Request",
			'ORC' => "Common order",
		);
	}  elsif (lc($type) eq 'ecd') { ## e/code
		%segments = (
        		'MSH' => "Message Header (MSH)",
        		'ENV' => "Event (ENV)",
        		'EVN' => "Event (EVN)",
        		'PV1' => "Patient Visit (PV1)",
        		'PID' => "Patient Information (PID)",
        		'OBR' => "Common Order (OBR)",
        		'OBX' => "Observation (OBX)",
        		'FT1' => "Financial Transation (FT1)",
        		'PR1' => "Procedure (PR1)",
        		'DG1' => "Diagnosis (DG1)",
        		'IN1' => "Insurance 1 (IN1)",
        		'Z03' => "Custom Signature (Z03)",
        		'Z11' => "Custom Lynx (Z11)"
		);
	}  elsif (lc($type) eq 'chg') { ## facility billing
		%segments = (
        		'OBX' => "Observation (OBX)",
        		'IN1' => "Insurance 1 (IN1)",
        		'Z03' => "Custom Signature (Z03)",
    );
	}  elsif (lc($type) eq 'bil') { ## physician billing
		%segments = (
        		'OBX' => "Observation (OBX)",
        		'IN1' => "Insurance 1 (IN1)",
        		'Z03' => "Custom Signature (Z03)",
    );
	}  elsif (lc($type) eq 'txt') { ## physician billing
		%segments = (
        		'IN1' => "Insurance 1 (IN1)",
        		'Z01' => "Custom Images (Z01)",
        		'Z02' => "Custom Patient Documents (Z02)",
        		'Z03' => "Custom Signature (Z03)",
    );
	} else {
		%segments = ();
	}

    return \%segments;
}

## ADT Alergy and Medication processing
##
sub parse_allergies {
	my $self = shift;
	my $heap = shift;

	my $path      = $heap->{'path'};
	my $options   = $heap->{'options'};
	my $allergies = [];

	my (@iam_rules, @iar_rules, @iam_alias, @iar_alias);
	my $segments = [split(/\x0D\s*/, $heap->{'message'}->{'raw'})];

	if (exists $options->{'iamalias'} && $options->{'iamalias'}->{'val'}) {
		@iam_alias = split(/\|/, $options->{'iamalias'}->{'val'});
	}
	foreach my $segment_type ('IAM', @iam_alias) {
		if (exists $heap->{'map rules'}->{$path}->{$segment_type}) {
			push @iam_rules, $segment_type;
		}
	}
	if (exists $options->{'iaralias'} && $options->{'iaralias'}->{'val'}) {
		@iar_alias = split(/\|/, $options->{'iaralias'}->{'val'});
	}
	foreach my $segment_type ('IAR', @iar_alias) {
		if (exists $heap->{'map rules'}->{$path}->{$segment_type}) {
			push @iar_rules, $segment_type;
		}
	}

	if ( @iam_rules || @iar_rules ) {
		foreach my $segment (@$segments) {
			my $parsed_segment = $self->parse_segment($segment, $heap->{'message'}->{'delimiters'});
			push(@{$heap->{'message'}->{'parsed'}->{$parsed_segment->[0][0]}}, $parsed_segment);

			if ($parsed_segment->[0][0] eq 'IAM') {
				my $allergy = {};
				foreach my $segment_type (@iam_rules) {
					my $map = $self->_rebuild_map($self->map_custom($heap, $segment_type, $parsed_segment));
					if (defined($map) && exists $map->{'allergy'}) {
						while (my ($key, $value) = each (%{$map->{'allergy'}})) {
							## the $keys are supposed to never be duplicated (which means duplicated rules),
							## but if it did happen, we uses the first applicable rule in the pipeline.
							if (not exists $allergy->{$key}) {
								$allergy->{$key} = $value;
							}
						}
					}
				}
				if (keys %$allergy) {
					$allergy->{'segment_type'} = 'IAM';
					push @{$allergies}, $allergy;
				}
			}
			elsif ($parsed_segment->[0][0] eq 'IAR') {

			  # If the previous segment is an IAM, process the IAR segment
			  # IAR segments can only follow an IAM segment
			  my $allergy = pop @{ $allergies };
			  if ( defined($allergy) ) {
			    if ( $allergy->{'segment_type'} eq 'IAM' ) {
			        foreach my $segment_type (@iar_rules) {
			          my $map = $self->_rebuild_map($self->map_custom($heap, $segment_type, $parsed_segment));

			          # Add mapped values to existing allegery values.
			          # If an allergy value has already been mapped,
			          # do not overwrite.
			          foreach my $key (keys %{ $map->{ 'allergy' } } ) {
			            next if exists $allergy->{ $key };
			            $allergy->{ $key } = $map->{ 'allergy' }->{ $key };
			          }
			       }
			    }
			    push @{$allergies}, $allergy;
			  }
			}
			else {
				## e.g. AL1 segment
				if (exists $heap->{'map rules'}->{$heap->{'path'}}->{$parsed_segment->[0][0]}) {
					my $map = $self->_rebuild_map($self->map_custom($heap, $parsed_segment->[0][0], $parsed_segment));
					if (defined($map) && exists $map->{'allergy'}) {
						$map->{'allergy'}->{'segment_type'} = $parsed_segment->[0][0];
						push @{$allergies}, $map->{'allergy'};
					}
				}
			}
		}
	}

	return $allergies;
}

sub parse_segment {
	my $self       = shift;
	my $segment    = shift;
	my $delimiters = shift;
	my $traceobj   = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});
	my @parsed_segment;

	foreach my $field (split(/\Q$delimiters->{'field'}\E/, $segment)) {
		my @components = split(/\Q$delimiters->{'component'}\E/, $field);
		unshift(@components, $field);
		push(@parsed_segment, \@components);
	}

	if ($parsed_segment[0][0] eq 'MSH') {
		splice(@parsed_segment, 1, 0, [$delimiters->{'field'}, $delimiters->{'field'}]);
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->("VAR SEGMENT: $segment",
				"VAR DELIMITERS FIELD: $delimiters->{field}",
				"VAR DELIMITERS COMPONENT: $delimiters->{component}"
		);

		$traceobj->{write}->((caller(0))[1..3]);
	}

	return \@parsed_segment;
}

## this will build a mapped hierarchy for IAM and IAR
## segments for more efficient processing at the core
## level
sub map_custom {
	my $self           = shift;
	my $heap           = shift;
	my $segment_type   = shift;
	my $parsed_segment = shift;

	## currently applies to only ADT and ORU
	##

	my $ctr      =  0;
	my $fields   = {};
	my $traceobj = $heap->{msgtrace};
	my $fieldflag = 0;

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->("VAR SEGMENT_TYPE: $segment_type");
	}

	if (exists $heap->{'map rules'}->{$heap->{'path'}}->{$segment_type}) {
		$fieldflag = 1;
		for my $rule (@{$heap->{'map rules'}->{$heap->{'path'}}->{$segment_type}} ) {
			my $from_data = $parsed_segment->[$rule->{'from'}{'field'}]->[$rule->{'from'}->{'component'}];
			if($rule->{'from'}->{'subcomponent'} =~ /^\d+/ && $rule->{'from'}->{'subcomponent'} > -1){
				my @subcomponents = split(/\Q$heap->{'message'}->{'delimiters'}->{'subcomponent'}\E/, $from_data);
				$from_data = $subcomponents[$rule->{'from'}->{'subcomponent'}];
			}

			if (substr($rule->{'to'}{'field'}, 0, 1) eq '@') {
				my ($type, $field) = split(/\./, $rule->{'to'}->{'field'});
				$type = substr($type, 1);
				$fields->{$type}->[$ctr]->{$field} = $from_data;
				$ctr++;
			} else {
				my ($type, $field) = split /\./, $rule->{'to'}->{'field'};
				$fields->{$type}->{$field} = $from_data;
			  }
		}
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->('MAP ADT SEG TYPE: '.$segment_type);
		$traceobj->{write}->((caller(0))[1..3]);
	}

	return ($fieldflag ? $fields : undef);
}

## Reassigns hash elements from an ARRAY
## to a hash basically shifts down all elements
## from the array into a hash for latter processing
##
sub _rebuild_map {
	my $self = shift;
	my $hash = shift;

	my $tmp  = {};
	for my $key (keys %{$hash}) {
		if (ref $hash->{$key} eq 'ARRAY') {
			for my $item (@{$hash->{$key}}) {
				for my $tmpkey (keys %{$item}) {
					$tmp->{$tmpkey} = $item->{$tmpkey};
				}
			}
			$hash->{$key} = $tmp;
		}
	}
	return $hash;
}

# Method:  get_option_yes_no
# Purpose: Returns the value for the current
#          interface yes/no option.
# Params:  0: option name
#          1: default value
# Returns: boolean
sub get_option_yes_no {
  my ( $self, $option, $default ) = @_;

  # Default return value
  $default = NO unless defined $default;

  # If option is defined check whether Yes/No
  if ( defined( my $value = $self->get_option($option) ) ) {
    # Yes
    if ( $value =~ /^Y/ ) {
      return YES;
    }
    # No
    return NO;
  }

  return $default;
}

# Method:  get_option
# Purpose: Returns the value for the current
#          interface option.  If it is unable to retrieve
#          the value, it returns undef by default.
# Params:  0: option name
#          1: property
#          2: boolean (consider blank values as undef)
# Returns: option value
sub get_option {
  my ( $self, $option, $property, $blank_is_undef ) = @_;

  # Default blank_is_undef
  # Default property to return is val
  $property = 'val' unless defined $property;
  $blank_is_undef = YES unless defined $blank_is_undef;

  # Check if options are defined
  if ( !exists $self->{ 'options' } ) {
    printf STDERR "[%s] Unable to retrieve option '%s'. There are no options defined for this interface.\r\n",
        corelib::errortime(), $option;
    return;
  }

  # Check option is defined
  if ( ! ref($self->{ 'options' }->{ $option }) eq 'HASH') {
    printf STDERR "[%s] Unable to retrieve option '%s'. The options value is not a valid hashref.\r\n",
        corelib::errortime(), $option;
    return;
  }

  # Check property is defined
  return unless $self->{ 'options' }->{ $option }->{ $property };

  # If blank_is_undef and property return is empty string return undef
  if ($blank_is_undef && $self->{ 'options' }->{ $option }->{ $property } !~ /\S/) {
	return;
  }

  return $self->{ 'options' }->{ $option }->{ $property };

}

# Method: create_acctnum_sub_directories()
# Purpose: checks inbound account number for slashes and creates sub directories
# Params:  0: Class instance
#          1: account number
#          2: ibex_root directory path i.e. \\server\ibex\ or [c-z]:\\ibex
#          3: patients site
# No return
#
sub create_acctnum_sub_directories {
  my ( $self, $account_number, $ibex_root, $site ) = @_;

  my $root_directory = File::Spec->canonpath( $ibex_root );
  my $link_directory = File::Spec->canonpath( $ibex_root . "\\link" );

  # validate account number, root ibex directory and \ibex\link directory
  unless( $account_number =~ /\S/ && $site =~ /\S/ && -d $root_directory && -d $link_directory ) {
    printf STDERR "[%s] Unable to process patients account number ( %s ) for slashes '%s'.
        Site is (%s)\r\n
        root directory is ( %s )\r\n,
        link directory is ( %s )\r\n", corelib::errortime(), $account_number, $site, $root_directory, $link_directory;
        return FAILED();
  }

  # get new sub dir first element of array
  my $new_sub_dir = (split(/\//, $account_number,2))[0];

  if ( $new_sub_dir !~ /\S/ ) {
    printf STDERR "[%s] Invalid sub directory from patients account number (%s).\r\n", corelib::errortime(), $account_number;
    return FAILED();
  }
  my $status = 1;
  # loop through all root sub directories
  for my $directory ( @{+SLASHES_SUB_DIRECTORIES} ) {
    my $source_directory = File::Spec->canonpath( $link_directory . "\\" . $directory );

    unless( -d $source_directory ) {
      printf STDERR "[%s] Directory does not exist ( %s )\r\n",
          corelib::errortime(), $source_directory;
      next;
    }

    # build new full path create sub directories for all array elements
    my $new_directory_no_underscore = File::Spec->canonpath( $source_directory . "\\" . $site . $new_sub_dir );

    # if old naming exists then leave in place with no underscore
    if ( -d $new_directory_no_underscore ) {
      next;
    }

    # new directory with underscore - except ORD which needs a single dash
    my $new_directory_with_underscore;
    if ($directory eq ORD_DIRECTORY() ) {
    	$new_directory_with_underscore = File::Spec->canonpath( $source_directory . "\\" . $site . "-" . $new_sub_dir );
    } else {
     	$new_directory_with_underscore = File::Spec->canonpath( $source_directory . "\\" . $site . "_" . $new_sub_dir );
    }

    # all new files use underscore to concantenate site
    unless ( -d $new_directory_with_underscore ) {
      # create new directory
      eval { mkpath( $new_directory_with_underscore ); };

      if ( $@ ) {
        printf STDERR "[%s] Failed to create sub directory ( %s ) -- %s\r\n",
          corelib::errortime(), $new_directory_with_underscore, $@;
        return FAILED();
      }
    }
  }

  return SUCCESS();
}

1;

