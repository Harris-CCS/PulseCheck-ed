package adt_core;

use strict;
use corelib;
use TPED::DB;
use IBEX::DB;
use libcore01;
use File::Copy;
use File::Path;
use Time::Local;
use XML::Simple;
use Data::Dumper;
use IBEX::Demographics;
use TPED::Drug::Allergy;
use TPED::Drug::Medication;
use IBEX::PatientIndicators;
use Fcntl qw(:DEFAULT :flock);
use IBEX::AlgMed::Allergies;
use IBEX::CodeSystem::Searcher;
use IBEX::EMR;
use IBEX::SitePreferences;
use IBEX::Patient;

use base qw(PIE::CORELIBS);

use constant {
  FREETEXT => 'ft',

  # find the AlgMed array position for allergy status types
  ACTIVE_LIST => 0,
  INACTIVE_LIST => 1,
  OTHERTYPES_LIST => 2,

  # AlgMed status values
  ACTIVE => 'A',
  INACTIVE => 'I',

  # Status type code indicating insert, update or delete
  UPDATE   => 'U',
  INSERT   => 'I',
  DELETE   => 'D', 

  # interface user id
  INTERFACE_USER_ID => 1,

  # race code idx table
  RACECODE => 'R',
  ETHNICITYCODE => 'EC',
  GENDERIDENTITY => 'GI',
  SEXUALORIENTATION => 'SX',

  # Boolean return codes
  NO    => 'N',
  YES   => 'Y',
  FAIL    => 0,
  SUCCESS => 1,
  TRUE  => 1,
  FALSE => 0,
  Z01 => 'Z01',
  OBX => 'OBX',
  CUSTOM_INDICATOR_SUB_ID => 'CI',

  # Identify the table used to find patients
  FOUND_ON_TRACKINGBOARD => 'pat',
  FOUND_IN_ARCHIVE => 'hst', 
 
  # error message when account number with slashes fails to create sub directory 
  SUBDIR_CREATE_ERROR => 'Failed to create sub directories for account number %s',
  
  # eCTAS value from patient_id_type.type
  ECTAS => 'ectas',
};

# Demo fields that are written to the demographics table (field => type) 
use constant DEMOGRAPHIC_FIELD_CODES => {
  'race' => RACECODE(),
  'ethnicity' => ETHNICITYCODE(),
  'gender_identity' => GENDERIDENTITY(),
  'sexual_orientation' => SEXUALORIENTATION(),
};

# Fields that can be updated when a merge message is procesed and the patient
# has been archived/removed from the ER
use constant MERGE_HST_FIELDS => [
  'gender','lname','fname','mname','suffix','custom_insurance_id','person',
  'zip','language','ssn','paycode','admitarea','admitroom','phone',
];

# Fields that can be updated when a merge message is procesed and the patient
# is still on the tracking board
use constant MERGE_PAT_FIELDS => [
  @{ MERGE_HST_FIELDS() }, 'dob','age','ageunits',
];

#### A44 ONLY #####
# Fields that can be updated when a merge message is procesed and the patient
# has been archived/removed from the ER
use constant MERGE_HST_FIELDS_A44 => [
  @{ MERGE_HST_FIELDS() }, 'medrec','acctnum',
];

#### A44 ONLY #####
# Fields that can be updated when a merge message is procesed and the patient
# is still on the tracking board
use constant MERGE_PAT_FIELDS_A44 => [
  @{ MERGE_PAT_FIELDS() }, 'medrec','acctnum',
];

# Depending on the Default Drug code system ( allergycode ) option,
# the oid for the mapped drug code system option will be used
# if no identifier is sent. For example when the allergycode 
# is set to 'fdb', any drug with no identifier will use
# the oid from the fdbHIC option.  The value for each key
# can be a scalar or hashref.  Logic in the
# _create_code_system_oid_map and get_drug_code_oid will
# need to handle the data correctly.
use constant DEFAULT_DRUG_CODE_SYSTEMS => {
  'dnum' => {
    'multummaindrugcode'      => 'multummaindrugcode',
    'multumdrugid'            => 'multumdrugid',
    'multumallergycategoryid' => 'multumallergycategoryid',
  },
  'rxnorm' => 'rxnorm',
  'ndc'    => 'ndc',
};

# Error message to send to Pulsecheck when an error occurs
# when making calls it IBEX::AlgMed.
use constant ALGMED_ERROR_MESSAGES => {
  IBEX::AlgMed::DB_INSERT_FAILURE()            => 'A SQL Server error occurred.',
  IBEX::AlgMed::DB_UPDATE_FAILURE()            => 'A SQL Server error occurred.',
  IBEX::AlgMed::DUPLICATE_ALGMED_EXISTS()      => 'A SQL Server error occurred.',
  IBEX::AlgMed::TRANSACTION_COMMIT_FAILURE()   => 'A SQL Server error occurred.',
  IBEX::AlgMed::TRANSACTION_ROLLBACK_FAILURE() => 'A SQL Server error occurred.',
  IBEX::AlgMed::TRANSACTION_START_FAILURE()    => 'A SQL Server error occurred.',
};


sub new {
  my $class = shift;
  my $paths = shift;
  my $self  = {};
  bless( $self, $class );

  require "$paths->{ 'local_root' }\\root\\lib06.ibx";
  require "$paths->{ 'local_root' }\\root\\lib12.ibx";
  require "$paths->{ 'local_root' }\\root\\lib20.ibx";
  require "$paths->{ 'local_root' }\\root\\lib34.ibx";

  return $self;
}

sub process_message {
	my $self = shift;
	my $heap = shift;

	## LIBCORE SETTING ##
	$self->{__PACKAGE__} = __PACKAGE__;

	## Set globals off objects
	##
	my $systime = corelib::timestamp_no_secs();
	my $sysdate = substr( $systime, 0, 8 );

	$self->{'db'}             = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{'trace'}          = $heap->{'msgtrace'};
	$self->{'fields'}         = $heap->{'message'}->{'mapped'};
	$self->{'logger'}         = $heap->{'logger'};
	$self->{'root'}           = $heap->{'paths'}->{'root'};
	$self->{'ibexdb'}         = IBEX::DB->allocate();
	$self->{'options'}        = $heap->{'options'};
	$self->{'msh_site'}       = $heap->{'msh_site'};
	$self->{'hiequeue'}       = $heap->{'paths'}->{'hiequeue'}."outbound\\\\";
	$self->{'delimiters'}     = $heap->{'message'}->{'delimiters'};
	$self->{'message_id'}     = $heap->{'message id'};

	$self->{'systime'}     = $systime;
	$self->{'sysdate'}     = $sysdate;
	$self->{'site_match'}  = 'N';
	$self->{'event_match'} = 'N';
	$self->{'user'}        =  0;
	$self->{'adt_match'}   = '';

	$self->{idx} = {'1' => {'G' => {
					'M' => 'Male',
					'F' => 'Female',
					'O' => 'Other',
					'U' => 'Unknown'
					}
				}
	};

	$self->{misc}        = {};
	$self->{anycs}       = {};
	$self->{anynames}    = {};

	my %other_data = (
		'patient_fname'   => $self->{fields}->{'patient'}->{'fname'},
		'patient_lname'   => $self->{fields}->{'patient'}->{'lname'},
		'patient_mname'   => $self->{fields}->{'patient'}->{'mname'},
		'patient_medrec'  => $self->{fields}->{'patient'}->{'medrec'},
		'patient_acctnum' => $self->{fields}->{'patient'}->{'acctnum'},
		'patient_dob'     => $self->{fields}->{'patient'}->{'dob'},
		'message_type'    => $self->{fields}->{'message'}->{'type'},
		'message_event'   => $self->{fields}->{'event'}->{'type'}
	);

	## HIE check creates trigger file for HIE Retrieve interface
	## 
	$self->_check_hie($heap);

	$self->{lns}     = [split(/\x0D\s*/,$heap->{'message'}->{'raw'})];
	$self->{fldhash} = $self->listoffields();

	$self->{logger}->update_hl7($self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options($heap);
	$self->_create_code_system_oid_map($heap);

	## EXIT IF MESSAGE TYPE IS NOT USED
	##
	if ( $self->{event_match} eq 'N' ) {
		$self->{logger}->add_info($self->{message_id},'PE_36');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('MESSAGE EVENT TYPE = N','PIE_ERROR_MESSAGE_NOT_PROCESSED');
			$self->{trace}->{write}->((caller(0))[1..3]);
		}
		return;
	}

    # Get site ORG preferences
    my $org_prefs = IBEX::SitePreferences->new($self->{'db'}->{'ibex'}, $self->{msh_site})->{'prefs'}->{IBEX::SitePreferences::ORG_PREFERENCES()};

    # eCTAS flag 'Y' or 'N'
    my $ectas_flag = $org_prefs->{'ectas'};

    # Error when no account number available except when site is using ectas (can use ectas id as the identifier in place of acctnum)
	if ( $self->{fields}->{'event'}->{'type'} ne 'A34' && $self->{fields}->{'event'}->{'type'} ne 'A44' && $ectas_flag ne 'Y') {
		if ( $self->{fields}->{'patient'}->{'acctnum'} le ' ' ) {
			$self->{logger}->add_info($self->{message_id},'PE_40');
			$self->{logger}->add_info($self->{message_id},'PE_36');
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->('PIE_ERROR_NO_ACCOUNT_NUM','PIE_ERROR_MESSAGE_NOT_PROCESSED','EVENT TYPE NOT EQUAL TO A34 and A44');
				$self->{trace}->{write}->((caller(0))[1..3]);
			}
			return;
		}
	}

	$self->billing_logs();
	$self->process_fields();

        # verify and or create directory structure for account numbers containing single forward slash
        if ( $self->{fields}->{'patient'}->{'acctnum'} =~ /\// ) {
          unless( $self->create_acctnum_sub_directories( $self->{fields}->{'patient'}->{'acctnum'}, $self->{'root'}, $self->{'msh_site'} ) ) {
	    $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', sprintf ( SUBDIR_CREATE_ERROR(), $self->{fields}->{'patient'}->{'acctnum'} ) );
          }
        }

 	## GET PAST MEDICAL HISTORY ##
	$self->{fields}->{'patient'}->{'history'} = $self->build_pasthistory();
	if ( length($self->{fields}->{'patient'}->{'history'}) < 1 ) {
		$self->{fields}->{'patient'}->{'historytitle'} = '';
	}

	## GET ALLERGIES/MEDICATIONS ##
	if ($self->{trace}->{trace_on}) {
        my $parse_allergies = $self->parse_allergies($heap);
		$self->{'trace'}->{'add'}->( "PARSE ALLERGIES: \n\t".Dumper($parse_allergies));
		$self->{'trace'}->{'add'}->( "PARSE MEDICATIONS: \n\t".Dumper($heap->{'message'}->{'mapped'}->{'medication'}));
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	my $allergies_medications = $self->build_allergies_medications(
							$self->parse_allergies($heap),
							$heap->{'message'}->{'mapped'}->{'medication'});
	if ($self->{trace}->{trace_on}) {
          my $tmp = @{$allergies_medications} > 0 ? ( "\n\t\tVAL: ".join("\n\t\t",(@{$allergies_medications})) ) : '';
          $self->{trace}->{add}->("VAR $allergies_medications CURRENT VALUE: ".$tmp);
	}

	## PROCESS DELETE MESSAGES    ## |A23|A29|A11|A03
	if ( $self->{options}->{'deletemsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
		$self->{trace}->{add}->('PROCESS DELETE MESSAGES',
					"\t".'HASH VAR $self->{options}->{deletemsgs}->{val}: '.$self->{options}->{triagemsgs}->{val},
					"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});

		$self->delete_message();
	}

	## HISTORY FILTER PROCESS BEGIN TRIAGE MESSAGES    ## A04|A05
	if ($self->{options}->{'triagemsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/) {
		$self->{trace}->{add}->('HISTORY FILTER PROCESS BEGIN TRIAGE',
				"\t".'HASH VAR $self->{options}->{triagemsgs}->{val}: '.$self->{options}->{triagemsgs}->{val},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});
            
		$self->process_history($allergies_medications,$ectas_flag);
	}

       ## PROCESS TRANSFER MESSAGES  ## A01|A02|A06
       if ( $self->{options}->{'transfermsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
		$self->{trace}->{add}->('TRANSFER PROCESS',
				"\t".'HASH VAR $self->{options}->{transfermsgs}->{val}: '.$self->{options}->{transfermsgs}->{val},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});

		$self->process_transfer();
	}

        ## PROCESS UPDATE MESSAGES    ## A08
	if ( $self->{options}->{'updatemsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
		$self->{trace}->{add}->('UPDATE MESSAGES PROCESS',
				"\t".'HASH VAR $self->{options}->{updatemsgs}->{val}: '.$self->{options}->{updatemsgs}->{val},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});

		$self->process_update($allergies_medications);
	}


	# PROCESS UPDATE ALLERGIES/MEDICATIONS -- ORM, OMP Medication Message Processing and ADT_A60
	if ( $self->{options}->{'allergymsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ||
	     $self->{options}->{'medicationmsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
		$self->{trace}->{add}->('UPDATE MEDICATION/ALLERGIES PROCESS',
				"\t".'HASH VAR $self->{options}->{allergymsgs}->{val}: '.$self->{options}->{allergymsgs}->{val},
				"\t".'HASH VAR $self->{options}->{medicationmsgs}->{val}: '.$self->{options}->{medicationmsgs}->{val},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});
		$self->process_algmedupdate($allergies_medications);
	}

        ## PROCESS MERGE ACCTNUM        ## A44
	if ( $self->{options}->{'mergeacnmsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
		$self->{trace}->{add}->('MERGE ACCOUNT MESSAGE PROCESS',
				"\t".'HASH VAR $self->{options}->{mergeacnmsgs}->{val}: '.$self->{options}->{mergeacnmsgs}->{val},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});

		$self->process_merge_acctnum();
	}

        ## PROCESS MERGE MESSAGES     ## A18|A34|A35|A36
        if ( $self->{options}->{'mergemsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
		$self->{trace}->{add}->('MERGE MESSAGES PROCESS',
				"\t".'HASH VAR $self->{options}->{mergemsgs}->{val}: '.$self->{options}->{mergemsgs}->{val},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});

		$self->process_merge_messages();
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

sub delete_message { ## A23, A29, A11, A03
	my $self     = shift;
	my $parmlist = "admitarea,admitroom";
	my $results  = [];
	
	my $sql; 
	$sql = "SELECT ibex, site, $parmlist FROM pat WHERE site = ? AND acctnum = ?";
			      
	my $sqlvalues = [$self->{msh_site},$self->{fields}->{'patient'}->{'acctnum'}];  
	eval {
		$results  = $self->{'db'}->select_rows($sql,$sqlvalues)
	};
	if ($@) {
		print STDERR __PACKAGE__."::delete_message() select $@".(caller())[0]."\r\n";
	}

	my $old     = $results->[0];
	my $ibexkey = $results->[0]->{ibex} || 0;

	if ($ibexkey) {
		## for these adt types we ALWAYS set admitarea,admitroom to nothing ##

		$self->{fields}->{'patient'}->{'admitarea'} = '""';
		$self->{fields}->{'patient'}->{'admitroom'} = '""';

		## start of compare/printchart routines
		my ($nctflag, $nct, $fl) = $self->rpt( $ibexkey );
		my $where = {
		     field => 'acctnum',
		     value => $self->{fields}->{'patient'}->{'acctnum'},
		   };
	 
		$self->_get_all_fields('pat', $where);
		my $sqlfields = ();
		$sqlvalues = ();
		foreach my $fld (split(/\,/,$parmlist)) {
			my ( $title, $numeric ) = split( /\,/, $self->{fldhash}->{$fld} );
			($sqlfields, $sqlvalues) = $self->str( $self->{fields}->{'patient'}->{$fld},
						    $old->{$fld}, $fld, $title, $nctflag, $sqlfields, $sqlvalues
			);
		}
		
		$sql = 'UPDATE pat SET '. join(',',@{$sqlfields}).' WHERE ibex = ? AND site = ?';
		push(@{$sqlvalues},$ibexkey);
		push(@{$sqlvalues},$self->{msh_site}); 
		
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues)};

		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::delete_message() update $@".(caller())[0]."\r\n";
		}

		$self->rep( $nct, $ibexkey, $fl) unless ( $self->{'db'}->Error() );

	} else {
		$self->{trace}->{add}->('DELETING FROM ADT') if ($self->{trace}->{trace_on});
		
		$sql = 'DELETE adt WHERE acctnum = ? AND site = ?';
		$sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];

		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
		if ($@) {
			print STDERR __PACKAGE__."::delete_message() delete $@".(caller())[0]."\r\n";
		}
	}

} ## end delete msgs

sub process_history {  ## A04, A05
	my ($self, $allergies_medications,$ectas_flag) = @_;
	my $historyfilter = 'N';
	my $results = [];
	my $sql;

	## if the option is enabled, do not process triage msgs
	## if the patient is in archive set the historyfilter flag
	##
	if ($self->{options}->{'historyfilter'}->{'val'} eq 'Y' ) {
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PROCESS TRIAGE MESSAGES HISTORY FILTER Y',
				"\t".'HASH VAR $self->{options}->{triagemsgs}->{val}: '.$self->{options}->{'triagemsgs'}->{'val'},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'},
				"\t".'HASH VAR $self->{options}->{historyfilter}->{val}: '.$self->{options}->{'historyfilter'}->{'val'},
			);
		}
		
		$sql = 	'SELECT ibex FROM hst WHERE site = ? AND acctnum = ? ';
		my $sqlvalues = [$self->{msh_site},$self->{fields}->{'patient'}->{'acctnum'}];
		
		eval {$results  = $self->{'db'}->select_rows( $sql,$sqlvalues);};

		if ($@) {
			print STDERR __PACKAGE__."::process_history() $@".(caller())[0]."\r\n";
		}

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("\t".'VAR $historyfilter 1: '.$historyfilter,
						"\t".'VAR HST IBEX#: '.$results->[0]->{ibex});
		}

		$historyfilter = 'Y' if ( $results->[0]->{ibex} gt ' ' );

		$self->{trace}->{add}->("\t".'VAR $historyfilter 2: '.$historyfilter,
					"\t".'HASH VAR $self->{options}->{triagemsgs}->{val}: '.$self->{options}->{'triagemsgs'}->{'val'},
					"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'}
		) if ($self->{trace}->{trace_on});

		if ( $historyfilter eq 'Y' ) {
			$self->{logger}->add_info($self->{message_id},'PM_23','history filter is set to Y');
			$self->{trace}->{add}->('PIE_PATIENT_EXISTS_IN_ARCHIVE',
						"\t".'PATIENT NOT PROCESSED',
						"\t".'ARCHIVE PATIENT IBEX VAR: '.$results->[0]->{ibex}
			) if ($self->{trace}->{trace_on});
		}
	}

  # if the patient is not in archive 
	if ($historyfilter ne 'Y' ) {
	 	if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->('PROCESS TRIAGE MESSAGES HISTORY FILTER N',
				"\t".'HASH VAR $self->{options}->{triagemsgs}->{val}: '.$self->{options}->{'triagemsgs'}->{'val'},
				"\t".'HASH VAR $self->{fields}->{event}->{type}: '.$self->{fields}->{'event'}->{'type'},
				"\t".'HASH VAR $self->{options}->{historyfilter}->{val}: '.$self->{options}->{'historyfilter'}->{'val'},
			);
		}
    
		$self->wri_adr();
		$self->{adt_match} = 'N';
		my ($ibexkey,$parmlist,$old,$results,$adtkey,$sqlerror,$sql);

        my @parameters = ('medrec','dob','complaint','paycode','zip','language','ssn','acctnum','age','ageunits','gender','lname','fname','suffix','phone','mname','attid','admid','refid','attdoc','admdoc','refdoc','unit','admitcode','person','withdraw','ttranscode','custom_insurance_id');
    
		unless ($self->{fields}->{'patient'}->{'lname'} eq 'DOE'
			&& $self->{fields}->{'patient'}->{'fname'} eq 'JOHN' ) {

            $parmlist = join(',', @parameters);

            # Add pat table to each column name
            my @sql_params = map { 'pat.' . $_ } @parameters;
            # Create parameter query string
            my $sql_param_string = join(',',@sql_params);

            $sql = "SELECT pat.ibex,pat.site,$sql_param_string FROM pat " .
                   "LEFT JOIN patient_id ON pat.ibex = patient_id.ibex " .
                   "LEFT JOIN patient_id_type ON patient_id.patient_id_type_id = patient_id_type.patient_id_type_id " .
                   "WHERE pat.site=? " .
                   "AND ((pat.gender=? AND pat.lname=? AND pat.fname=? AND pat.dob=?) " ;
                   
                   if ($ectas_flag ne "Y") {  
                   	 # non-ectas clients use account number 
                   	 $sql .= "OR pat.acctnum=?) " ;
                   } else {  
                   	 # ectas client use the patient if 
           				 	 $sql .= "OR (patient_id_type.type=? AND patient_id.patient_id=?))";
           				 }		   				 
           				 
			my @parms;
            
			push (@parms,$self->{msh_site});			
			push (@parms,$self->{fields}->{'patient'}->{'gender'});
			push (@parms,$self->{fields}->{'patient'}->{'lname'});
			push (@parms,$self->{fields}->{'patient'}->{'fname'});
			push (@parms,$self->{fields}->{'patient'}->{'dob'});
			
			if ($ectas_flag ne 'Y') {
				# non-ectas clients use account number
				push (@parms,$self->{fields}->{'patient'}->{'acctnum'} );
			} else {
				# ectas client use the patient if 
      	push (@parms, ECTAS());
      	push (@parms,$self->{fields}->{'patient'}->{'altvisitnum'});
      }
 
			eval {$results  = $self->{'db'}->select_rows($sql,\@parms);};

			if ($@) {
				print STDERR __PACKAGE__."::process_history() $@".(caller())[0]."\r\n";
			}

			$old     = $results->[0];
			$ibexkey = $results->[0]->{ibex};
		}

		$self->{trace}->{add}->('START OF COMPARE/PRINTCHART ROUTINES',
				'ARRAY VAR $ibexkey: '.$ibexkey
		) if ($self->{trace}->{trace_on});

    # patient is found in PAT table
    my $sqlfields = ();
    my $sqlvalues = ();
    
    if ( $ibexkey ) {

			$self->{adt_match} = 'Y';
			## start of compare/printchart routines
			$self->{trace}->{add}->('COMPARING PRINTCHART ROUTINES') if ($self->{trace}->{trace_on});
			my ($nctflag, $nct, $fl ) = $self->rpt( $ibexkey );

			$self->{trace}->{add}->('CHECK $DB QUERY FOR COMPLAINT VALUE',
				   'VAR $DB->Data(complaint): '.$old->{'complaint'}
			) if ($self->{trace}->{trace_on});

			if ($self->{options}->{'updatecomplaint'}->{'val'} eq 'N' ) {
				$parmlist =~ s/complaint\,//g;
			} elsif ($self->{options}->{'updatecomplaint'}->{'val'} eq 'O' && $old->{'complaint'} gt ' ') {
				$parmlist =~ s/complaint\,//g;
			}

		        my $where = {
		          field => 'ibex',
		          value => $ibexkey,
		        };

		        $self->_get_all_fields('pat', $where);

			# update demographics table
			foreach my $demo_field ( keys DEMOGRAPHIC_FIELD_CODES() ) {
			  if ( $self->{ 'fields' }->{ 'patient' }->{ $demo_field } =~ /\S/) {
			    ## update patient demographics for this field (ie 'race')  (A04/A05 patient found in pat table)
			    unless( $self->_update_demographics_table( 'ibexid' => $ibexkey, 'type' => UPDATE(), 'demolist' =>  $self->{ 'fields' }->{ 'patient' }->{ $demo_field }, 'demofield' => $demo_field ) ) {
			      print STDERR __PACKAGE__."::process_history() Failed to update 1 or more patient " . $demo_field . " demographics for ibex: " . $ibexkey . "\r\n";
			    }
			  }
			}


			($sqlfields,$sqlvalues) = $self->_bld_sql( "PAT", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues);

			if ($self->{a04time} lt $ibexkey) {
				my $greet_time = substr($self->{a04time},0,12);
				push(@{$sqlfields}, 'greet_time = ?');
				push(@{$sqlvalues}, $greet_time);				
				_update_trxdate($self, $ibexkey, $self->{msh_site}, $self->{old_patient_info}, $greet_time);
			}
			
			$sql = 'UPDATE pat SET ' .join(',',@{$sqlfields}). ' WHERE ibex = ? AND site = ?';
			push(@{$sqlvalues},$ibexkey); 
			push(@{$sqlvalues},$self->{msh_site});
		
			eval {$results  = $self->{'db'}->execute( $sql,$sqlvalues);};
			if ($@) {
				$self->_print_SQL_error();					
				print STDERR __PACKAGE__."::process_history() $@".(caller())[0]."\r\n";
			}

			unless (  $self->{'db'}->Error()) {
				$self->rep( $nct, $ibexkey, $fl );
				# IBEX::LIB06::time_to_reg returns three possible values
				# 0     - A 'Time to Registration' transaction already exists 
				#         for this IBEX number OR the time difference between
				#         the current time and the IBEX number is 0.
				# 1     - A 'Time to Registration' transaction was successfully added
				# error - An error occurred while attempting to add a 'Time to Registration' transaction 
				my $error = IBEX::LIB06::time_to_reg( $ibexkey, $self->{msh_site}, 0, 1, 1 ); 
				if ( $error !~ /^\d$/) {
					$self->{logger}->add_info($self->{message_id},'PE_61', $error);
					$self->{trace}->{add}->('PIE_ERROR_REG_TIME_NOT_CALC:' . $error) if ($self->{trace}->{trace_on});
				}

                                ## Update custom indicators for existing patient ##
                                if ( $self->custom_indicators_defined() ) {
                                  if ( $self->get_option( 'customindicatorsegment' ) eq OBX() ) {
                                    $self->update_custom_indicators_from_OBX( $ibexkey );
                                  } elsif ( $self->get_option( 'customindicatorsegment' ) eq Z01() ) {
                                      $self->update_custom_indicators_from_Z01( $ibexkey );
                                  }
                                }

				$self->ins();
				my @pcpids;
				foreach ( 'att', 'adm', 'ref' ) {
					if ( $self->{fields}->{'patient'}->{ $_ . 'drid' } =~ /\S/ ) {
					push( @pcpids,{type => $_, user => $self->{fields}->{'patient'}->{ $_ . 'drid' } =~ m/^\"+$/ ? "" : $self->{fields}->{'patient'}->{ $_ . 'drid' } } );
					}
				}

				if ( @pcpids ) {
					my $ert = IBEX::LIB06::followup_doctors(
								\@pcpids, $self->{msh_site}, $ibexkey,
								INTERFACE_USER_ID(),
								$self->{options}->{'debug'}->{'val'}
					);

					if ( $ert && $ert != 1 ) {
						$self->{logger}->add_info($self->{message_id},'PE_2');
						$self->{trace}->{add}->('PIE_ERROR_ADDING_FOLLOWUP_DOCS') if ($self->{trace}->{trace_on});
					}
				}
			}

			if ( $self->{fields}->{'patient'}->{'history'} ) {
				$self->{trace}->{add}->("PROCESS ADDHISTORY FROM TRIAGE") if ($self->{trace}->{trace_on});
				$self->addhistory($ibexkey,$self->{fields}->{'patient'}->{'historytitle'},$self->{fields}->{'patient'}->{'history'});
			}

			$self->enter_allergies_medications($ibexkey, $allergies_medications) if (scalar(@{$allergies_medications}));


			if ( $self->{siteconf}->{'gottriadt'} eq 'Y' ) {

                # Create an outbound A08 trigger file for eCTAS
                if ( $ectas_flag eq 'Y' ){
                    $self->create_A08_ectas_trigger( $ibexkey );
                }

				my $ct =
					$self->{root} . 'link'
					. $IBEX::DIR . 'tri'
					. $IBEX::DIR
					. 'adt_A04_'
					. $ibexkey;
					open TX, ">$ct";
					print TX $self->{user};
					close TX;
			}
		} else {
			$self->{trace}->{add}->("INSERTING INTO ADT") if ($self->{trace}->{trace_on});
			## INSERT INTO ADT ##
			
			$sql = 'SELECT acctnum FROM adt WHERE acctnum = ? AND site = ?';
			$sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];
					
			eval {$adtkey  = $self->{'db'}->select_rows($sql,$sqlvalues)->[0]->{acctnum};	};

  			  		
			if ($@) {
				print STDERR __PACKAGE__."::process_history() $@".(caller())[0]."\r\n";
			}

			if ( $adtkey ) {
				$self->{adt_match} = 'Y';
			} else {
				$self->{adt_match} = 'N';
				# NOTE: Ethnic field needs to be here or ADT will not post - not NULL field
				my @adtfields = (
					'msgid',      'msgdate',
					'a04time',    'medrec',
					'first',      'last',
					'init',       'age',
					'ageunits',   'dob',
					'gender',     'race',
					'addr1',      'addr2',
					'city',       'state',
					'zip',        'county',
					'homephone',  'workphone',
					'language',   'marital',
					'religion',   'acctnum',
					'ssn',        'ethnic',
					'admitcode',  'attdrid',
					'attdrfirst', 'attdrlast',
					'refdrid',    'refdrfirst',
					'refdrlast',  'admdrid',
					'admdrfirst', 'admdrlast',
					'paycode',    'diag',
					'site',       'admitarea',
					'admitroom',  'unit',
					'ttranscode', 'person', 
					'withdraw',   'anotes',
					'history',    'historytitle',
					'suffix',     'ethnicity',
					'custom_insurance_id'
				);

				my @demographics = ( 'gender_identity', 'sexual_orientation' );

				my @all_adt_fields = ( @adtfields, @demographics );

				my @adtvalues;
				my @sqlholders;				
				foreach my $fld ( @all_adt_fields ) {

					# New demographics table entries (ones that are not in the adt table also) should be excluded
				        unless( $fld ~~ @demographics ){
				  	    push(@sqlholders,'?'); 
				        }
					
					## if a field has double quote (") update to empty
					$self->{fields}->{'patient'}->{$fld} = 
						($self->{fields}->{'patient'}->{$fld}=~ /^\"+$/  ? '' : $self->{fields}->{'patient'}->{$fld});
				    if ($self->{fields}->{'patient'}->{$fld} =~ /\S/) {
				      ## blank out the fields in @adtvalues that file to demographics table.  Instead, call the method that files them to demographics.


				      if ( exists DEMOGRAPHIC_FIELD_CODES()->{ $fld } && $self->{ 'fields' }->{ 'patient' }->{ $fld } =~ /\S/) { 

					    # New demographics table entries (ones that are not in the adt table also) should be excluded
					    unless( $fld ~~ @demographics ){
				  	    	push( @adtvalues, '' );
				            }
					    ## update patient demographics table (A04/A05 insert into adt)
					    unless( $self->_update_demographics_table( 'ibexid' => $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' }, 'type' => INSERT(), 'demolist' => $self->{ 'fields' }->{ 'patient' }->{ $fld }, 'demofield' => $fld ) ) {
					      print STDERR __PACKAGE__."::process_history() Failed to insert 1 or more patient " . $fld . " demographics for acctnum: " . $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' } . "\r\n";
					    }
				      } 
				      else {			
				  	      push(@adtvalues,  $self->{fields}->{'patient'}->{$fld} );
				      }
				    } 
				    else {
				      # New demographics table entries (ones that are not in the adt table also) should be excluded
				      unless( $fld ~~ @demographics ){
				        push( @adtvalues, '' );
				      }
				    }
				}
				
				my $sql =
					"insert INTO adt("
						. join( ',', @adtfields )
						. ") VALUES (" . join( ',', @sqlholders ) . ")";
				
				eval {$results  = $self->{'db'}->execute( $sql,\@adtvalues );};
				if ($@) {
					$self->_print_SQL_error();	
					$sqlerror = 1;		# set $dberror - because $self->{db}->Error() is reset by _print _SQL_error					
					print STDERR __PACKAGE__."::process_history() $@".(caller())[0]."\r\n";
				}

				unless ( $sqlerror ) {		
				  $self->ins() ;				
				  if (@{$allergies_medications}) {
					  $self->write_allergies_medications($allergies_medications);
				  }

                                  ## Insert custom indicators for new patient using account number ##
                                  if ( $self->custom_indicators_defined() ) {
                                    if ( $self->get_option( 'customindicatorsegment' ) eq OBX() ) {
                                      $self->insert_custom_indicators_from_OBX( $self->get_patient_field( 'acctnum' ) );
                                    } elsif ( $self->get_option( 'customindicatorsegment' ) eq Z01() ) {
                                        $self->insert_custom_indicators_from_Z01( $self->get_patient_field( 'acctnum' ) );
                                    }
                                  }

				}
			}
		}

  		if ( $self->{options}->{'triagemsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
  			unless ( $sqlerror ) {
  				if ( $self->{adt_match} eq 'Y' ) {
  					if ($adtkey) {
  					  $self->{logger}->add_info($self->{message_id},'PM_26', 'Triage updated');
  					} else {
  						$self->{logger}->add_info($self->{message_id},'PM_22');
  					}
  					$self->{trace}->{add}->('PIE_PATIENT_AUTO_MERGED') if ($self->{trace}->{trace_on});
  				} else {
  					$self->{logger}->add_info($self->{message_id},'PM_24');
  					$self->{logger}->add_info($self->{message_id},'PM_20');
  					$self->{trace}->{add}->('PIE_PATIENT_NOT_AUTO_MERGED',
  								'PIE_PATIENT_ADDED_ADT_LIST',
  								"\t".'HASH VAR: $self->{options}->{triagemsgs}->{val}: '.$self->{options}->{triagemsgs}->{val},
  								"\t".'HASH VAR: $self->{fields}->{event}->{type}: '.$self->{fields}->{event}->{type}
  					) if ($self->{trace}->{trace_on});
  				}
  			}
  		}
	}
}

sub process_merge_messages { ## A18, A34, A35, A36
	my $self    = shift;
	my $results = [];

	$self->wri_adr();
	my (%ibexkey, $key_lookup, $field_lookup, $set_acctnum, $set_acnmr, $set_medrec);

	if ($self->{fields}->{'patient'}->{'acctnum'} gt ' ' &&
	    $self->{fields}->{'patient'}->{'mergeacctnum'} gt ' ' ) {
			## if doing acctnum and medrec merge - single patient
			$key_lookup   = $self->{fields}->{'patient'}->{'mergeacctnum'};
			$field_lookup = 'acctnum';
            if ( ( $self->{fields}->{'patient'}->{'medrec'} gt ' ' ) && ( $self->{fields}->{'patient'}->{'mergemedrec'} gt ' ' ) ) {
				## if doing acctnum and medrec merge (A36/A18) - single patient
				$set_acnmr = 'Y';
			} else {
				## if doing only acctnum merge (A35)- single patient
				$set_acctnum = 'Y';
			  }
	} elsif ( $self->{fields}->{'patient'}->{'mergemedrec'} gt ' ' &&
		  $self->{fields}->{'patient'}->{'medrec'} gt ' ' ) {
			## if doing medrec merge (A34,A31) - multiple patients
			$field_lookup = 'medrec';
			$key_lookup   = $self->{fields}->{'patient'}->{'mergemedrec'};
			$set_medrec   = 'Y';
	}

	if ( $key_lookup le ' ' ) {
		if ( $field_lookup eq 'acctnum' ) {
			$self->{logger}->add_info($self->{message_id},'PE_37');
			$self->{trace}->{add}->('PIE_ERROR_MISSING_MERGE_ACCOUNT_NUM') if ($self->{trace}->{trace_on});
		} elsif ( $field_lookup eq 'medrec' ) {
			$self->{logger}->add_info($self->{message_id},'PE_38');
			$self->{trace}->{add}->('PIE_ERROR_MISSING_MERGE_MED_REC') if ($self->{trace}->{trace_on});
		  }

		$self->{logger}->add_info($self->{message_id},'PE_36');
		$self->{trace}->{add}->('PIE_ERROR_MESSAGE_NOT_PROCESSED') if ($self->{trace}->{trace_on});
	}

	my $parmlist = join(',', @{ MERGE_PAT_FIELDS() });
	
	my $sql;
	
	$sql = "SELECT ibex, medrec, acctnum, site, $parmlist FROM pat WHERE $field_lookup = ? AND site = ?";
	my $sqlvalues = [$key_lookup,$self->{msh_site}];
	
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
	
	if ($@) {
		print STDERR __PACKAGE__."::process_merge_messages() $@".(caller())[0]."\r\n";
	}

	for my $row (@{$results}) {
		my %old = %{$row};
		$ibexkey{ $row->{ibex} } = \%old;
	}

	if ( ! (keys %ibexkey) ) {
		if ( $field_lookup eq 'acctnum' ) {
			$self->{logger}->add_info($self->{message_id}, 'PE_32',
			$key_lookup );
			$self->{trace}->{add}->('PIE_ERROR_MERGE_ACCOUNT_NUM_NOT_FOUND','VAR $key_lookup: '.$key_lookup) if ($self->{trace}->{trace_on});
		} elsif ( $field_lookup eq 'medrec' ) {
			$self->{logger}->add_info($self->{message_id}, 'PE_34', $key_lookup );
			$self->{trace}->{add}->('PIE_ERROR_MERGE_MED_REC_NOT_FOUND', 'VAR $key_lookup: '.$key_lookup ) if ($self->{trace}->{trace_on});
		}
	}

	foreach my $ibx ( sort keys %ibexkey ) {
		my ( $nctflag, $nct, $fl ) = $self->rpt($ibx);
		
		my $where = {
		  field => $field_lookup,
		  value => $key_lookup,
		}; 
		$self->_get_all_fields('pat', $where);
		my $sqlfields = ();
		my $sqlvalues = ();
		my $old = $ibexkey{$ibx};

	    ## update patient demographics table 
		foreach my $demo_field ( keys DEMOGRAPHIC_FIELD_CODES() ) {
		  my $demo_value = $self->{ 'fields' }->{ 'patient' }->{ $demo_field };
		  if ( $demo_value =~ /\S/ ) {  #merge into pat A18, A34, A35, A36
	            unless( $self->_update_demographics_table( 'ibexid' => $ibx, 'type' => UPDATE(), 'demolist' => $demo_value, 'demofield' => $demo_field ) ) {
		          print STDERR __PACKAGE__."::process_merge_messages() Failed to update 1 or more patient " . $demo_field . " demographics for ibex: " . $ibx . "\r\n";
		    }
		  }
		}

		if ( $self->{options}->{'mergedemoupdate'}->{'val'} eq 'Y' ) {
			($sqlfields, $sqlvalues) = $self->_bld_sql( "PAT", $parmlist, $old, $nctflag, $sqlfields, $sqlvalues );
		}

		if ( $set_acctnum eq 'Y' || $set_acnmr eq 'Y' ) {
			( $sqlfields, $sqlvalues ) = $self->str(
				$self->{fields}->{'patient'}->{'acctnum'},
				$old->{'acctnum'}, 'acctnum', "Account Number",
				$nctflag, $sqlfields, $sqlvalues
			);

			## UPDATE THE RESULTS FILE ACCOUNT NUMBER ##
			my $results = IBEX::LIB06::lab_acct_merge(	$old->{'acctnum'},
																									$self->{fields}->{'patient'}->{'acctnum'},
																									$self->{root},
																									$self->{msh_site},
																									$ibx,
			);
		}

		if ( $set_medrec eq 'Y' || $set_acnmr eq 'Y' ) {
			( $sqlfields, $sqlvalues ) = $self->str(
				$self->{fields}->{'patient'}->{'medrec'},
				$old->{'medrec'},
				'medrec',
				"Medical Record Number",
				$nctflag, $sqlfields, $sqlvalues
			);
		}
		
		$sql = 'UPDATE pat SET '.join(',',@{$sqlfields}).' WHERE ibex = ? AND site = ?';
		push(@{$sqlvalues},$ibx);
		push(@{$sqlvalues},$self->{msh_site});
        
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};

		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::process_merge_messages() $@".(caller())[0]."\r\n";
		}

		$self->rep($nct, $ibx, $fl ) unless ( $self->{'db'}->Error() );
	}
	
	$parmlist = join(',', @{ MERGE_HST_FIELDS() });
	$sql = "SELECT ibex, medrec, acctnum, site, $parmlist FROM hst WHERE $field_lookup = ? AND site = ?";
	my $sqlvalues = [$key_lookup,$self->{msh_site}];
	
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
	
	if ($@) {
		print STDERR __PACKAGE__."::process_merge_messages() $@".(caller())[0]."\r\n";
	}

	%ibexkey = ();

	for my $row (@{$results}) {
		my %old = %{$row};
		$ibexkey{ $row->{ibex} } = \%old;
	}

	if ( ! (keys %ibexkey) ) {
		if ( $field_lookup eq 'acctnum' ) {
			$self->{logger}->add_info($self->{message_id}, 'PE_33',
			$key_lookup );
			$self->{trace}->{add}->('PIE_ERROR_MERGE_ACCOUNT_NUM_NOT_FOUND_ARCHIVE','VAR $key_lookup: '.$key_lookup) if ($self->{trace}->{trace_on});
		} elsif ( $field_lookup eq 'medrec' ) {
			$self->{logger}->add_info($self->{message_id}, 'PE_35',
			$key_lookup );
			$self->{trace}->{add}->('PIE_ERROR_MERGE_MED_REC_NOT_FOUND_ARCHIVE','VAR $key_lookup: '.$key_lookup) if ($self->{trace}->{trace_on});
		}
	}

	for my $ibx ( sort keys %ibexkey ) {
		my ( $nctflag, $nct, $fl ) = $self->rpt( $ibx );
		my $where = {
		    field => $field_lookup,
		    value => $key_lookup,
		  };		
		$self->_get_all_fields('hst', $where);
		my $sqlfields = ();
		my $sqlvalues = ();
		my $old   = $ibexkey{$ibx};

	    ## update patient demographics table 
		foreach my $demo_field ( keys DEMOGRAPHIC_FIELD_CODES() ) {
		  my $demo_value = $self->{ 'fields' }->{ 'patient' }->{ $demo_field };
		  if ( $demo_value =~ /\S/ ) { #merge into hst A18, A34, A35, A36
	            unless( $self->_update_demographics_table( 'ibexid' => $ibx, 'type' => UPDATE(), 'demolist' => $demo_value, 'demofield' => $demo_field ) ) {
		          print STDERR __PACKAGE__."::process_merge_messages() Failed to update 1 or more patient " . $demo_field . " demographics for ibex: " . $ibx . "\r\n";
		    }
		  }
		}	

		if ( $self->{options}->{'mergedemoupdate'}->{'val'} eq 'Y' ) {
			( $sqlfields, $sqlvalues) = $self->_bld_sql( "HST", $parmlist, $old, $nctflag, $sqlfields, $sqlvalues );
		}

		if ( $set_acctnum eq 'Y' || $set_acnmr eq 'Y' ) {
			( $sqlfields, $sqlvalues ) = $self->str(
				$self->{fields}->{'patient'}->{'acctnum'},
				$old->{'acctnum'}, 'acctnum', "Account Number",
				$nctflag, $sqlfields, $sqlvalues
			);

			## UPDATE THE RESULTS FILE ACCOUNT NUMBER ##
			my $results = IBEX::LIB06::lab_acct_merge(  $old->{'acctnum'},
																									$self->{fields}->{'patient'}->{'acctnum'},
																									$self->{root},
																									$self->{msh_site},
																									$ibx,
			);
		}

		if ( $set_medrec eq 'Y' || $set_acnmr eq 'Y' ) {
			( $sqlfields, $sqlvalues ) = $self->str(
				$self->{fields}->{'patient'}->{'medrec'},
				$old->{'medrec'}, 'medrec',
				"Medical Record Number",
				$nctflag, $sqlfields, $sqlvalues
			);
		}
		
		$sql = 'UPDATE hst SET '. join(',',@{$sqlfields}).' WHERE ibex = ? AND site = ?';
		push(@{$sqlvalues},$ibx);
		push(@{$sqlvalues},$self->{msh_site});
		
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};

		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::process_merge_messages() $@".(caller())[0]."\r\n";
		}

		$self->rep($nct, $ibx, $fl ) unless ( $self->{'db'}->Error() );
	}

	my %adtkey;
	my $parmlist1 = join(',', @{ MERGE_PAT_FIELDS() });
	$parmlist1 =~ s/fname/first/g;
	$parmlist1 =~ s/lname/last/g;
	$parmlist1 =~ s/mname/init/g;
	$parmlist1 =~ s/phone/homephone/g;
	
	$sql = "SELECT medrec, acctnum, site, $parmlist1 FROM adt WHERE $field_lookup = ? AND site = ?";
	my $sqlvalues = [$key_lookup,$self->{msh_site}];
   			
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
	
	if ($@) {
		print STDERR __PACKAGE__."::process_merge_messages() $@".(caller())[0]."\r\n";
	}

	for my $row (@{$results}) {
		my %old = %{$row};
		$adtkey{ $row->{acctnum} } = \%old;
	}

	for my $acn ( sort keys %adtkey ) {
		my ($nctflag);
		my $sqlfields = ();
		my $sqlvalues = ();		
		my $old = $adtkey{$acn};

	    ## update demographics table
		foreach my $demo_field ( keys DEMOGRAPHIC_FIELD_CODES() ) {
		  my $demo_value = $self->{ 'fields' }->{ 'patient' }->{ $demo_field };
		  if ( $demo_value =~ /\S/ ) { #merge into adt A18, A34, A35, A36
		        # first call is to delete the demographics info for the old account number
	            unless( $self->_update_demographics_table( 'ibexid' => $acn, 'type' => DELETE(), 'demolist' => $demo_value, 'demofield' => $demo_field ) ) {
		          print STDERR __PACKAGE__."::process_merge_messages() Failed to delete 1 or more patient " . $demo_field . " demographics for ibex: " . $acn . "\r\n";
		    }
			    # now enter demographics info on the new account number
	            unless( $self->_update_demographics_table( 'ibexid' => $self->{fields}->{'patient'}->{'acctnum'}, 'type' => INSERT(), 'demolist' => $demo_value, 'demofield' => $demo_field ) ) {
		          print STDERR __PACKAGE__."::process_merge_messages() Failed to update 1 or more patient " . $demo_field . " demographics for ibex: " . $key_lookup . "\r\n";
		    }
		  }
		}

		if ( $self->{options}->{'mergedemoupdate'}->{'val'} eq 'Y' ) {
			($sqlfields,$sqlvalues) = $self->_bld_sql( "ADT", $parmlist1, $old, $nctflag, $sqlfields,$sqlvalues);
		}

		if ( $set_acctnum eq 'Y' || $set_acnmr eq 'Y' ) {
			( $sqlfields,$sqlvalues ) = $self->str(   $self->{fields}->{'patient'}->{'acctnum'},
							$old->{'acctnum'}, 'acctnum', "", $nctflag, $sqlfields,$sqlvalues
			);

			## UPDATE THE RESULTS FILE ACCOUNT NUMBER ##
			my $results = IBEX::LIB06::lab_acct_merge(  $old->{'acctnum'},
																									$self->{fields}->{'patient'}->{'acctnum'},
																									$self->{root},
																									$self->{msh_site},
																									'',									# patient does not have an ibex number at this point
			);
		}

		if ( $set_medrec eq 'Y' || $set_acnmr eq 'Y' ) {
			( $sqlfields,$sqlvalues ) = $self->str(   $self->{fields}->{'patient'}->{'medrec'},
							$old->{'medrec'}, 'medrec', "", $nctflag, $sqlfields,$sqlvalues
			);
		}
		
		my $sql = 'UPDATE adt SET '.join(',',@{$sqlfields}).' WHERE acctnum = ? AND site = ?';
		push (@{$sqlvalues},$acn);
		push (@{$sqlvalues},$self->{msh_site});   

		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
		
		if ($@) {
			$self->_print_SQL_error();			
			print STDERR __PACKAGE__."::process_merge_messages() $@".(caller())[0]."\r\n";
		}
	}
}

sub process_merge_acctnum { ## A44
	my $self    = shift;
	my $results = [];
	my $sql;

	$self->wri_adr();
	my ($sqlln, $nctflag, $nct, $fl, $lookup_k);

	if ( $self->{fields}->{'patient'}->{'acctnum'} gt ' ' ) {
		$lookup_k = $self->{fields}->{'patient'}->{'acctnum'};
	} else {
		$lookup_k = $self->{fields}->{'patient'}->{'mergeacctnum'};
	}

	if ( $lookup_k le ' ' ) {
		$self->{logger}->add_info($self->{message_id},'PE_40');
		$self->{logger}->add_info($self->{message_id},'PE_36');
		$self->{trace}->{add}->('PIE_ERROR_NO_ACCOUNT_NUM','PIE_ERROR_MESSAGE_NOT_PROCESSED') if ($self->{trace}->{trace_on});
	}

	my $parmlist = join(',', @{ MERGE_PAT_FIELDS_A44() });
			
	$sql = "SELECT ibex, site, $parmlist FROM pat WHERE acctnum = ? AND site = ?";
	my $sqlvalues = [$lookup_k,$self->{msh_site}];
	
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
	
	if ($@) {
		print STDERR __PACKAGE__."::process_merge_acctnum() $@".(caller())[0]."\r\n";
	}

	my $old     = $results->[0];
	my $ibexkey = $results->[0]->{ibex};


	if ( $ibexkey ) {
		( $nctflag, $nct, $fl ) = $self->rpt( $ibexkey );
		my $where = {
		    field => 'acctnum',
		    value => $lookup_k,
		}; 		
		  
		my $sqlfields = ();
		my $sqlvalues = ();
		$self->_get_all_fields('pat', $where);
		($sqlfields,$sqlvalues) = $self->_bld_sql( "PAT", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues );
		  
		$sql = 'UPDATE pat SET '. join(',',@{$sqlfields}).' WHERE ibex = ? AND site = ?';
		push(@{$sqlvalues},$ibexkey);
		push(@{$sqlvalues},$self->{msh_site});
        
		eval {$results  = $self->{'db'}->execute($sql, $sqlvalues);};
		
		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::process_merge_acctnum() $@".(caller())[0]."\r\n";
		}

		$self->rep( $nct, $ibexkey, $fl ) unless ( $self->{'db'}->Error() );

		## UPDATE THE RESULTS FILE ACCOUNT NUMBER
		##
		my $results = IBEX::LIB06::lab_acct_merge(  $old->{'acctnum'},
																								$self->{fields}->{'patient'}->{'acctnum'},
																								$self->{root},
																								$self->{msh_site},
																								$ibexkey,						# AKA, the ibex number
		);
	} else {
		
		$parmlist = join(',', @{ MERGE_HST_FIELDS_A44() });
		$sql = "SELECT ibex, site, $parmlist FROM hst WHERE acctnum = ? AND site = ?";
		my $sqlvalues = [$lookup_k,$self->{msh_site}];
    		
		eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);	};
		if ($@) {
			print STDERR __PACKAGE__."::process_merge_acctnum() $@".(caller())[0]."\r\n";
		}

		my $old     = $results->[0];
		my $ibexkey = $results->[0]->{ibex};
		my $where = {
		    field => 'acctnum',
		    value => $lookup_k,
		  };	
	  $self->_get_all_fields('hst', $where);
	  
	  my $sqlfields = ();
	  my $sqlvalues = ();
		if ( $ibexkey ) {
			( $nctflag, $nct, $fl ) = $self->rpt( $ibexkey );
			($sqlfields,$sqlvalues) = $self->_bld_sql( "HST", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues );
	
			my $sql = 'UPDATE hst SET '.join(',',@{$sqlfields}).' WHERE ibex = ? AND site = ?';	
			push (@{$sqlvalues},$ibexkey);
			push (@{$sqlvalues},$self->{msh_site});
						
			eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
			
			if ($@) {
				$self->_print_SQL_error();					
				print STDERR __PACKAGE__."::process_merge_acctnum() $@".(caller())[0]."\r\n";
			}

			$self->rep($nct, $ibexkey, $fl ) unless ( $self->{'db'}->Error() );

			## UPDATE THE RESULTS FILE ACCOUNT NUMBER ##
			my $results = IBEX::LIB06::lab_acct_merge(  $old->{'acctnum'},
																									$self->{fields}->{'patient'}->{'acctnum'},
																									$self->{root},
																									$self->{msh_site},
																									$ibexkey,						# AKA, the ibex number
			);
		} else {
			my $parmlist1 = join(',', @{ MERGE_PAT_FIELDS_A44() });
			$parmlist1 =~ s/fname/first/g;
			$parmlist1 =~ s/lname/last/g;
			$parmlist1 =~ s/mname/init/g;
			$parmlist1 =~ s/phone/homephone/g;
			
			my $sql= "SELECT site, $parmlist1 FROM adt WHERE acctnum = ? AND site = ?";
			my $sqlvalues = [$lookup_k,$self->{msh_site}];
			
			eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
			
			if ($@) {
				print STDERR __PACKAGE__."::process_merge_acctnum() $@".(caller())[0]."\r\n";
			}

			my $old     = $results->[0];
			my $sqlfields = ();
			my $sqlvalues = ();			
			($sqlfields,$sqlvalues) = $self->_bld_sql( "ADT", $parmlist1, $old, $nctflag, $sqlfields,$sqlvalues);
			
			my $sql = 'UPDATE adt SET '.join(',',@{$sqlfields}).' WHERE acctnum = ? AND site = ?';
			push(@{$sqlvalues},$lookup_k); 
			push(@{$sqlvalues},$self->{msh_site});	
					
			eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
			
			if ($@) {
				$self->_print_SQL_error();					
				print STDERR __PACKAGE__."::process_merge_acctnum() $@".(caller())[0]."\r\n";
			}
		}
	}
}

sub process_update { ## A08
	my ($self, $allergies_medications) = @_;
	my $results = [];

	$self->wri_adr();
	my ($nctflag, $nct, $fl);

	my $parmlist =  "gender,lname,fname,mname,suffix,dob,complaint,paycode,zip,language,".
			"ssn,age,ageunits,phone,unit,admitcode,attid,admid,refid,attdoc,admdoc,refdoc,";

	$parmlist .=  "person,withdraw,ttranscode,custom_insurance_id";
	
	my $sql = "SELECT ibex, site, $parmlist FROM pat WHERE acctnum = ? AND site = ?";
	my $sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];
  
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};

	if ($@) {
		print STDERR __PACKAGE__."::process_update() $@".(caller())[0]."\r\n";
	}

	my $old     = $results->[0];
	my $ibexkey = $results->[0]->{ibex};

	if ( $ibexkey ) {
		my ( $nctflag, $nct, $fl ) = $self->rpt( $ibexkey );
		$self->{trace}->{add}->('CHECK $DB QUERY FOR COMPLAINT VALUE',
					'VAR $DB->Data(complaint): '.$old->{'complaint'}
		) if ($self->{trace}->{trace_on});

		if ($self->{options}->{'updatecomplaint'}->{'val'} eq 'N' ) {
			$parmlist =~ s/complaint\,//g;
		} elsif ($self->{options}->{'updatecomplaint'}->{'val'} eq 'O' && $old->{'complaint'} gt ' ' ) {
			$parmlist =~ s/complaint\,//g;
		}

		my $where = {
		    field => 'acctnum',
		    value => $self->{fields}->{'patient'}->{'acctnum'},
	        };		

		$self->_get_all_fields('pat', $where);

		# update demographics table
		foreach my $demo_field ( keys DEMOGRAPHIC_FIELD_CODES() ) {
		  if ( $self->{ 'fields' }->{ 'patient' }->{ $demo_field } =~ /\S/) {
		    ## update patient demographics table for this field (A08 to pat table)
		    unless( $self->_update_demographics_table( 'ibexid' => $ibexkey, 'type' => UPDATE(), 'demolist' => $self->{ 'fields' }->{ 'patient' }->{ $demo_field }, 'demofield' => $demo_field ) ) {
		      print STDERR __PACKAGE__."::process_update() Failed to update 1 or more patient " . $demo_field . " demographics for ibex: " . $ibexkey . "\r\n";
		    }
		  }
		}


		my $sqlfields = ();
		my $sqlvalues = ();	
		
		($sqlfields,$sqlvalues) = $self->_bld_sql( "PAT", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues );
		
		my $sql = 'UPDATE pat SET '.join( ',',@{$sqlfields}). ' WHERE ibex =? AND site = ?';
		push(@{$sqlvalues},$ibexkey);
		push(@{$sqlvalues},$self->{msh_site}); 
    	  	
		eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
		
		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::process_update() $@".(caller())[0]."\r\n";
		}

		unless ( $self->{'db'}->Error() ) {
			$self->rep( $nct, $ibexkey, $fl );
			$self->ins();
			my @pcpids;
			foreach ( 'att', 'adm', 'ref' ) {
				if ( $self->{fields}->{'patient'}->{ $_ . 'drid' } =~ /\S/ ) {
					push( @pcpids,{type => $_, user => $self->{fields}->{'patient'}->{ $_ . 'drid' } =~ m/^\"+$/ ? "" : $self->{fields}->{'patient'}->{ $_ . 'drid' } } );
				}
			}
			
			if ( @pcpids ) {
				my $ert = IBEX::LIB06::followup_doctors(
							\@pcpids, $self->{msh_site}, $ibexkey,
							INTERFACE_USER_ID(),
							$self->{options}->{'debug'}->{'val'}
				);

				if ( $ert && $ert != 1 ) {
					$self->{logger}->add_info($self->{message_id},'PE_2');
					$self->{trace}->{add}->('PIE_ERROR_ADDING_FOLLOWUP_DOCS') if ($self->{trace}->{trace_on});
				}
			}

                        ## Update custom indicators for existing patient ##
                        if ( $self->custom_indicators_defined() ) {
                          if ( $self->get_option( 'customindicatorsegment' ) eq OBX() ) {
                            $self->update_custom_indicators_from_OBX( $ibexkey );
                          } elsif ( $self->get_option( 'customindicatorsegment' ) eq Z01() ) {
                              $self->update_custom_indicators_from_Z01( $ibexkey );
                          }
                        }
		}

		if ( $self->{fields}->{patient}->{history} ) {
			$self->{trace}->{add}->("PROCESS ADDHISTORY FROM UPDATE") if ($self->{trace}->{trace_on});
			$self->addhistory($ibexkey,$self->{fields}->{'patient'}->{'historytitle'},$self->{fields}->{'patient'}->{'history'},$self->{trace});
		}

		$self->enter_allergies_medications($ibexkey, $allergies_medications) if (scalar(@{$allergies_medications}));

		if ( $self->{siteconf}->{'gottriadt'} eq 'Y' ) {
			my $ct = $self->{root} . 'link'.
				 $IBEX::DIR . 'tri'.
				 $IBEX::DIR.
				 'adt_A08_'.
				 $ibexkey;

			open TX, ">$ct";
			print TX $self->{user};
			close TX;
		}
	} else {
		
    my $sql = 'SELECT * FROM adt WHERE acctnum = ? AND site = ?';
    my $sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];	
    	
    eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};
    
		if ($@) {
			print STDERR __PACKAGE__."::process_update() $@".(caller())[0]."\r\n";
		}

		$old       = $results->[0];
		my $adtkey = $results->[0]->{acctnum};

		if ( $adtkey ) {
			$parmlist = "first,last,init,suffix,gender,ssn,dob,age,ageunits,paycode,zip,addr1,addr2,".
				    "city,state,county,marital,religion,language,unit,admitcode,".
				    "homephone,workphone,attdrid,admdrid,refdrid,".
				    "attdrfirst,attdrlast,admdrfirst,admdrlast,refdrfirst,refdrlast,".
				    "diag,allergy,";

			$parmlist .= 'withdraw,person,custom_insurance_id';
			$parmlist .= ',history,historytitle' if ( $self->{fields}->{patient}->{history} );
			my $where = {
				field => 'acctnum',
				value => $self->{fields}->{'patient'}->{'acctnum'},
			};			
			
			$self->_get_all_fields('adt', $where);
			
			my $sqlfields = ();
			my $sqlvalues = ();

			# update demographics table
			foreach my $demo_field ( keys DEMOGRAPHIC_FIELD_CODES() ) {
			  if ( $self->{ 'fields' }->{ 'patient' }->{ $demo_field } =~ /\S/) {
			    ## update patient demographics for this field (A08 to adt table)
			    unless( $self->_update_demographics_table( 'ibexid' => $adtkey, 'type' => INSERT(), 'demolist' => $self->{ 'fields' }->{ 'patient' }->{ $demo_field }, 'demofield' => $demo_field ) ) {
			      print STDERR __PACKAGE__."::process_update() Failed to update 1 or more patient " . $demo_field . " demographics for ibex: " . $adtkey . "\r\n";
			    }
			  }
			}

                        ## Update custom indicators for existing patient in ADT ##
                        if ( $self->custom_indicators_defined() ) {
                          if ( $self->get_option( 'customindicatorsegment' ) eq OBX() ) {
                            $self->insert_custom_indicators_from_OBX( $adtkey );
                          } elsif ( $self->get_option( 'customindicatorsegment' ) eq Z01() ) {
                              $self->insert_custom_indicators_from_Z01( $adtkey );
                          }
                        }

			($sqlfields,$sqlvalues) = $self->_bld_sql( "ADT", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues );
			
			my $sql = 'UPDATE adt SET '. join(',',@{$sqlfields}).' WHERE acctnum = ? AND site = ?';
			push(@{$sqlvalues},$self->{fields}->{'patient'}->{'acctnum'});
			push(@{$sqlvalues},$self->{msh_site});
			
			eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};     

			if ($@) {
				$self->_print_SQL_error();						
				print STDERR __PACKAGE__."::process_update() $@".(caller())[0]."\r\n";
			}

			$self->ins() unless ( $self->{'db'}->Error());
			if (@{$allergies_medications}) {
				$self->write_allergies_medications($allergies_medications);
			}
		}
	}
}

sub process_transfer { ## A01
	my $self    = shift;
	my $results = shift;

	my $sql;
	my $sqlfields = ();
	my $sqlvalues = ();	
	my $parmlist = "admitarea,admitroom";
	
	$sql = "SELECT ibex, site, $parmlist FROM pat WHERE acctnum = ? AND site = ?";
	$sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];
	
	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};

	if ($@) {
		print STDERR __PACKAGE__."::process_transfer() $@".(caller())[0]."\r\n";
	}

	my $old     = $results->[0];
	my $ibexkey = $results->[0]->{ibex};

	
	if ( $ibexkey ) {
		my ( $nctflag, $nct, $fl ) = $self->rpt( $ibexkey );
		my $where = {
		    field => 'acctnum',
		    value => $self->{fields}->{'patient'}->{'acctnum'},
		  };
  
	  $self->_get_all_fields('pat', $where);
	  $sqlfields = ();
	  $sqlvalues	= ();
	  ($sqlfields,$sqlvalues) = $self->_bld_sql( "PAT", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues );
	  
	  $sql = 'UPDATE pat SET '.join(',', @{$sqlfields}).' WHERE ibex = ? AND site =? ';
	  push(@{$sqlvalues},$ibexkey);  
	  push(@{$sqlvalues},$self->{msh_site});
	  
	  eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};
    
		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::process_transfer() $@".(caller())[0]."\r\n";
		}

		$self->rep( $nct, $ibexkey, $fl ) unless ( $self->{'db'}->Error());

	} else {
		$sql = "SELECT ibex, site, $parmlist FROM hst WHERE acctnum = ? AND site = ?";
		$sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];
		
		eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};		
		
		if ($@) {
			print STDERR __PACKAGE__."::process_transfer() $@".(caller())[0]."\r\n";
		}

		$old     = $results->[0];
		$ibexkey = $results->[0]->{ibex};

		if ($ibexkey) {
			my ( $nctflag, $nct, $fl ) = $self->rpt( $ibexkey );
			my $where = {
				field => 'acctnum',
				value => $self->{fields}->{'patient'}->{'acctnum'},
			};
			
			$self->_get_all_fields('hst', $where);
			$sqlfields = ();
			$sqlvalues	= ();
			($sqlfields,$sqlvalues) = $self->_bld_sql( "HST", $parmlist, $old, $nctflag, $sqlfields,$sqlvalues );
			
			$sql = 'UPDATE hst SET '.join(',', @{$sqlfields}).' WHERE ibex = ? AND site =? ';
			push(@{$sqlvalues},$ibexkey);
			push(@{$sqlvalues},$self->{msh_site});
			
			eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};		

			if ($@) {			
				$self->_print_SQL_error();
				print STDERR __PACKAGE__."::process_transfer() $@".(caller())[0]."\r\n";
			}
			$self->rep( $nct, $ibexkey, $fl ) unless ( $self->{'db'}->Error());

		} else {
			
		  $sqlfields = ['admitarea =?','admitroom =?'];
		  $sqlvalues = [
		    $self->{fields}->{'patient'}->{'admitarea'},
		    $self->{fields}->{'patient'}->{'admitroom'},
		    $self->{fields}->{'patient'}->{'acctnum'},
		    $self->{msh_site}
		  ];			  	
  
      my $sql = 'UPDATE adt SET '.join(',', @{$sqlfields}).' WHERE acctnum = ? AND site =? ';

      eval {$results  = $self->{'db'}->execute($sql,$sqlvalues);};				

		}

		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::process_transfer() $@".(caller())[0]."\r\n";
		}
	}
}

# process allergies for ADT/ORM/OMP, ...
sub process_algmedupdate { ## A60 O01, O09
	my ($self, $allergies_medications) = @_;
	my $results = [];

	my $ibexkey = $self->{'fields'}->{'patient'}->{'ibexkey'};
	my $pat_or_hst = $self->{'fields'}->{'patient'}->{'pat_or_hst'};

	if ( $ibexkey ) {
		$self->{trace}->{add}->( 'FOUND IN '.uc($pat_or_hst).': '.$ibexkey ) if $self->{trace}->{trace_on};
		$self->enter_allergies_medications($ibexkey, $allergies_medications) if (scalar(@{$allergies_medications}));

	} else {
		my $sql = 'SELECT acctnum FROM adt WHERE acctnum = ? AND site = ?';
		my $sqlvalues = [$self->{fields}->{'patient'}->{'acctnum'},$self->{msh_site}];
		eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};	

		if ($@) {
			print STDERR __PACKAGE__."::process_algupdate() $@".(caller())[0]."\r\n";
		}

		my $adtkey = $results->[0]->{acctnum};
		if ($adtkey) {
			$self->{trace}->{add}->('FOUND IN ADT: '.$ibexkey) if ($self->{trace}->{trace_on});
			$self->write_allergies_medications($allergies_medications) if (scalar(@{$allergies_medications}));
		}
	}
}


sub process_fields {
	my $self    = shift;
	my $results = [];

	# Gather the current ('pat') and historical ('hst') ibex info for the account number
	#
	# The 'ibexkey' value will be the visit associated with the account number
	#
	# if 'pat_or_hst' = 'pat', the patient is on the tracking board
	# if 'pat_or_hst' = 'hst', the patient has been removed from the ED
	# if 'pat_or_hst' is empty, the patient has not yet been triaged.
	#
	# The 'hstibexes' item contains all ibex values from 'hst' except the 'ibexkey'
	#
	$self->{'fields'}->{'patient'}->{'ibexkey'}    = '';
	$self->{'fields'}->{'patient'}->{'pat_or_hst'} = '';
	$self->{'fields'}->{'patient'}->{'hstibexes'}  = [];
	my $sql;
	for my $table ( 'pat', 'hst' ) {
		$sql = "SELECT ibex,medrec FROM $table WHERE acctnum = ? AND site = ? ORDER BY ibex DESC ";
		my $sqlvalues = [$self->{'fields'}->{'patient'}->{'acctnum'},$self->{msh_site}];
		eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};		
		
		if ($@) {
			print STDERR __PACKAGE__."::process_fields() $@".(caller())[0]."\r\n";
		}

		if ( my $ibex_number = $results->[0]->{ibex} ) {
			$self->{'fields'}->{'patient'}->{'ibexkey'} = $results->[0]->{ibex};
			$self->{'fields'}->{'patient'}->{'pat_or_hst'} = $_ if $ibex_number;
			last;
		}
	}

	if( $self->{'fields'}->{'patient'}->{'medrec'} ) {
		my @hstibexes;
		my $mrresults = [];
		
		$sql = 'SELECT ibex FROM hst WHERE medrec = ? AND site = ?';
		my $sqlvalues = [$self->{'fields'}->{'patient'}->{'medrec'},$self->{msh_site}];
		eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};		

		if ($@) {
			print STDERR __PACKAGE__."::process_fields() $@".(caller())[0]."\r\n";
		}

		for my $hash ( @{$mrresults} ) {
			push @hstibexes, $hash->{'ibex'};
		}
		$self->{'fields'}->{'patient'}->{'hstibexes'} = \@hstibexes;
	}
	## dob and phone processing ##
	
	my $max_date = ($self->{'fields'}->{'patient'}->{'pat_or_hst'} = FOUND_ON_TRACKINGBOARD)
              ? $self->{'fields'}->{'patient'}->{'ibexkey'} 
              : $self->{sysdate};
	my @dob_errors = 
	   IBEX::Age::check_dob( $self->{fields}->{'patient'}->{'dob'},{'max_date' => $max_date,'adt' => 1} );
	if ( @dob_errors ) {
		# PE_111 = Error:
		$self->{logger}->add_info($self->{message_id}, 'PE_111', join(' - ', @dob_errors) );
		$self->{fields}->{'patient'}->{'dob'} = ' ';
	}
	else 
	{
	  ($self->{fields}->{'patient'}->{'age'}, $self->{fields}->{'patient'}->{'ageunits'} ) =
	  IBEX::Age::dob( $self->{fields}->{'patient'}->{'dob'} );
	}

	if ( $self->{fields}->{'patient'}->{'homephone'} gt ' ' ) {
		$self->{fields}->{'patient'}->{'phone'} = $self->{fields}->{'patient'}->{'homephone'};
	} else {
		if ( $self->{fields}->{'patient'}->{'workphone'} gt ' ' ) {
			$self->{fields}->{'patient'}->{'phone'} = $self->{fields}->{'patient'}->{'workphone'};
		} else {
			$self->{fields}->{'patient'}->{'phone'} = '';
		  }
	  }

	## past medical history label processing ##

	if ($self->{fields}->{'patient'}->{'age'}) {
		if ((   $self->{fields}->{'patient'}->{'ageunits'} eq 'Y'
		     || $self->{fields}->{'patient'}->{'ageunits'} le ' ')
		     && $self->{fields}->{'patient'}->{'age'} > $self->{siteconf}->{pedage}) {
			$self->{fields}->{'patient'}->{'historytitle'} = $self->{options}->{'pmhlabel'}->{'val'};
		} elsif (  $self->{fields}->{'patient'}->{'ageunits'} eq 'M'
			|| $self->{fields}->{'patient'}->{'ageunits'} eq 'W'
			|| $self->{fields}->{'patient'}->{'ageunits'} eq 'D'
			|| $self->{fields}->{'patient'}->{'age'} <= $self->{siteconf}->{pedage}) {
				$self->{fields}->{'patient'}->{'historytitle'} = $self->{options}->{'pmhpedslabel'}->{'val'};
		}
	}

  ## PCP name / ADT DB field processing ##
  ## refdoc, admdoc, attdoc update
  ##
  foreach my $tp ( 'adm', 'ref', 'att' ) {	
    if ( $self->{ 'fields' }->{ 'patient' }->{ $tp . 'drlast' } =~ /\S/ 
      || $self->{ 'fields' }->{ 'patient' }->{ $tp . 'drfirst' } =~ /\S/ ) {
         $self->{ 'fields' }->{ 'patient' }->{ $tp . 'doc' } =
         $self->{ 'fields' }->{ 'patient' }->{ $tp . 'drlast' } . ', ' .
         $self->{ 'fields' }->{ 'patient' }->{ $tp . 'drfirst' };
    } 
    # set to a single double quote (")  if doc field is to be cleared 
    if ( $self->{ 'fields' }->{ 'patient' }->{ $tp . 'doc' } =~ m/^\"/ ) {
    	$self->{ 'fields' }->{ 'patient' }->{ $tp . 'doc' } = '"';
    }
    $self->{ 'fields' }->{ 'patient' }->{ $tp . 'id' } = $self->{ 'fields' }->{ 'patient' }->{ $tp . 'drid' };
  }

	$self->{fields}->{'patient'}->{'first'}   = $self->{fields}->{'patient'}->{'fname'};
	$self->{fields}->{'patient'}->{'last'}    = $self->{fields}->{'patient'}->{'lname'};
	$self->{fields}->{'patient'}->{'init'}    = $self->{fields}->{'patient'}->{'mname'};
	$self->{fields}->{'patient'}->{'msgid'}   = $self->{fields}->{'patient'}->{'acctnum'};
	$self->{fields}->{'patient'}->{'diag'}    = $self->{fields}->{'patient'}->{'complaint'};

	$self->{fields}->{'patient'}->{'site'}    = $self->{msh_site};
	$self->{fields}->{'patient'}->{'msgdate'} = $self->{systime};
	$self->{fields}->{'patient'}->{'age'}     = 0 if ($self->{fields}->{'patient'}->{'age'} !~ /\d/);

	## A04 time processing ##
	# 1-27929111 use an option to process A04time
  $self->{a04time} = $self->{systime};
  if ($self->{options}->{a04time}->{val} eq 'mapped') {
    if ( ((length($self->{fields}->{patient}->{regtime}) == 12) ||
         (length($self->{fields}->{patient}->{regtime}) == 14)) &&
      $self->{fields}->{patient}->{regtime} =~ m/\d+/ ) {
      $self->{a04time} = $self->{fields}->{patient}->{regtime};
    }
  }
	my ($year, $mon, $mday, $hours, $min, $sec ) = corelib::parse_time_info($self->{a04time});
	$year -= 1900;
	$mon--;
	$self->{fields}->{'patient'}->{'a04time'}    = 0;
	$self->{fields}->{'patient'}->{'a04time'}    = timelocal($sec, $min, $hours, $mday, $mon, $year);

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('PROCESS FIELDS HASH');
		for my $key (%{$self->{fields}->{'patient'}}) {
			if ( (defined $key ) && ( exists $self->{fields}->{patient}->{$key} ) ) {
				$self->{trace}->{add}->("\t".'KEY: $self->{fields}->{patient}->{'.$key.'}'."\t".'VALUE: '.$self->{fields}->{patient}->{$key});
			}
		}

		$self->{trace}->{write}->((caller(0))[1..3]);
	}
}

sub build_pasthistory {
	my $self = shift;
	my $pasthistory;

	foreach my $pasthist ( @{ $self->{fields}->{pasthistory} } ) {
   		$pasthistory .= ' '.$pasthist->{code}.' '.$pasthist->{type}.' '.$pasthist->{description}.' ';
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('PROCESS BUILD PASTHISTORY');
		foreach my $ph (@{ $self->{fields}->{pasthistory} }) {
			$self->{trace}->{add}->("\t".'CODE: '.$ph->{code}."\t".'TYPE: '.$ph->{type}."\t".'DESC: '.$ph->{description});
		}
		$self->{trace}->{add}->("\t".'PASTHISTORY: '.$pasthistory);
		$self->{trace}->{add}->("\t".'PASTHISTORY LENGTH: '.length($pasthistory));
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return $pasthistory;
}


# Method:  build_allergies_medications
# Purpose: Creates TPED::Drug::Allergy object
#          and TPED::Drug::Medication for each allergy
#          and medication segment.  This includes
#          populating all its properties.  
# Params:  0: Patient's IBEX
#          1: arrayref to mapped allergy segments
#          2: arrayref to mapped medication segments
# Returns: arrayref containg all objects
sub build_allergies_medications {
  my ($self, $allergies, $medications) = @_;
  
  # trace enabled
  my $trace_enabled = $self->{ trace }->{ trace_on };
  my $trace_add     = $self->{ trace }->{ add };
  
  # Get what type of drug database is installed
  my $drug_database = corelib::drug_db( $self->{ msh_site } );

  my @drugs = ();
  
  my $error_message = 'Unable to process allergy entry #%02d - %s';
  my $index = 0;
  
  foreach my $mapped_segment ( @{ $allergies } ) {
    $index++;
    
    ## Set TPED::Drug::Allergy object properties
    ##
    my $allergy = TPED::Drug::Allergy->new( drug_database => $drug_database );
    $allergy->comment( $mapped_segment->{ cmt } );
    $allergy->entered_drug_id( $mapped_segment->{ code } );
    $allergy->entered_name( $mapped_segment->{ name } );
    $allergy->entered_parent_id( $mapped_segment->{ parent_code } );
    $allergy->entered_parent_name( $mapped_segment->{ parent_name } );
    $allergy->parent_vendor( $mapped_segment->{ 'parent_type_code' } );
    $allergy->parent_vendor_oid( $self->_get_drug_code_oid( $allergy, $mapped_segment->{ 'parent_type_code' } ) );
    $allergy->reaction_name( $mapped_segment->{ reaction } );
    $allergy->severity( $mapped_segment->{ severity } );
    $allergy->source( $mapped_segment->{ source } );
    $allergy->status( $self->_get_alg_status_code( $mapped_segment->{action} ) );
    $allergy->vendor( $mapped_segment->{ 'cat_type' } );
    $allergy->vendor_oid( $self->_get_drug_code_oid( $allergy, $mapped_segment->{ 'cat_type' } ) );

    ## Populate object properties
    ##
    $allergy->populate_drug_columns();
    
    # trace (if enabled)
    if ( $trace_enabled  ) {
      $trace_add->(sprintf "-------- ALLERGY #%0d INFORMATION --------\n", $index );
      $trace_add->(sprintf "\$mapped_segment dump: \n%s", Dumper($mapped_segment));
      $trace_add->(sprintf "\$allergy dump: \n%s", Dumper($allergy)); 
    }
    
    # If allergy is valid, add to @allergies_medications
    # for later processing
    if ( $allergy->is_valid() ) {
	push @drugs, $allergy;
    } else { 
	$self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', sprintf ($error_message, $index, 'Not a valid allergy entry' ));
    }
    
  }

  ## build array of TPED::Drug::Medications objects
  ##
  $error_message = 'Unable to process medication entry #%02d - %s';
  $index = 0;
  
  foreach my $mapped_segment ( @ { $medications } ) {
    $index++;
    
    # Set the TPED::Drug::Medication oid property
    #
    my $medication = TPED::Drug::Medication->new( drug_database => $drug_database );
    $medication->unit( $mapped_segment->{ 'units' } );
    $medication->sched( $mapped_segment->{ 'schedule' } );
    $medication->entered_drug_id( $mapped_segment->{ 'code' } );
    $medication->entered_name( $mapped_segment->{ 'name' } );
    # The comment mapped field in libcore01 is reaction
    $medication->comment( $mapped_segment->{ 'reaction' } );
    $medication->dose( $mapped_segment->{ 'dose' } );
    $medication->dose_form_code( $mapped_segment->{ 'dose_form_code' } );
    $medication->route( $mapped_segment->{ 'route' } );
    $medication->taken( $mapped_segment->{ 'last_taken' } );
    $medication->status( $self->_get_med_status_code( $mapped_segment->{ 'action' } ) );
    $medication->vendor( $mapped_segment->{ 'type_code' } );
    $medication->vendor_oid( $self->_get_drug_code_oid( $medication, $mapped_segment->{ 'type_code' } ) );
 
    ## Populate object properties
    ##
    $medication->populate_drug_columns();
    
    # MEDISPAN set the alg_drug_id and/or form_id and/or ndc
    if ( $drug_database eq corelib::MEDISPAN_DB() ) {
       if ( $mapped_segment->{ 'alternate_type_code' } eq $self->get_option('medispandrugdescriptorid') ) {
         if ( $mapped_segment->{ 'alternate_code' } =~ /\S/ ) {
           $medication->ndc( $mapped_segment->{ 'alternate_code' } );
         }
       } elsif ( $mapped_segment->{ 'alternate_type_code' } eq $self->get_option('medispangenericprodid') ) {
           if ( $mapped_segment->{ 'alternate_code' } =~ /\S/ ) {
             $medication->form_id( $mapped_segment->{ 'alternate_code' } );
           }
       }

       # MEDISPAN DNID - write 
       $medication->name( $mapped_segment->{ 'name' } );
       $medication->med_name( $mapped_segment->{ 'name' } );
	 # NOTE: name value was written to entered_name above (just above the comment 'The comment mapped field in libcore01 is reaction')

       # MEDISPAN DDID - if alternate_name is non-blank, write it to the name field
       if ( $mapped_segment->{ 'alternate_name' } =~ /\S/ ) {
         $medication->name( $mapped_segment->{ 'alternate_name' } );
       }
    }     
    
    # trace (if enabled)
    if ( $trace_enabled  ) {
      $trace_add->(sprintf "-------- MEDICATION #%0d INFORMATION --------\n", $index );
      $trace_add->(sprintf "\$mapped_segment dump: \n%s", Dumper($mapped_segment));
      $trace_add->(sprintf "\$medication dump: \n%s", Dumper($medication)); 
    }
    
    # If medication is valid, add to @allergies_medications
    # for later processing
    if ( $medication->is_valid() ) {
	push @drugs, $medication;
    } else {
	$self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', sprintf ($error_message, $index, 'Not a valid medication entry' ));
    }
  }

  ## Write out entries to trace file
  ##
  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

  return \@drugs;
}

sub listoffields {
	my $self = shift;

	# 2 fields: HL7 field name - key, values are comma sperated
	#		Field 1 - title (if empty, dont print to chart),
	#           Field 2 - 'n' - numeric value
	# Notes:
	#
	# To process as a numeric field add 'n' as 2nd parm in value (See age)

	my $fldhash = {
		'acctnum'    => 'Patient Account Number,',
		'addr1'      => 'Address 1,',
		'addr2'      => 'Address 2,',
		'admdoc'     => 'Admitting Doctor,',
		'admdrfirst' => ',',
		'admdrid'    => ',',
		'admdrlast'  => 'Admitting Doctor,',
		'admid'      => ',',
		'admitarea'  => 'Inpatient Area,',
		'admitroom'  => 'Inpatient Room,',
		'admitcode'  => 'Admission Source,',
        'altvisitnum' => 'Alternate Visit Number',
		'age'	     => 'Age,n',
		'a04time'    => ',n',
		'ageunits'   => 'Ageunits,',
		'attdoc'     => 'Attending Doctor,',
		'attdrfirst' => ',',
		'attid'      => ',',
		'attdrlast'  => 'Attending Doctor,',
		'attdrid'    => ',',
		'city'       => 'City,',
		'complaint'  => 'Complaint,',
		'custom_insurance_id' => 'Custom Ins Id,',
		'county'     => ',',
		'diag'       => 'Diagnosis,',
		'dob'	     => 'DOB,',
		'ethnicity' => 'Ethnicity,',
		'first'      => ',',
		'fname'      => 'First Name,',
		'gender'     => 'Gender,',
		'gender_identity' => 'Gender Identity',
		'homephone'  => 'Homephone,',
		'init'       => ',',
		'language'   => 'Language,',
		'last'	     => ',',
		'lname'	     => 'Last Name,',
		'sexual_orientation' => 'Sexual Orientation',
		'suffix'	     => 'Suffix,',
		'marital'    => ',',
		'medrec'     => 'Medical Record Number,',
		'mname'      => 'Middle Name,',
		'msgdate'    => ',',
		'paycode'    => 'Paycode,',
		'person'     => 'Person ID,',
		'phone'      => 'Phone number,',
		'races_new'       => 'Race,',
		'religion'   => 'Religion,',
		'refdoc'     => 'Referring Doctor,',
		'refdrfirst' => ',',
		'refdrid'    => ',',
		'refdrlast'  => 'Referring Doctor,',
		'refid'      => ',',
		'site'       => ',n',
		'state'      => 'State,',
		'ssn'=> 'SSN,',
		'ttranscode' => 'Triage Transport,',
		'unit'       => 'Visit number,',
		'withdraw'   => 'Patient withdrawn consent to release information,',
		'workphone'  => 'Workphone,',
		'zip'        => 'Zip code,'
	};

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	## return hash ref
	##
	return $fldhash;

}

sub idxconfig {
	my $self = shift;

	## information needed to read from the idx list site/code level,key
	##
	my $idxlkup = {
		gender    => 'site|G',
		paycode   => 'paycs|F',
		language  => 'langcs|L',
		race      => 'racecs|R',
		ttrans    => 'ttranscs|6',
		admitcode => 'admitcs|A',
		ethnicity => 'ethnicitycs|EC',
	};

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

    return $idxlkup;
}

sub billing_logs {
	my $self = shift;
	if ( $self->{options}->{'billadt'}->{'val'} eq 'Y' ) {
	## Get site id flags and file format for billing ADT files ##
		my (%bilopts,%bilsites);
		my $configpath = $self->{root} . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'ip.xml';
		$self->{trace}->{add}->('VAR CONFIGPATH: '.$configpath) if ($self->{trace}->{trace_on});
		my $config = XMLin(
			$configpath,
			KeyAttr       => { 'face' => 'name', 'set' => 'name' },
			ForceArray    => ['face'],
			SuppressEmpty => ''
		);

		my $xmlbilopts = $config->{options}->{ibexbil}->{set};
		foreach my $opt ( sort keys %{$xmlbilopts} ) {
			$bilopts{$opt}  = $xmlbilopts->{$opt}->{val};
			$bilsites{$opt} = $xmlbilopts->{$opt}->{'val'} if $opt !~ /\D/;
		}
		$bilopts{'filedir'} =~ s/\$\$ROOT\$\$/$self->{'root'}/g;
		$bilopts{'filedirbk'} =~ s/\$\$ROOT\$\$/$self->{'root'}/g;

		if ( $self->{options}->{'billmsgs'}->{'val'} =~ /:$self->{fields}->{'event'}->{'type'}:/ ) {
			my $outfle = $bilopts{'sitefile'};
			$outfle    =~ s/\$\$SITEID\$\$/$bilsites{$self->{msh_site}}/g;
			$outfle    =~ s/\$\$LOGDATE\$\$/$self->{sysdate}/g;
			$outfle   .= 'ADT.HL7';
			$self->{trace}->{add}->('VAR outfle: '.$outfle) if ($self->{trace}->{trace_on});
			if ( $bilopts{'adtbillcpy'} eq 'N' ) {
				my $bilfile = $bilopts{'filedir'} . '\\' . $outfle;
				unless ( open( BF, ">>$bilfile" ) ) {
					$self->{logger}->add_info($self->{message_id}, 'PE_11', $bilfile );
					$self->{trace}->{add}->('PIE_ERROR_CANNOT_OPEN_FILE: '.$bilfile ) if ($self->{trace}->{trace_on});
				}

				foreach (@{$self->{lns}}) {
					print BF $_, "\n";
				}

				close(BF);
			}

			if ( $bilopts{'copy'} eq 'Y' ) {
				my $bilfilebk = $bilopts{'filedirbk'} . '\\' . $outfle;
				unless ( open( BF1, ">>$bilfilebk" ) ) {
					$self->{logger}->add_info($self->{message_id}, 'PE_11', $bilfilebk );
					$self->{trace}->{add}->('PIE_ERROR_CANNOT_OPEN_FILE: '.$bilfilebk ) if ($self->{trace}->{trace_on});
				}
				foreach my $ln (@{$self->{lns}}) {
					print BF1 "$ln\n" ;
				}

				close(BF1);
			}
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

## wri_adr() 
## Purpose: Posts address information to the 'adr' table
##
## Parameters: 
##  0: object
##
## Returns: 
##  0: none
##
sub wri_adr {
	my $self    = shift;
	return if ($self->{fields}->{'patient'}->{'medrec'} !~ /\S/);
	my $results = [];

	$self->{fields}->{'patient'}->{'h_phone'} = $self->{fields}->{'patient'}->{'homephone'};
	$self->{fields}->{'patient'}->{'w_phone'} = $self->{fields}->{'patient'}->{'workphone'};
	$self->{fields}->{'patient'}->{'datechg'} = $self->{systime};
	my @addr = (
		'addr1',   'addr2',  'city',
		'state', 'zip', 'county',
		'h_phone', 'w_phone', 'datechg'
	);
					
	my $sql; 
	my $sqlvalues = ();
	$sql = 'SELECT medrec FROM adr WHERE site = ? AND medrec = ? ';
	$sqlvalues = [$self->{msh_site},$self->{fields}->{'patient'}->{'medrec'}];
	
	eval {$results  = $self->{'db'}->select_rows( $sql,$sqlvalues );};

	if ($@) {
		print STDERR __PACKAGE__."::wri_adr() $@".(caller())[0]."\r\n";
	}

	my @sqlfields;
	$sqlvalues  = ();	
  
	if ( $results->[0]->{medrec} =~ /\S/ ) {
		foreach my $fd (@addr) {
		  $self->{fields}->{'patient'}->{$fd} =~ s/^\s+|\s+$//;
		  if (length($self->{fields}->{'patient'}->{$fd})) {
			  push (@sqlfields,"$fd = ?");
			  if ($self->{fields}->{'patient'}->{$fd}=~ /^\"+$/) {
			  	push( @{$sqlvalues}, '' );	 
			  } else {
	    	  push (@{$sqlvalues}, $self->space_val( $self->{fields}->{'patient'}->{$fd}));
	      }
		  }
	  }
	  push (@{$sqlvalues}, $self->{msh_site});
	  push (@{$sqlvalues}, $results->[0]->{medrec});

		$sql = 'UPDATE adr SET '. join(',',@sqlfields) .' WHERE site = ? and medrec = ?';
		
		eval {$results  = $self->{'db'}->execute( $sql,$sqlvalues);};
		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::wri_adr() $@".(caller())[0]."\r\n";
		}
	} else {
		$sql = 'INSERT INTO adr (site, medrec,' . join( ',', @addr ) . ') VALUES (?,?';
		foreach my $fd (@addr) {
			$sql .= ",?" ;
		}
		$sql .= ")";
		
		push (@{$sqlvalues}, $self->{msh_site});
		push (@{$sqlvalues}, $self->{fields}->{'patient'}->{'medrec'});
		foreach my $fd (@addr) {
		  $self->{fields}->{'patient'}->{$fd} =~ s/^\s+|\s+$//;
		  push (@{$sqlvalues}, $self->space_val( $self->{fields}->{'patient'}->{$fd}));
	  }	

		eval {$results  = $self->{'db'}->execute( $sql, $sqlvalues );};
		if ($@) {
			$self->_print_SQL_error();				
			print STDERR __PACKAGE__."::wri_adr() $@".(caller())[0]."\r\n";
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

# Method:  write_allergies_medications ()
# Purpose: Write allergies to the link/alg file for processing with triage
#
# Params:  0: object
#          1: hashref of allergies and medications
# Returns: none
sub write_allergies_medications {
	my ($self, $allergies_medications) = @_;

  my $alg_file;
	my $alg_dir = $self->{ 'root' } . 'link' . $IBEX::DIR . 'alg';

  ## If this is a update and the old naming convention exists then use old file naming convention
  ##
	if ( $self->{ 'options' }->{ 'updatemsgs' }->{ 'val' } =~ /:$self->{ 'fields' }->{ 'event' }->{ 'type' }:/ ) {
    my $no_us_file = $alg_dir . $IBEX::DIR . $self->{ 'msh_site' } . $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' } . '.txt';
    if ( -e $no_us_file ) {
      $alg_file = $no_us_file;
    }
  }

  ## If the file path is already set skip otherwise assign new naming convention with underscore
  ##
  unless( -e $alg_file ) {
    $alg_file = $alg_dir . $IBEX::DIR . $self->{ 'msh_site' } . '_' . $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' } . '.txt';
  } 

	$self->{trace}->{add}->( 'ALLERGY FILE: ' . $alg_file ) if ($self->{trace}->{trace_on});

	## get previously loaded allergies if any
  ##
	my @order;
	my %records;
	if( open( my $file, $alg_file ) ) {
	  while (<$file>) {
	    chomp();
            my @values = split( quotemeta TPED::Drug::ALGMED_FIELD_SEPARATOR, $_ );
            my $drug =
             $values[0] eq IBEX::AlgMed::ALLERGIES
             ? TPED::Drug::Allergy->new()
             : TPED::Drug::Medication->new();
	          $drug->parse_algmed_file(@values);
            $records{ $drug->algmed_file_key() } = $drug->algmed_file();
            push @order, $drug->algmed_file_key();
          }
	}
	

	## load new allergies
  ##
	foreach my $drug (@{$allergies_medications}) {
		if (! exists $records{ $drug->algmed_file_key() } ) {
			push @order, $drug->algmed_file_key();	
		}
		$records{ $drug->algmed_file_key() } = $drug->algmed_file();
	}

	if (@order) {
		if ( open ( my $file, ">$alg_file" ) ) {
			if ($self->{trace}->{trace_on}) {
				$self->{'trace'}->{'add'}->( "WRITE TO ALG FILE: \n\t".Dumper(%records));
			}
			foreach my $key (@order) {
				printf $file "%s\n", $records{$key};
			}
		}
	}
		
	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}

# Method:  _call_activate_inactivate_alg_med
# Purpose: Changes status for patient's existing
#          allergy/medication entry using
#          IBEX::AlgMed::activate_inactivate_alg_med
# Params:  0: Patient's IBEX
#          1: TPED::Drug::Allergy/TPED::Drug::Medication
#          2: num (allergies id in alg_med)
# Returns: none
sub _call_activate_inactivate_alg_med {
  my ( $self, $ibex, $drug, $num ) = @_;

  my $arguments = $drug->lookup_hash();
  $arguments->{ 'db' }         = $self->{ 'ibexdb' };
  $arguments->{ 'ibex' }       = $ibex;
  $arguments->{ 'site' }       = $self->{ 'msh_site' };
  $arguments->{ 'num' }        = $num;
  $arguments->{ 'user' }       = $self->{ 'user' };
  $arguments->{ 'new_status' } = $drug->status();
  
  # trace
  if ( $self->{ trace }->{ trace_on } ) {
    my $message = sprintf( "Updating status for %s(%s num:%s) for patient %s to %s.\r\n",
        $drug->type eq IBEX::AlgMed::ALLERGIES
        ? 'allergy'
        : 'current medication',
        $drug->name, $num, $ibex, $arguments->{ 'new_status' } );
    
    # Only send the ref for $arguments->{ 'db' }
    my $trace_arguments = $arguments;
    $trace_arguments->{ 'db '} = ref( $arguments->{ 'db' } ); 
    $message .= "---- Dump of hash sent to IBEX::AlgMed::activate_inactivate_alg_med ----\r\n";
    $message .= Dumper( $trace_arguments );
    $message .= "---- END Dump of hash sent to IBEX::AlgMed::activate_inactivate_alg_med ----\r\n";
    $self->{ trace }->{ add }->($message);
    $self->{ trace }->{ write }->( ( caller(0) )[ 1 .. 3 ] );
  }

  # Clear any previous errors in AlgMed
  IBEX::AlgMed::clear_errors();

  unless ( IBEX::AlgMed::activate_inactivate_alg_med($arguments) ) {
    my @errors = IBEX::AlgMed::get_errors();
    if (@errors) {

      # Message sent to PulseCheck
      my $message = sprintf( "Updating status for %s(%s num:%s) for patient %s to %s. ",
        $drug->type eq IBEX::AlgMed::ALLERGIES
        ? 'allergy'
        : 'current medication',
        $drug->name, $num, $ibex, $arguments->{ 'new_status' } );

      # Message sent to standard error
      my $stderr_message =
          sprintf( "%s - %s\r\n", ( caller(0) )[3], $message );
      
      $arguments->{ 'db '} = ref( $arguments->{ 'db' } ); 
      $stderr_message .= "---- Dump of hash sent to IBEX::AlgMed::activate_inactivate_alg_med ----\r\n";
      $stderr_message .= Dumper( $arguments );
      $stderr_message .= "---- END Dump of hash sent to IBEX::AlgMed::activate_inactivate_alg_med ----\r\n";

      # Process Errors
      foreach my $error (@errors) {
        $stderr_message .= sprintf "TYPE: %s\r\n", $error->{ 'type' };
        if ( exists $error->{ 'type' } && length( $error->{ 'error' } ) ) {
          if (exists ALGMED_ERROR_MESSAGES()->{ $error->{ 'type' } } ) {
            $message .= ALGMED_ERROR_MESSAGES()->{ $error->{ 'type' } } . ' ';
          } else {
            $message .= $error->{ 'error' } . ' ';
          }
          $stderr_message .= sprintf "ERROR: %s\r\n", $error->{ 'error' };
        }
        $stderr_message .= sprintf "SQL: %s\r\n", $error->{ 'sql' };
        $stderr_message .= sprintf "PARAMS: %s\r\n",
            join( ',', @{ $error->{ 'params' } } );
      }

      # Log messages
      $self->{ 'logger' }
          ->add_info( $self->{ 'message_id' }, 'PE_111', $message );
      print STDERR $stderr_message;

    }
  }
}

# Method:  _call_edit_alg_med
# Purpose: Updates existing allegery/medication entry
#          for a patient using the IBEX::AlgMed::edit_alg_med
# Params:  0: Patient's IBEX
#          1: TPED::Drug::Allergy/TPED::Drug::Medication
# Returns: none
sub _call_edit_alg_med {
  my ( $self, $ibex, $drug ) = @_;

  # Create parameters
  my @parameters = (
    $drug->type, $ibex,
    $self->{ 'msh_site' },
    $self->{ 'user' },
    $drug->algmed_hash(), undef, $self->{ 'ibexdb' }
  );
  
  # trace
  if ( $self->{ trace }->{ trace_on } ) {
    my $message = sprintf(
        "Updating %s(%s) for patient %s.\r\n",
        $drug->type eq IBEX::AlgMed::ALLERGIES
        ? 'allergy'
        : 'current medication',
        $drug->name, $ibex
    );
    
    # Only send the ref for last parameter 
    # should be IBEX::DB
    my @trace_parameters = @parameters;
    $trace_parameters[ @trace_parameters - 1 ] = ref($trace_parameters[ @trace_parameters - 1 ]);
    $message .= "---- Dump of array sent to IBEX::AlgMed::edit_alg_med ----\r\n";
    $message .= Dumper( \@trace_parameters );
    $message .= "---- END Dump of array sent to IBEX::AlgMed::edit_alg_med ----\r\n";
    $self->{ trace }->{ add }->($message);
    $self->{ trace }->{ write }->( ( caller(0) )[ 1 .. 3 ] );
  }

  # Clear any previous errors in AlgMed
  IBEX::AlgMed::clear_errors();

  # Edit Allergy/Medication
  unless ( IBEX::AlgMed::edit_alg_med(@parameters) ) {
    my @errors = IBEX::AlgMed::get_errors();
    if (@errors) {

      # Message sent to PulseCheck
      my $message = sprintf(
        "Unable to update %s(%s) for patient %s. ",
        $drug->type eq IBEX::AlgMed::ALLERGIES
        ? 'allergy'
        : 'current medication',
        $drug->name, $ibex
      );

      # Message sent to standard error.  Always log to
      # standard error unless error is a duplicate entry
      my $log_to_stderr = TRUE();
      my $stderr_message =
          sprintf( "%s - %s\r\n", ( caller(0) )[3], $message );
      $stderr_message .=
          "---- Dump of array sent to IBEX::AlgMed::edit_alg_med ----\r\n";
      $parameters[ @parameters - 1 ] = ref($parameters[ @parameters - 1 ]);
      $stderr_message .=
          "---- END Dump of array sent to IBEX::AlgMed::edit_alg_med ----\r\n";
      $stderr_message .= Dumper( @parameters );

      # Process Errors
      my $error_code = 'PE_111';
      foreach my $error (@errors) {

        # Do not log standard error message if entry is a duplicate
        if ( $error->{ 'type' } eq IBEX::AlgMed::DUPLICATE_ALGMED_EXISTS() ) {
          $message .= 'This is a duplicate entry.';
          $log_to_stderr = FALSE();
	  $error_code = 'PM_60';
          last;
        }

        $stderr_message .= sprintf "TYPE: %s\r\n", $error->{ 'type' };
        if ( exists $error->{ 'type' } && length( $error->{ 'error' } ) ) {
          if (exists ALGMED_ERROR_MESSAGES()->{ $error->{ 'type' } } ) {
            $message .= ALGMED_ERROR_MESSAGES()->{ $error->{ 'type' } } . ' ';
          } else {
            $message .= $error->{ 'error' } . ' ';
          }
          $stderr_message .= sprintf "ERROR: %s\r\n", $error->{ 'error' };
        }
        $stderr_message .= sprintf "SQL: %s\r\n", $error->{ 'sql' };
        $stderr_message .= sprintf "PARAMS: %s\r\n",
            join( ',', @{ $error->{ 'params' } } );

      }

      # Log messages
      $self->{ 'logger' }
          ->add_info( $self->{ 'message_id' }, $error_code, $message );
      if ($log_to_stderr) {
        print STDERR $stderr_message;
      }

    }
  }
}

# Method:  _update_algmed_status
# Purpose: Walks through existing matching allergies/medications
#          and updates the status if needed.  If new status is 
#          INACTIVE, all existing entries will be updated to 
#          INACTIVE.  If new status is ACTIVE, only the most 
#          recent entry will be made active if NO existing
#          entries are ACTIVE
# Params:  0: Patient's IBEX
#          1: TPED::Drug::Allergy/TPED::Drug::Medication
#          2: arrayref of existing allergies/medications
# Returns: none
sub _update_algmed_status {
  my ( $self, $ibex, $drug, $existing ) = @_;

  # If new status is INACTIVE and multiple
  # entries exist, make all enties INACTIVE
  if ( $drug->status eq INACTIVE ) {
    foreach my $entry ( @{ $existing } ) {

      # Update status
      if ( $entry->{ 'status' } ne INACTIVE ) {
        $self->_call_activate_inactivate_alg_med( $ibex, $drug, $entry->{ 'num' } );
      }

    }
  }
  elsif ( $drug->status eq ACTIVE ) {

    # Check existing enties for existing
    # ACTIVE entry
    my $active = FALSE();
    foreach my $entry ( @{ $existing } ) {
      if ( $entry->{ 'status' } eq ACTIVE ) {
        $active = TRUE();
        last;
      }
    }

    # If no existing entries are ACTIVE, make
    # most recent entry active
    if ( $active == FALSE() ) {
      my $last = pop @{ $existing };
      $self->_call_activate_inactivate_alg_med( $ibex, $drug, $last->{ 'num' } );
    }
  }

}

# Method:  _call_enter_alg_info
# Purpose: Enters a new allegery/medication for a patient
#          using the IBEX::AlgMed::enter_alg_info
# Params:  0: Patient's IBEX
#          1: TPED::Drug::Allergy/TPED::Drug::Medication
# Returns: none
sub _call_enter_alg_info {
  my ( $self, $ibex, $drug ) = @_;

  # Create parameters
  my @parameters = (
    $drug->type, $ibex,
    $self->{ 'msh_site' },
    $self->{ 'user' },
    $drug->algmed_hash(), undef, $self->{ 'ibexdb' }
  );
  
  # trace
  if ( $self->{ trace }->{ trace_on } ) {
    my $message = sprintf(
        "Entering %s(%s) for patient %s.\r\n",
        $drug->type eq IBEX::AlgMed::ALLERGIES
        ? 'allergy'
        : 'current medication',
        $drug->name, $ibex
    );
    
    # Only send the ref for last parameter 
    # should be IBEX::DB
    my @trace_parameters = @parameters;
    $trace_parameters[ @trace_parameters - 1 ] = ref($trace_parameters[ @trace_parameters - 1 ]);
    $message .= "---- Dump of array sent to IBEX::AlgMed::enter_alg_info ----\r\n";
    $message .= Dumper( \@trace_parameters );
    $message .= "---- END Dump of array sent to IBEX::AlgMed::enter_alg_info ----\r\n";
    $self->{ trace }->{ add }($message);
    $self->{ trace }->{ write }->( ( caller(0) )[ 1 .. 3 ] );
  }

  # Clear any previous errors in AlgMed
  IBEX::AlgMed::clear_errors();

  my $status = "";
  # change to eval() only report failure of med/allergy that failed
  eval { $status = IBEX::AlgMed::enter_alg_info(@parameters); };

  unless ( $status ) {
    my @errors = IBEX::AlgMed::get_errors();
    if ( @errors || $@ ) {

      # Message sent to PulseCheck
      my $message = sprintf(
        "Unable to enter %s (%s) for patient %s. ",
        $drug->type eq IBEX::AlgMed::ALLERGIES
        ? 'allergy'
        : 'current medication',
        $drug->name, $ibex
      );

      # Message sent to standard error.  Always log to
      # standard error unless error is a duplicate entry
      my $log_to_stderr = TRUE();
      my $stderr_message =
          sprintf( "%s - %s\r\n", ( caller(0) )[3], $message );
      $stderr_message .=
          "---- Dump of array sent to IBEX::AlgMed::enter_alg_info ----\r\n";
      $parameters[ @parameters - 1 ] = ref($parameters[ @parameters - 1 ]);
      $stderr_message .=
          "---- END Dump of array sent to IBEX::AlgMed::enter_alg_info ----\r\n";
      $stderr_message .= Dumper( @parameters );
      $stderr_message .= $@;

      # Process Errors
      my $error_code = 'PE_111';
      foreach my $error (@errors) {

        # Do not log standard error message if entry is a duplicate
        if ( $error->{ 'type' } eq IBEX::AlgMed::DUPLICATE_ALGMED_EXISTS() ) {
          $message .= 'This is a duplicate entry.';
          $log_to_stderr = FALSE();
	  $error_code = 'PM_60';
          last;
        }

        $stderr_message .= sprintf "TYPE: %s\r\n", $error->{ 'type' };
        if ( exists $error->{ 'type' } && length( $error->{ 'error' } ) ) {
          if (exists ALGMED_ERROR_MESSAGES()->{ $error->{ 'type' } } ) {
            $message .= ALGMED_ERROR_MESSAGES()->{ $error->{ 'type' } } . ' ';
          } else {
            $message .= $error->{ 'error' } . ' ';
          }
          $stderr_message .= sprintf "ERROR: %s\r\n", $error->{ 'error' };
        }
        $stderr_message .= sprintf "SQL: %s\r\n", $error->{ 'sql' };
        $stderr_message .= sprintf "PARAMS: %s\r\n",
            join( ',', @{ $error->{ 'params' } } );

      }

      # Log messages
      $self->{ 'logger' }
          ->add_info( $self->{ 'message_id' }, $error_code, $message );
      if ( $log_to_stderr) {
        print STDERR $stderr_message;
      }
    }
  }
}

sub enter_allergies_medications {
  my ( $self, $ibex, $drugs ) = @_;

  # Update/Inactivate Allergy By Matching ( ftallergyupdate )
  my $ft_match_description = $self->get_option_yes_no('ftallergyupdate');
  
  foreach my $drug ( @{ $drugs } ) {

    # Create hash to pass to IBEX::AlgMed::alg_lookup
    my $lookup_hash = $drug->lookup_hash();
    $lookup_hash->{ 'db' }   = $self->{ 'ibexdb' };
    $lookup_hash->{ 'ibex' } = $ibex;
    $lookup_hash->{ 'site' } = $self->{ 'msh_site' };

    # Find matching allergy/medication entries for current patient
    my @existing_entries = IBEX::AlgMed::alg_lookup($lookup_hash);
    
    # trace
    if ( $self->{ trace }->{ trace_on } ) {
        my $message = sprintf( "Processing %s(%s) for patient %s.\r\n", $drug->type eq IBEX::AlgMed::ALLERGIES ? 'allergy' : 'current medication', $drug->name, $ibex );
        
	# Cannot send $lookup_hash because alg_lookup
	# adds additional values to the variable after it is has been called.
	my $trace_arguments = $drug->lookup_hash();
	$trace_arguments->{ 'ibex' } = $ibex;
	$trace_arguments->{ 'site' } = $self->{ 'msh_site' };
	$message .= "---- Dump of hash sent to IBEX::AlgMed::alg_lookup ----\r\n";
	$message .= Dumper( $trace_arguments );
	$message .= "---- END Dump of hash sent to IBEX::AlgMed::alg_lookup ----\r\n";
	
	if ( @existing_entries ) {
		my @nums;
		foreach my $entry (@existing_entries) {
			push @nums, $entry->{num};
		}
		$message .= sprintf ("Found %d existing entries: %s\r\n", scalar(@existing_entries), join(',', @nums  ) );
	} else {
	  $message .= "No existing entries found.\r\n"
	}
        $self->{ trace }->{ add }( $message );
	$self->{trace}->{write}->((caller(0))[1..3]);
      }

    # Update status
    if (@existing_entries) {
	
      # If the allergy/medication is free text and
      # the ubption 'ftallergyupdate' is set to 'N',
      # do not update the status or edit any existing entry
      if ( $drug->is_freetext() && $ft_match_description == FALSE() ) {

        # Add warning message to notify user that the
        # allergy/medication was not made INACTIVE
        if ( $drug->status() eq INACTIVE() ) {
          my $message = "Unable change status of freetext allery '%s' to INACTIVE because ";
          $message .= " interface option 'ftallergyupdate' is set to NO.";
          $self->{ 'logger' }->add_info(
            $self->{ 'message_id' }, 'PM_60',
            sprintf $message, $drug->name
          );
        }

      }
      else {

        # Update status of existing entries
        $self->_update_algmed_status( $ibex, $drug, \@existing_entries );

        # Update existing allergy information (ACTIVE only)
        if ( $drug->status() eq ACTIVE() ) {
          $self->_call_edit_alg_med( $ibex, $drug );
        }

      }
    }

    # Create new allergy/medication entry if status is ACTIVE and
    # no existing entries exist OR status is ACTIVE and new
    # allergy/medication is a free text entry and the option
    # 'ftallergyupdate' is set to 'N'
    if (
      ( $drug->status() eq ACTIVE() && @existing_entries == 0 )
      || ( $drug->status() eq ACTIVE()
        && $drug->is_freetext()
        && $ft_match_description == FALSE() )
        )
    {
      $self->_call_enter_alg_info( $ibex, $drug );
    }
  }
}

sub addhistory {
	my $self = shift;
	my $ibex = shift;
	my $historytitle = shift;
	my $pasthistory  = shift;
	require 'lib39.ibx';
	ibex_stub::post_to_chart($ibex, 3, $historytitle, $pasthistory, 'Y',1);
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('ADDHISTORY VAR IBEX: '.$ibex .' VAR TITLE: '.$historytitle.' VAR PASTHIST: '.$pasthistory);
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

}

sub rpt {
	my $self    = shift;
	my $ibex    = shift;
	my $nctflag = 'N';
	my $emr = IBEX::EMR->new($self->{'msh_site'}, $ibex);

	my $fl =
		$self->{root} . 'house'
		. $IBEX::DIR
		. substr( $ibex, 0, 4 )
		. $IBEX::DIR
		. substr( $ibex, 4, 2 )
		. $IBEX::DIR
		. $ibex . '.txt';

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('VAR $nctflag: '.$nctflag,'VAR $ibex: '.$ibex,'VAR $fl: '.$fl);
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	$nctflag = 'Y' if ($emr);

	return ( $nctflag, $emr, $fl );
}


## str() 
## Purpose: build the SQL for DB updates and update new_patient_info
## Parameters: 
##  0: object
##  1: newval - the new value from the HL7 message
##     a. code|icon - used with ord## code misc fld that may have a pipe delimited value
##     b. code - values that are not ord##
##	2: oldfld - the current value in the DB
##	3: dbfld - the name of the DB field being processed
##     a. type|name - used when a field requires a numeric value (type = n)
##     b. name - used when a field requires a alphanumeric value
##	4: title - title used in the chart entry
##     a.  name|old chart label|new chart label - used with value that uses a codeset
##     b.  name - used when field does not use a codeset
##	5: nctflag - flag to indicate adding to the chart
##	6: sqlFields - Arrayref of SQL fields
##	7: sqlValues - Arrayref of SQL values
## Returns:  
##  0: Arrayref of SQL fields
##  1: Arrayref of SQL values
sub str {
	my ( $self, $newval, $oldfld, $dbfld, $title, $nctflag, $sqlfields,$sqlvalues) = @_;
	## in case the field is a part of codeset, descriptions (from idx codeset hash)
	## are passed to write to chart ##
  my ( $chartname, $chartold, $chartnew );
	if ( $title =~ /\|/ ) {
		( $chartname, $chartold, $chartnew ) = split( /\|/, $title );
	} else {
		$chartname = $title;
		$chartold = $oldfld;
		$chartnew = $newval;
	}

	#### if separated by pipe, first fld is DB column type (n for int columns) #####
	my ($type,$dbname);
	if ( $dbfld =~ /\|/ ) {
		( $type, $dbname ) = split( /\|/, $dbfld );
	} else {
		$type = '';
		$dbname = $dbfld;
	}

	#### if separated by pipe, first fld is new value, the rest needed to see #####
	#### if we need to replace new val with old one or not ########################
	my $newfld;
	if ( $newval =~ /\|/ ) {
		my @flds = split( /\|/, $newval );
		$newfld = $flds[0];
	} else {
		$newfld = $newval;
	}
	
	## Set newfld to oldfld if newfld is not defined
	## or has zero length.  If newfld has double quote("),
	## update to empty string.
	if (defined $newfld && length($newfld)) {
	  $newfld = ($newfld =~ /^\"+$/  ? '' : $newfld);
	} else {
	  $newfld = $oldfld;
	}
	
	$oldfld =~ s/\s+/ /g;
	$newfld =~ s/\s+/ /g;
	
	push (@{$sqlfields},"$dbname = ?");
	push (@{$sqlvalues},(defined($newfld) ? $newfld : ''));

	if ( $oldfld ne $newfld && $chartname gt '' ) {

		$self->{new_patient_info}{$dbname} = $newfld;
	}

	return ( $sqlfields,$sqlvalues );
}

sub rep {
	my $self = shift;
	my ( $nct, $ibex, $fl ) = @_;

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('VAR $nct: '.$nct);
		$self->{trace}->{add}->( "OLD_PATIENT_INFO: ".Dumper($self->{old_patient_info})."\tNEW_PATIENT_INFO: ".Dumper($self->{new_patient_info}) );
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	if ( $nct ) {
		my $ackdate = corelib::timestamp();
    if ($self->{trace}->{trace_on}) {
		  $self->{trace}->{add}->('PROCESS IBEX::LIB06::on_data_change');
		  $self->{trace}->{write}->((caller(0))[1..3]);
	  }		
		eval {
		   IBEX::LIB06::on_data_change( $self->{old_patient_info}, $self->{new_patient_info},
          0,'' ,"$self->{fields}->{'event'}->{'type'} $self->{fields}->{'message'}->{'controlid'}" );
     };

     if ($@) {
		    print STDERR __PACKAGE__."::_rep() $@".(caller())[0]."\r\n";
		    if ($self->{trace}->{trace_on}) {
		       $self->{trace}->{add}->('IBEX::LIB06::on_data_change: ERROR ' . "$@");
		       $self->{trace}->{write}->((caller(0))[1..3]);
	      }
	   } else {
	   	 if ($self->{trace}->{trace_on}) {
		     $self->{trace}->{add}->('IBEX::LIB06::on_data_change successful');
		     $self->{trace}->{write}->((caller(0))[1..3]);
	     }		
	   }
	 
 	} else {
		#2.0 code removed
		return;
	}
}

sub ins {
	my $self = shift;
  
	if ( $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' } gt ' ' ) {
		my $file_dir   =  $self->{ 'root' }. 'link' . $IBEX::DIR . 'ins' . $IBEX::DIR;
		my $us_file    = $file_dir . $self->{ 'msh_site' } . '_' . $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' } . '.txt'; 
		my $no_us_file = $file_dir . $self->{ 'msh_site' } . $self->{ 'fields' }->{ 'patient' }->{ 'acctnum' } . '.txt'; 

                ## Which file name type to use
                ## if the old naming convention does exist then use it otherwise use the new naming with underscore
                ## 
                my $ins_file = -e $no_us_file ? $no_us_file : $us_file;

		$self->{trace}->{add}->( 'VAR INS FILE: ' . $ins_file ) if ($self->{trace}->{trace_on});
		open( INS, ">$ins_file" ) || $self->{logger}->add_info($self->{message_id},'PE_12');

		$self->{trace}->{add}->('PIE_ERROR_CANNOT_OPEN_INS_FILE') if ($self->{trace}->{trace_on} && ! -e "$ins_file");
		for my $ln (@{$self->{lns}}) {
			if ( $self->{'delimiters'}->{'field'} ne '|' ) {
				$ln =~ s/$self->{'delimiters'}->{'field'}/\|/g;
				$ln =~ s/$self->{'delimiters'}->{'component'}/\^/g;
			}

			print INS $ln, "\n";
		}

		close(INS);
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
}


## _bld_sql()
## Purpose: build the SQL parameters
## 
## Parms: 
##    0: object
##    1: Table type - Pat or Hst
##    2: Parameterlist to process
##    3: Current DB field value 
##    4: Location of the patient chart
##    5: arrayref for sql fields 
##    6: arrayref for sql values 
## 
## Returns:
##    0: arrayref for sql fields 
##    1: arrayref for sql values 
##
sub _bld_sql {
	my $self = shift;
	my ( $type, $parmlist, $old, $nctflag, $sqlfields, $sqlvalues ) = @_;

	## load new val(s)(from adt),
	## 	old val from DB, column name from DB,
	## 	title(if empty, dont print to chart),
	## 	chart line, dont update if new value empty(Y/N),
	## 	new charts flag(Y/N), sql statement line
	##

	## load idx and field lists
	##
	my $idxlkup = $self->idxconfig();

	foreach my $fld (sort split( /,/, $parmlist )) {
		$fld =~ s/^\s+//;
		$fld =~ s/\s+$//;
		my ( $title, $numeric ) = split( /\,/, $self->{fldhash}->{$fld} );
		my $dbcol = $self->{fields}->{'patient'}->{$fld};
		# processing codeset fields and numeric fields
		if ( defined $idxlkup->{$fld} ) {
			my ( $loc, $cd ) = split( /\|/, $idxlkup->{$fld} );
			$title  .= '|'.$self->{idx}->{$self->{siteconf}->{$loc}}->{$cd}->{$old->{$fld}}.
				   '|'.$self->{idx}->{$self->{siteconf}->{$loc}}->{$cd}->{$dbcol};

			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->('Title: '.$title);
				$self->{trace}->{write}->((caller(0))[1..3]);
			}

			$title = '' if ( $type eq 'ADT' );
			( $sqlfields,$sqlvalues ) = $self->str( $dbcol, $old->{$fld}, $fld, $title, $nctflag, $sqlfields,$sqlvalues);
		} else {
			if ( $numeric ) {
				$fld = $numeric . '|' . $fld;
			}

			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->('Title: '.$title);
				$self->{trace}->{write}->((caller(0))[1..3]);
			}

			$title = '' if ( $type eq 'ADT' );
			( $sqlfields,$sqlvalues ) = $self->str( $dbcol, $old->{$fld}, $fld, $title, $nctflag, $sqlfields,$sqlvalues);
		}
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('VAR $sqlfields built by sub _bld_sql(): '. Dumper($sqlfields));
		$self->{trace}->{add}->('VAR $sqlvalues built by sub _bld_sql(): '. Dumper($sqlvalues));
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return ( $sqlfields,$sqlvalues );
}

## HIE check
## This section will check to see if HIE is enabled and if the
## message is a A04 or A08eqA04 it will queue the patient for immiediate
## processing by the CCD interface
##
sub _check_hie {
	my $self = shift;
	my $heap = shift;

	if (($self->{'options'}->{'A08eqA04'}->{'val'} eq 'Y'   &&
	     $self->{'options'}->{'updatemsgs'}->{'val'} =~ /:$self->{'fields'}->{'event'}->{'type'}:/ ) ||
	     $self->{'options'}->{'triagemsgs'}->{'val'} =~ /:$self->{'fields'}->{'event'}->{'type'}:/ ) {
		if ( $self->_is_hie_enabled() ) {
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->('HIE ENABLED ADT_CORE CREATING TRIGGER');
			}
			## Which value to use for queueing, personId (default)
			## hietypeid is from the fields mapping for personId
			##
			my $hietypeid = $self->{'options'}->{'typeid'}->{'val'};

			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("HIE PATIENT ID: $self->{'fields'}->{'patient'}->{$hietypeid}");
			}

			my $medrec    = $self->{'fields'}->{'patient'}->{'medrec'};
			my $acctnum   = $self->{'fields'}->{'patient'}->{'acctnum'};
			my $patlast   = $self->{'fields'}->{'patient'}->{'lname'};
			my $patfirst  = $self->{'fields'}->{'patient'}->{'fname'};
			my $personid  = $self->{'fields'}->{'patient'}->{$hietypeid};
			my $separator = '___';

			## Has this patient already been triaged
			## or is this patient already on the tracking board
			##
			return unless ($self->_check_adt_pat_hst($heap->{'msh_site'},$personid,$medrec,$acctnum));

			my $queuefilename  = $heap->{'msh_site'}.$separator.$acctnum.$separator.$medrec;
			   $queuefilename .= $separator.$patfirst.$separator.$patlast.$separator.$personid;

			if (exists $self->{'fields'}->{'patient'}->{$hietypeid}) {
				if ($self->{'fields'}->{'patient'}->{$hietypeid}) {
					my $hiequeue_filepath = $heap->{'paths'}->{'hiequeue'}."\\outbound\\ccd\\hieadt\\$queuefilename";

					if (open(FO,">$hiequeue_filepath")) {
						if ($self->{trace}->{trace_on}) {
							$self->{trace}->{add}->("CREATING HIE QUEUE FILE $hiequeue_filepath");
						}
						print FO "\n";
						close FO;
						$self->{logger}->add_info($self->{message_id},'PM_56',"PersonID: $self->{'fields'}->{'patient'}->{$hietypeid}");
					} else {
						if ($self->{trace}->{trace_on}) {
							$self->{trace}->{add}->("FAILED CREATING HIE QUEUE FILE $hiequeue_filepath");
						}
						$self->{logger}->add_info($self->{message_id},'PE_114',"$!");
					  }
				} else {
					$self->{logger}->add_info($self->{message_id},'PE_114',"missing mapped data from $hietypeid value");
				  }
			} else {
				$self->{logger}->add_info($self->{message_id},'PE_114',"missing fields mapping");
			  }
		}
	}

	if ($self->{trace}->{trace_on}) {
			$self->{trace}->{write}->((caller(0))[1..3]);
	}
}

sub space_val {
	my $self = shift;
	my $val  = shift;

	$val = '' if ( $val lt ' ' );

	return $val;
}

# Method:  _get_all_fields 
# Purpose: Get the all current field values for the patient 
# Params:  0: DB table name 
#          1: Hashref of field and value for search
# Returns: hash of $self->{new_patient_info}
sub _get_all_fields {
	my $self    = shift;
	my $table   = shift;
	my $where  = shift;
	
	# default value - will change if patient is from adt table
	my $triaged = 'Y';

	my $results = [];
	my $sql = "SELECT * FROM $table WHERE site  = ? AND $where->{'field'} = ?";

	my $sqlvalues = [$self->{msh_site},$where->{'value'}];

	eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues)};
	
	my $patient_id;
	if( $table eq 'adt' ) {
	   $patient_id = $results->[0]->{ 'acctnum' };
	   $triaged = 'N';
	} else {
	   $patient_id = $results->[0]->{ 'ibex' };
	}
        
	# Get demographics data for patient and add to the result set from database
	my $demographics = IBEX::Demographics::get_all_demographics({ 'site' => $self->{msh_site}, 'ibex' => $patient_id, 'triaged' => $triaged });

	my %old = %{ $results->[0] };
	my %new = %{ $results->[0] };

	my $old_data = \%old;
	my $new_data = \%new;

	foreach my $demo_field ( keys %{ IBEX::Patient::DEMOGRAPHICS_MAP() } ) {

    	    # Sort array
			my @sorted_data;
			# Need check on existence of $demographics value for this demo_field before trying to sort it.  Using an undef value in an array ref will crash perl.
			if( $demographics->{ $demo_field } ) {
              @sorted_data = sort @{ $demographics->{ $demo_field } };
			}

    		if( @sorted_data ){

        	    # Create a comma seperated sorted string to populate $old_data demographics
    		    $old_data->{ IBEX::Patient::DEMOGRAPHICS_MAP()->{ $demo_field } } = join( ',', @sorted_data );

                    # Populate $new_data with sorted arrayref of demographics 
	            $new_data->{ IBEX::Patient::DEMOGRAPHICS_MAP()->{ $demo_field } } = \@sorted_data;
                }
        }
	

	if ($@) {
		print STDERR __PACKAGE__."::_get_all_fields() $@".(caller())[0]."\r\n";
	}


	if ($results && @{$results}) {
                $self->{old_patient_info} = $old_data;
                $self->{new_patient_info} = $new_data;
	} else {
		$self->{old_patient_info} = {};
		$self->{new_patient_info} = {};
	}
	return $self->{new_patient_info};
}

# Method:  _get_alg_status_code
# Purpose: Returns either INACTIVE or ACTIVE depending
#          on the IAM-6 (Allergy Action Code). The codes
#          are mapped from the interface option 'allergyremove'
# Params:  0: action code
# Returns: status
sub _get_alg_status_code {
  my ( $self, $code ) = @_;
  
  # Populate the alg_status_codes_map if
  # not defined
  if ( !defined $self->{ alg_status_codes_map } ) {
    my $values = $self->get_option('allergyremove');

    # Split and remove blank entries
    my @actions = grep { defined && length } split( ':', $values );

    $self->{ alg_status_codes_map } = {};
    foreach my $action (@actions) {
      $self->{ alg_status_codes_map }->{ $action } =
          IBEX::AlgMed::INACTIVE;
    }
  }

  if ( exists $self->{ alg_status_codes_map }->{ $code } ) {
    return $self->{ alg_status_codes_map }->{ $code };
  }

  return IBEX::AlgMed::ACTIVE;

}

# Method:  _get_med_status_code
# Purpose: Returns either INACTIVE or ACTIVE depending
#          on the Z03-13 (Medication Action Code). The codes
#          are mapped from the interface option 'medicationremove'
# Params:  0: action code
# Returns: status
sub _get_med_status_code {
  my ( $self, $code ) = @_;
  
  # Populate the med_status_codes_map if
  # not defined
  if ( !defined $self->{ med_status_codes_map } ) {
    my $values = $self->get_option('medicationremove');

    # Split and remove blank entries
    my @actions = grep { defined && length } split( ':', $values );

    $self->{ med_status_codes_map } = {};
    foreach my $action (@actions) {
      $self->{ med_status_codes_map }->{ $action } =
          IBEX::AlgMed::INACTIVE;
    }
  }

  if ( exists $self->{ med_status_codes_map }->{ $code } ) {
    return $self->{ med_status_codes_map }->{ $code };
  }

  return IBEX::AlgMed::ACTIVE;

}

sub _update_trxdate {
	my ($self, $ibex, $site, $pat, $trxdate) = @_;

	require IBEX::Time;
	require IBEX::Transaction;

	my $db = $self->{ 'ibexdb' };

  my $sql = 'SELECT losecs FROM trx WHERE ibex=? AND site=? AND type=? AND service=? AND status=?';
	my $sqlvalues = [$ibex,$site,'S',1,'A'];
	my $row = $db->select_row($sql,$sqlvalues);
		
	if (! $row->{'losecs'}) {
		my $trxlosecs = IBEX::Transaction::add_transaction($db,
			$site,
			$ibex,
			0,
			$pat,
			{
			   service => 1,
			   type    => 'S',
			   name    => 'Time of Greet',
			   mins    => IBEX::Time::diff_minutes( $trxdate, $ibex),
			   trxdate => $trxdate,
			   thrudate => $ibex,

			});
		if ($self->{trace}->{trace_on}) {
				$self->{trace}->{write}->("_update_trxdate losecs $trxlosecs");
				$self->{trace}->{write}->((caller(0))[1..3]);
		}
	}
}

## Has this patient been put in the triage table
## or is this patient already on the tracking board
## This is used to filter out duplicate triage messages
##
## Arguments
##
## site    - patient site
## person  - person ID
## medrec  - medical record number
## acctnum - patient account number
##
sub _check_adt_pat_hst {
	my $self    = shift;
	my $site    = shift;
	my $person  = shift;
	my $medrec  = shift;
	my $acctnum = shift;
	my $results = [];
  my $sql;
	## is patient already in triage ?
	##
	
  $sql = 'SELECT acctnum FROM adt WHERE person = ? AND acctnum = ? AND medrec = ? AND site = ?';
  my $sqlvalues = [$person,$acctnum,$medrec,$site];
  eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};

	if ($@) {
		print STDERR __PACKAGE__."::_check_adt_pat_hst() $@".(caller())[0]."\r\n";
	}

	my $res_pat = (exists $results->[0]->{'acctnum'} ? $results->[0]->{'acctnum'} : '');

	return 0 if ($res_pat =~ /\S/ && $acctnum =~ /$res_pat/i);

	## is patient already on tracking board ?
	##
  $sql = 'SELECT ibex FROM pat WHERE person = ? AND acctnum = ? AND medrec = ? AND site = ?';
  my $sqlvalues = [$person,$acctnum,$medrec,$site];
  eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};	

	if ($@) {
		print STDERR __PACKAGE__."::_check_adt_pat_hst() $@".(caller())[0]."\r\n";
	}

	return 0 if (exists $results->[0]->{'ibex'} && $results->[0]->{'ibex'} =~ /\S/);

	## is patient already in hst ?
	##
	
  $sql = 'SELECT ibex FROM hst WHERE person = ? AND acctnum = ? AND medrec = ? AND site = ?';
  my $sqlvalues = [$person,$acctnum,$medrec,$site];
  eval {$results  = $self->{'db'}->select_rows($sql,$sqlvalues);};	

	if ($@) {
		print STDERR __PACKAGE__."::_check_adt_pat_hst() $@".(caller())[0]."\r\n";
	}

	return (exists $results->[0]->{'ibex'} && $results->[0]->{'ibex'} =~ /\S/ ? 0 : 1);
}

## Get patient ibex number
##
## parameters 2
##   1. object
##   2. args ( hash 2 key/value pair )
##     a. dbh / TPED::DB object
##     b. acctnum
## returns
##  failure - boolean FAIL
##  success - ibex number returned
##
sub _get_patient_ibex {
  my ( $self, %args ) = @_;

  my ( $acctnum, $ibex );
  my $sql;
  
  $sql = "SELECT acctnum FROM adt WHERE acctnum = ?";
  my $sqlvalues = [$args{ 'acctnum' }];
  eval { $acctnum  = $args{'dbh'}->select_rows($sql,$sqlvalues,'ibex')->[0]->{ 'acctnum' };};

  ## If acctnum is returned then patient is still in triage and no ibex#
  ##
  if ( $@ || $acctnum =~ /\S/ ) {
    return FAIL;
  }

  ## No acctnum from query try the pat table for ibex
  ##
  $sql = "SELECT ibex FROM pat WHERE acctnum = ?";
  my $sqlvalues = [$args{ 'acctnum' }];
  eval {$ibex  = $args{'dbh'}->select_rows($sql,$sqlvalues,'ibex')->[0]->{ 'ibex' };};

  if ( $@ ) {
    return FAIL;
  }
  ## If ibex is returned then patient is on tracking board
  ##
  if ( $ibex =~ /\S/ ) {
    return $ibex;
  }

  ## No ibex from pat table query try the hst table for ibex
  ##
  $sql = "SELECT ibex FROM hst WHERE acctnum = ?";
  my $sqlvalues = [$args{ 'acctnum' }];
  eval {$ibex  = $args{'dbh'}->select_rows($sql,$sqlvalues,'ibex')->[0]->{ 'ibex' };};

  if ( $@ ) {
    return FAIL;
  }
  ## If ibex is returned then patient is in archive
  ##
  if ( $ibex =~ /\S/ ) {
    return $ibex;
  }

  return FAIL;
}

sub _is_hie_enabled {
	my $self   = shift;
	my $result = [];
	
  my $sql = 'SELECT gothie FROM org WHERE site = ?';
  my $sqlvalues = [$self->{'msh_site'}];
  eval {$result  = $self->{'db'}->select_rows($sql,$sqlvalues,);};

	if ($@) {
		print STDERR __PACKAGE__."::_hie_enabled() $@".(caller())[0]."\r\n";
	}

	return (exists $result->[0]->{'gothie'} && $result->[0]->{'gothie'} =~ /y/i ? 1 : 0);
}

## Print SQL errors to TPED log
##
## parameters 1
##   1. object
## 
## returns: nothing
##
sub _print_SQL_error {
	my $self   = shift;	
	my $err_msg = ($self->{'db'}->{ern} =~ /^\[.*\](.*)$/)? $1 : $self->{'db'}->{ern};	
	$self->{logger}->add_info($self->{message_id},'PE_111',"from SQL - $err_msg");	
}

# Method:  is_multum
# Purpose: Returns true if Default Drug code system ( allergycode )
#          is multum (value: dnum)
# Params:  None
# Returns: boolean
sub is_multum {
  my $self = shift;

  my $allergycode = $self->get_option('allergycode');
  if ( defined $allergycode && $allergycode eq 'dnum' ) {
    return TRUE;
  }

  return FALSE;
}

# Method:  _create_code_system_oid_map
# Purpose: Creates oid map for drug code system identifiers.
#          In addition, populates the default_code_system_oid
#          with default oid values.
# Params:  0: drug identifer
#          1: drug code
# Returns: oid (if defined)
sub _create_code_system_oid_map {
  my ( $self, $heap ) = @_;

  # Create empty default hash
  # This hash will be used to lookup the default
  # oid if no identifer is sent.
  my $default = $self->get_option('allergycode');
  my $default_map;
  if ( ref( DEFAULT_DRUG_CODE_SYSTEMS()->{ $default } ) eq 'HASH' ) {
    $default_map = DEFAULT_DRUG_CODE_SYSTEMS()->{ $default };
  }
  else {
    $default_map = { $default => DEFAULT_DRUG_CODE_SYSTEMS()->{ $default } };
  }
  
  # Create lookup hash to determine what code system
  # uses what option as a default value
  my %default_map_lookup = reverse %{ $default_map };

  
  # Create oid map
  # For each drug code system, map the identifier to the
  # the code system oid.  This hash will be used later to populate
  # the vendor_oid when allergies/medications are entered. 
  my %map;
  my @code_systems = IBEX::CodeSystem::Searcher::find_all_drug_oids();
  foreach my $code_system ( @code_systems ) {
    
    # Get option name
    my $tag = $code_system->get_interface_tag();
    next unless defined $tag;

    # Get option oid
    my $oid = $code_system->get_oid();
    next unless defined $oid;

    # Get option value.  This value can contain multiple
    # identifiers separated by "|"'s.
    if ( defined( my $values = $self->get_option($tag) ) ) {
      foreach my $value ( split( /\|/, $values ) ) {
        if ( exists $map{ $value } ) {
          printf STDERR
              "[%s] Unable to map oid option '%s'. Duplicate entry.\r\n",
              corelib::errortime(), $tag;
          next;
        }
        $map{ $value } = $oid;
      }
    }

    # If option is a default for a code system
    if ( defined $default_map_lookup{ $tag } ) {
      $default_map->{ $default_map_lookup{ $tag } } = $oid;
    }
  }

  # Save results
  $self->{ code_system_oid_map }     = \%map;
  $self->{ default_code_system_oid } = $default_map;
  
  # trace 
  if ($self->{trace}->{trace_on}) {
    my $message = "----- CODE SYSTEM OID MAP -----\r\n";
    foreach my $key (%{ $self->{code_system_oid_map } }) {
      $message .= sprintf("%s: %s\r\n", $key, $self->{ code_system_oid_map }->{ $key });
    }
    $message .= "----- DEFAULT CODE SYSTEM OID -----\r\n";
    foreach my $key (%{ $self->{ default_code_system_oid } }) {
      $message .= sprintf("%s: %s\r\n", $key, $self->{ default_code_system_oid }->{ $key });
    }
    $self->{trace}->{add}->($message);
    $self->{trace}->{write}->((caller(0))[1..3]);
  }

}

# Method:  _get_drug_code_oid
# Purpose: Returns the drug identifier's code system oid.  If
#          no oid exists or the identifier is missing, it will
#          use the default code system oid.  If no
#          matching oid is found, undef is returned.
# Params:  0: drug identifer
#          1: drug code
# Returns: oid (if defined)
sub _get_drug_code_oid {
  my ( $self, $drug, $identifier ) = @_;

  if ( defined $self->{ 'code_system_oid_map' }->{ $identifier } ) {
    return $self->{ 'code_system_oid_map' }->{ $identifier };
  }

  # Default allergy
  my $default  = $self->get_option('allergycode');
  my $defaults = $self->{ default_code_system_oid };

  # If default code system is Multum and the identifier
  # is blank, attempt to determine type by what code was provided.
  if ( (! defined $identifier || $identifier !~ /\S/) && $self->is_multum() ) {
    if ( $drug->is_multum_drug_id( $drug->entered_drug_id() ) ) {
      $default = 'multumdrugid';
    }
    elsif ( $drug->is_multum_main_drug_code( $drug->entered_drug_id() ) ) {
      $default = 'multummaindrugcode';
    }
    elsif ( $drug->is_multum_allergy_category_id( $drug->entered_drug_id() ) ) {
      $default = 'multumallergycategoryid';
    }
  }
  
  # Return default oid if defined.
  if ( defined $defaults->{ $default } ) {
    return $defaults->{ $default };
  }

  return;

}

# Method:  _update_demographics_table
# Purpose: Insert or update to patients demographic table
# Params:  0: Object
#          1: hash ( with 3 key/value pairs )
#            a. type   - ( U, I or D ) , indicates whether to update, insert or delete 
#            b. ibexid - either ibex# or acctnum#
#            c. demolist - list of demographic field entries delimited by repeater 
#            d. demofield - demographic field being handled (ie 'race' or 'ethnicity')
# 
# Returns: boolean
#
sub _update_demographics_table {
  my ( $self, %args ) = @_;
  
  if ($self->{trace}->{trace_on}) {
	$self->{trace}->{add}->("\t".'VAR ibexid: '. $args{ 'ibexid' },
	                        "\t".'VAR type: '. $args{ 'type' },
							"\t".'VAR demolist: '. $args{ 'demolist' },
							"\t".'VAR demofield: '. $args{ 'demofield' } );
  }

  # make sure parameter key/values are populated 
  unless( $args{ 'ibexid' } =~ /\S/ && $args{ 'type' } =~ /\S/ && $args{'demolist'} =~ /\S/ && $args{'demofield'} =~ /\S/ ) {
    return FAIL;
  }

  ## local vars 
  my $patient_triaged   = '';

  # new patient in adt use account number to update
  if ( $args{ 'type' } eq INSERT() ) {
    $patient_triaged     = NO();
  } elsif ( $args{ 'type' } eq UPDATE() ) {
      # exisiting patient in pulsecheck use ibex number to update
      $patient_triaged     = YES();
  } elsif ( $args{ 'type' } eq DELETE() ) { 
      # used for adt merges.. need to delete old account info from demographics table
      $patient_triaged     = NO();
  } else {
      # invalid parameter  
      return FAIL();
  }

  # local vars from delimiters property is HASH of HL7 delimiters from MSH:0 
  my $repeater  = $self->{'delimiters'}->{'repetition'};
  my $component = $self->{'delimiters'}->{'component'};

  my $return_value = SUCCESS();

  my @demo_codes = ();

  # iterate through list of repeated demo field entries 
  # expects a repeating field in the form of code^description^codesystem~code^description^codesystem~etc (where ~ and ^ are the most common delimiters)
  for my $demo_entry ( split( /$repeater/,$args{'demolist'} ) ) {
    my ( $code, $description, $code_system ) = split( /\Q$component\E/,$demo_entry,3 );
    push @demo_codes, $code;

    # Sexual Orientation is not a repeating field. Only take first code^description^codesystem
    if( $args{'demofield'} eq 'sexual_orientation' ){
        last;
    }
  }
  
  if ( $args{ 'type' } eq DELETE() ) {

    $self->{trace}->{add}->('Calling Demographics for DELETE - ibex: '. $args{'ibexid'}) if ($self->{trace}->{trace_on});
    # for merges, clear old account number info from demo table
	if (defined IBEX::Demographics::set_demographics_by_type(
    {
      'ibex' => $args{'ibexid'},
      'site' => $self->{'msh_site'},
      'type' => DEMOGRAPHIC_FIELD_CODES()->{ $args{'demofield'} },
	  'triaged' => $patient_triaged
    },
    {
      'id' => [@demo_codes],
      'triaged' => $patient_triaged,
	  'delete' => 1,
    }
  )) {
    $return_value = FAIL();
  };
  
  } else {

  $self->{trace}->{add}->('Calling Demographics for NORMAL - ibex: '. $args{'ibexid'}) if ($self->{trace}->{trace_on});  
  # for all other processing
  if (defined IBEX::Demographics::set_demographics_by_type(
    {
      'ibex' => $args{'ibexid'},
      'site' => $self->{'msh_site'},
      'type' => DEMOGRAPHIC_FIELD_CODES()->{ $args{'demofield'} },
	  'triaged' => $patient_triaged
    },
    {
      'id' => [@demo_codes],
      'triaged' => $patient_triaged,
    }
  )) {
    $return_value = FAIL();
  };
  }

  my @sorted_demo_codes = sort @demo_codes;

  $self->{ new_patient_info }->{ $args{ 'demofield' } }= \@sorted_demo_codes;

  # housekeeping, clear the mapped field value
  $self->{ 'fields' }->{ 'patients' }->{ $args{'demofield'} } = ""; 

  return $return_value;
}

# Method : create_A08_ectas_trigger
# Purpose: create a trigger file to update the eCTAS system with changes sent inbound by the HIS
# Params : 1 
#           1. $ibex   - string   
# 
# Returns: boolean
#
sub create_A08_ectas_trigger {
  my ( $self, $ibex ) = @_;

  my $trigger_file = $self->{root} . 'link' . $IBEX::DIR . 'tri' . $IBEX::DIR . '45_' . $ibex;

  open FILE, ">$trigger_file";
    print FILE $self->{user};
  close FILE;

}


# Method : custom_indicators_defined
# Purpose: this method will be used to check if there are any custom indicators to process
# Params : 2
#           1. $ibex   - string   
#           2. $source - string ( Z01 or OBX )   
# 
# Returns: boolean
#
sub custom_indicators_defined {
  my ( $self ) = @_;

  if ( $self->get_option( 'customindicatorsegment' ) eq OBX() ) {
    for my $custom_indicator ( @ { $self->get_custom_indicators() } ) {
      if ( exists $custom_indicator->{ 'observation_sub_id' }  &&
           defined $custom_indicator->{ 'observation_sub_id' } &&
           $custom_indicator->{ 'observation_sub_id' } eq CUSTOM_INDICATOR_SUB_ID() ) {
             return TRUE(); 
      }
    }
  } else {
      for my $index ( 1..8 ) {
        my $key = 'anycode' . $index;
        my $value = $self->get_patient_field( $key );
        if ( defined $value ) {
             return TRUE(); 
        }
      }
  }
  return FALSE(); 
}

# Method : update_custom_indicators_from_Z01()
# Purpose: method calls parent method and used for updating current patients
# Params : 2
#           1. $ibex   - string   
#           2. $source - string ( Z01 or OBX )   
# 
# Returns: boolean
#
sub update_custom_indicators_from_Z01 {
  my ( $self, $ibex ) = @_;
  if ( $self->custom_indicators( $ibex, Z01(), YES() ) ) {
    $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PM_59', " Updated custom indicators" );
  } else {
      $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', " Failed to updated custom indicators" );
  }

  return;
}

# Method : insert_custom_indicators_from_Z01()
# Purpose: method calls parent method and used by new triage patients
# Params : 2
#           1. $acctnum - string   
#           2. $source - string ( Z01 or OBX )   
# 
# Returns: boolean
#
sub insert_custom_indicators_from_Z01 {
  my ( $self, $acctnum ) = @_;
  
  if ( $self->custom_indicators( $acctnum, Z01(), NO() ) ) {
    $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PM_59', " Inserted custom indicators" );
  } else {
      $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', " Failed to insert custom indicators" );
  }

  return;
}

# Method : update_custom_indicators_from_OBX()
# Purpose: method calls parent method and used for updating current patients
# Params : 2
#           1. $ibex   - string   
#           2. $source - string ( Z01 or OBX )   
# 
# Returns: boolean
#
sub update_custom_indicators_from_OBX {
  my ( $self, $ibex ) = @_;
  
  if ( $self->custom_indicators( $ibex, OBX(), YES() ) ) {
    $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PM_59', " Updated custom indicators" );
  } else {
      $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', " Failed to updated custom indicators" );
  }

  return;
}

# Method : insert_custom_indicators_from_OBX()
# Purpose: method calls parent method and used by new triage patients
# Params : 2
#           1. $acctnum - string   
#           2. $source  - string ( Z01 or OBX )   
# 
# Returns: empty 
#
sub insert_custom_indicators_from_OBX {
  my ( $self, $acctnum ) = @_;

  if ( $self->custom_indicators( $acctnum, OBX(), NO() ) ) {
    $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PM_59', " Inserted custom indicators" );
  } else {
      $self->{ 'logger' }->add_info( $self->{ 'message_id' }, 'PE_111', " Failed to insert custom indicators" );
  }

  return;
}

# Method : custom_indicators()
# Purpose: Inserts new patients custom indicators used for new Triage patients 
# Params : 3 
#           1. $acctnum_or_ibex   - string   
#           2. $source            - string ( Z01 or OBX )   
#           3. $patient_in_triage - boolean   
# 
# Returns: boolean
#
sub custom_indicators {
  my ( $self, $acctnum_or_ibex, $source, $patient_in_triage ) = @_;

  # create codeset hash
  my $codes = {};

  if ( $source eq OBX() ) {
    for my $custom_indicator ( @ { $self->get_custom_indicators() } ) {
      if ( exists $custom_indicator->{ 'observation_sub_id' }  &&
           defined $custom_indicator->{ 'observation_sub_id' } &&
           $custom_indicator->{ 'observation_sub_id' } eq CUSTOM_INDICATOR_SUB_ID() ) { 
             if ( exists $custom_indicator->{ 'observation_identifier_id' }  &&
                  exists $custom_indicator->{ 'observation_value_id' }       &&
                  $custom_indicator->{ 'observation_identifier_id' } =~ /\S/ && 
                  $custom_indicator->{ 'observation_value_id' } =~ /\S/ ) { 
                    $codes->{ uc( $custom_indicator->{ 'observation_identifier_id' } ) } = uc( $custom_indicator->{ 'observation_value_id' } );
            }
      }
    }
  } elsif ( $source eq Z01() ) {
      for my $index ( 1..8 ) {
        my $key = 'anycode' . $index; # resolves mapping
        my $modified_key = 'ANY' . $index . '_' . $self->{ 'msh_site' };
        my $value = $self->get_patient_field( $key );
        if ( defined $value ) {
          $codes->{ $modified_key } = uc( $value );
        }
      }
  } else {
      return SUCCESS();
  }

  # dump all parameters to trace if enabled
  if ( $self->{ 'trace' }->{ 'trace_on' } ) {
    $self->{ 'trace' }->{ 'add' }->(
                       "CUSTOM INDICATOR PARAMETERS\n" . 
                       "\t\t" . ' { ibex => ' . $acctnum_or_ibex . "\,\n" .
                       "\t\t" . '   site => ' . $self->{ 'msh_site' } . "\, \n" . 
                       "\t\t" . '   user => ' . INTERFACE_USER_ID() . "\, \n" . 
                       "\t\t" . '   triaged => ' . $patient_in_triage . "\n" .  
                       "\t\t" . ' },' . "\n" .
                       "\t\t" . ' { type    => ' . Dumper( $codes ) . "\,\n" .
                       "\t\t" . '   triaged => ' . $patient_in_triage
    );
    $self->{ 'trace' }->{ 'write' }->( ( caller(0) )[1..3] );
  }

  if ( scalar( keys % { $codes } ) ) {

    # call core set_customindicators()
    my $results = IBEX::PatientIndicators::set_customindicators(
                          { 'ibex' => $acctnum_or_ibex,
                            'site' => $self->{ 'msh_site' },
                            'user' => INTERFACE_USER_ID(),
                            'triaged' => $patient_in_triage 
                          },
                          { 'type'    => $codes,
                            'triaged' => $patient_in_triage 
                          }
                        );
    if ( defined $results ) { 
      print STDERR __PACKAGE__."::custom_indicators() $results".(caller())[0]."\r\n";
      return FALSE();
    }
  }

  # empty return means success
  return SUCCESS();
}

# Method : get_custom_indicators()
# Purpose: Getter for HL7 mapped OBX custom_indicators array
# Params : 0: Object
# 
# Returns: success- array ref, list of hash references 
# Returns: failure - array ref, not a real failure but empty list 
#
sub get_custom_indicators {
  my ( $self ) = @_;

  if ( ref $self->{ 'fields' }->{ 'custom_indicators' } eq 'ARRAY' ) {
    return $self->{ 'fields' }->{ 'custom_indicators' };
  }

  return [];
}

# Method : get_patient_field()
# Purpose: Getter for HL7 mapped patient.x field values
# Params : 0: Object
#          1. string
# 
# Returns: value or undef
#
sub get_patient_field {
  my ( $self, $field ) = @_;

  if ( exists $self->{ 'fields' }->{ 'patient' }->{ $field } && 
       $self->{ 'fields' }->{ 'patient' }->{ $field } =~ /\S/ ) { 
         return $self->{ 'fields' }->{ 'patient' }->{ $field };
  }

  return undef;
}

1;

