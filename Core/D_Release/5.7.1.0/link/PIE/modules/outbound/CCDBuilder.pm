# Package: CCDbuilder
#
# Purpose: Generate an CCD XML view of the Chart
#
# Methods: new
#          process_ccd
#          process_patients
#
#          _escape
#          _escape_attrib
#          _get_uuid
#          _idx_lookup
#          _make_advanceDirectives
#          _make_alert_entry_end
#          _make_alert_entry_start
#          _make_alerts
#          _make_block_and_attribs
#          _make_ccd_body
#          _make_ccd_header
#          _make_fulltag_and_attribs
#          _make_functionalStatus
#          _make_hdr_author
#          _make_hdr_custodian
#          _make_hdr_documentationOf
#          _make_hdr_informant
#          _make_hdr_legalAuthenticator
#          _make_hdr_recordTarget
#          _make_medication_entry_end
#          _make_medication_entry_start
#          _make_medications
#          _make_problemlist_entry_end
#          _make_problemlist_entry_start
#          _make_problemlist
#          _make_procedures
#          _make_purpose
#          _make_results
#          _make_section_footer
#          _make_section_header
#          _make_tag
#          _make_tag_and_attribs
#          _make_text_table_body
#          _make_text_table_header
#          _make_user
#          _make_vitalSigns
#          _reset
#          _setup_org
#          _staff_lookup
#          _username
#
# Tests:
# CCDBuilder.t

package CCDBuilder;

use strict;
use Data::UUID;
use Win32;
use Config;
use RXNorm;
use TPED::DB;
use IBEX::Time;
use XML::XPath;
use XML::Simple;
use IBEX::DB;
use IBEX::Escape;
use IBEX::Org;
use IBEX::CodeSystem;
use IBEX::ProblemList;
use IBEX::Problem::Episode::Interface::CCDMapping;
use IBEX::Results;
use IBEX::Results::Entry;
use IBEX::Results::ProcessResultsFiles;
use IBEX::Results::Config;

use constant {
  ONLY_POSTED_RESULTS => 1,
  NOESCAPE => 1,
  ESCAPE   => 0,
  UNKNOWN => 0,
  # set counters
  ZERO => 0,
  CLINICAL_DOCUMENT  => 'ClinicalDocument',
  NAME           => 'name',
  TEXT           => 'text',
  VALUE          => 'value',
  DATA           => 'data',
  ID   => 'id',
  COLUMNS =>
    'site,medrec,acctnum,lname,fname,mname,suffix,person,ibex,gender,
     dob,zip,complaint,weight,height,ssn,admitarea,follow,admitroom,
     phone,ttranscode,admdoc,attdoc,refdoc,admid,attid,refid,eun,race,
     extender,primarynurse,chargenurse,triagenurse,doctor,resident,
     concode,exitcode,exittype,admitcode,language,paycode,dtranscode,acuity,
     drextender,anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,
     anycode7,anycode8,withdraw',

  ## id for SNOMED in the code_systems table
  SNOMED_SYSTEM_ID => 3,
};

use constant ADDR_COLUMNS => ['addr1','addr2','city','state','zip','h_phone'];
use constant FDB_OID              => '2.16.840.1.113883.6.63';
use constant MULTUM_OID           => '2.16.840.1.113883.6.27';
use constant RXNORM_OID           => '2.16.840.1.113883.6.88';
use constant PICIS_OID            => '1.3.6.1.4.1.23279';
use constant CONFIDENTIALITY_OID  => '2.16.840.1.113883.5.25';
use constant CONFIDENTIALITY_NAME => 'Confidentiality';
use constant LOINC_OID            => '2.16.840.1.113883.6.1';
use constant SNOMED_OID           => '2.16.840.1.113883.6.96';
use constant INTERP_OID           => '2.16.840.1.113883.5.83';
use constant NDC_OID              => '2.16.840.1.113883.6.69';

## used with ibex5l program
use constant USER => 1;
use constant CHART_PROGRAM => 'ibex5l.ibx';
use constant PERLEXE => $Config{ 'perlpath' };
##

use constant CODESYSTEM => {
  'LN'         => LOINC_OID,
  'LOINC'      => LOINC_OID,
  'SNOMED'     => SNOMED_OID,
  'LAB'        => UNKNOWN,
};

use constant TITLE => {
  'ALERTS'   => 'Alerts (Allergy, Adverse Reaction)',
  'MEDICATIONS' => 'Medications',
  'ADVDIRECTIVES' => 'Advance Directives',
  'PURPOSE' => 'Purpose',
  'PROBLEMLIST' => 'Problems',
  'PROCEDURES' => 'Procedures',
  'RESULTS' => 'Results',
  'VITALSIGNS' => 'Vital Signs',
};

use constant TEMPLATEID => {
  'ALERTS'   => '2.16.840.1.113883.10.20.1.2',
  'MEDICATIONS' => '2.16.840.1.113883.10.20.1.8',
  'ADVDIRECTIVES' => '2.16.840.1.113883.10.20.1.1',
  'PURPOSE' => '2.16.840.1.113883.10.20.1.13',
  'PROBLEMLIST' => '2.16.840.1.113883.10.20.1.11',
  'PROCEDURES' => '2.16.840.1.113883.10.20.1.12',
  'RESULTS' => '2.16.840.1.113883.10.20.1.14',
  'VITALSIGNS' => '2.16.840.1.113883.10.20.1.16',
};

use constant SECTION_CODE => {
  'ALERTS' => { 'code' => '48765-2',
                'display_name' => 'Allergies, adverse reactions, alerts',
                'code_system' => '2.16.840.1.113883.6.1',
                'code_system_name' => 'LOINC'
              },
  'MEDICATIONS' => { 'code' => '10160-0',
                     'display_name' => 'HISTORY OF MEDICATION USE',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },
  'ADVDIRECTIVES' => { 'code' => '42348-3',
                     'display_name' => 'ADVANCE DIRECTIVES',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },
  'PURPOSE' => { 'code' => '48764-5',
                     'display_name' => 'PURPOSE',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },
  'PROBLEMLIST' => { 'code' => '11450-4',
  	             'display_name' => 'PROBLEM LIST',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },
  'PROCEDURES' => { 'code' => '47519-4',
  	                 'display_name' => 'History of procedures',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },
  'RESULTS' => { 'code' => '30954-2',
  	             'display_name' => 'STUDIES SUMMARY',
                 'code_system' => '2.16.840.1.113883.6.1',
                 'code_system_name' => 'LOINC'
               },
  'VITALSIGNS' => { 'code' => '8716-3',
                    'display_name' => 'VITAL SIGNS',
                    'code_system' => '2.16.840.1.113883.6.1',
                    'code_system_name' => 'LOINC'
                  },
};

use constant TABLE_HEADINGS => {
  'ALERTS'   =>   [ 'Substance', 'Reaction', 'Severity','Commment','Status' ],
  'MEDICATIONS' => [ 'Medication', 'Instructions', 'Date', 'Status' ],
  'ADVDIRECTIVES' => [ 'Directives', 'Description', 'Verification', 'Supporting Document(s)' ],
  'PROBLEMLIST' => [ 'Condition', 'Onset Date', 'Resolution Date','Condition Status', 'Comments' ],
  'PROCEDURES' => [ 'Procedure', 'Start Date', 'End Date'],
  'RESULTS' => [ 'Description', '&#160;', '&#160;'],
  'VITALSIGNS' =>  [ 'Date', 'Blood Pressure', 'Temperature', 'Pulse', 'Respiration', 'O2 Saturation' ],
};

use constant DRS_FIELDS => [ 'last', 'first', 'num', 'hospid', 'npi', 'init' ];

use constant DEFAULT_STAFF => {
  'num'   => 0,
  'first' => 'System',
  'last'  => 'System',
  'init'  => 'System',
};

use constant DIRECTIVES => {
        '304251008' => 'Resuscitation status',
        '52765003'  => 'Intubation',
        '225204009' => 'Intraveneous infusion procedures',
        '89666000'  => 'Cardiopulonary resuscitation',
        '281789004' => 'Antibiotic therapy',
        '78823007'  => 'Life support procedures',
        '61420007'  => 'Tube Feedings',
        '116859006' => 'Transfusion of Blood Products',
        '71388002'  => 'Other Directive'
};

use constant SCHED_CODES => {
#        '1-2X/D'  => '1 to 2 times a day',
#        '1-3X/D'  => '1 to 3 times a day ',
#        '1-4X/D'  => '1 to 4 times a day ',
        'BID' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                   ['period', 'value','12','unit','h'],
                   ['/period'],
                   ['/effectiveTime']
                 ],
   	    'BID,PC' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','12','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
   	    'BID,WM' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','12','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
   	    'TID' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                   ['period', 'value','8','unit','h'],
                   ['/period'],
                   ['/effectiveTime']
                 ],
   	    'TID,PC' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','8','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
   	    'TID,WM' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','8','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
   	    'TID,AC' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','8','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
   	    'QID' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                   ['period', 'value','6','unit','h'],
                   ['/period'],
                   ['/effectiveTime']
                 ],
        'Q1H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','1','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q1-2H' => [ ['effectiveTime','xsi:type','PPD_PQ','institutionSpecified','false','operator','A'],
                      ['period', 'value','90','unit','min'],
                      ['standardDeviation', 'value','30','unit','min'],
                      ['/standardDeviation'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q12H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','12','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q2H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','2','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q2-4H' => [ ['effectiveTime','xsi:type','PPD_PQ','institutionSpecified','false','operator','A'],
                      ['period', 'value','3','unit','h'],
                      ['standardDeviation', 'value','1','unit','h'],
                      ['/standardDeviation'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q3H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','3','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q3-4H' => [ ['effectiveTime','xsi:type','PPD_PQ','institutionSpecified','false','operator','A'],
                      ['period', 'value','210','unit','min'],
                      ['standardDeviation', 'value','30','unit','min'],
                      ['/standardDeviation'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q3-5H' => [ ['effectiveTime','xsi:type','PPD_PQ','institutionSpecified','false','operator','A'],
                      ['period', 'value','4','unit','h'],
                      ['standardDeviation', 'value','1','unit','h'],
                      ['/standardDeviation'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q4H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','4','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q4HWA' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','4','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q4-6H' => [ ['effectiveTime','xsi:type','PPD_PQ','institutionSpecified','false','operator','A'],
                      ['period', 'value','5','unit','h'],
                      ['standardDeviation', 'value','1','unit','h'],
                      ['/standardDeviation'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q6H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','6','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q6-8H' => [ ['effectiveTime','xsi:type','PPD_PQ','institutionSpecified','false','operator','A'],
                      ['period', 'value','7','unit','h'],
                      ['standardDeviation', 'value','1','unit','h'],
                      ['/standardDeviation'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'Q8H' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','false','operator','A'],
                      ['period', 'value','8','unit','h'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'QOD' => [ ['effectiveTime','xsi:type','PIVL_TS','operator','A'],
                  ['period', 'value','2','unit','d'],
                  ['/period'],
                  ['/effectiveTime']
                ],
#       'ONCE'  => 'Once',
        'ONCE,HS' => [ ['effectiveTime','xsi:type','EIVL','operator','A'],
                       ['event', 'code','HS'],
                       ['/event'],
                       ['/effectiveTime']
                     ],
        'QD' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                  ['period', 'value','1','unit','d'],
                  ['/period'],
                  ['/effectiveTime']
                ],
        'QD,PC' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','1','unit','d'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'QD,AC' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','1','unit','d'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
        'QD,PM' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                      ['period', 'value','1','unit','d'],
                      ['/period'],
                      ['/effectiveTime']
                    ],
#        'NOTES'  => 'See Notes',
  };

# Codes
use constant PRESCRIPTION_SCHEDULE => 'S';
use constant MEDICATION_UNIT       => 'BE';
use constant MEDICATION_ROUTE      => 'AC';

use constant CODE_SHARING => {
  MEDICATION_UNIT()        => 'medunitcs',
  PRESCRIPTION_SCHEDULE()  => 'tidcs',
  MEDICATION_ROUTE()       => 'medroutecs',
};


# Lazy lookups (with caching) are performed on drs entries.  Values are cached
# in this hash table.  Include values for an empty entry and drs.num 0
our %STAFF = (
  0  => DEFAULT_STAFF,
  '' => DEFAULT_STAFF,
);

# IBEX::EMR::XML objects cache lookups, so if we keep the objects (per site) in
# memory here, many repeated queries can be eliminated.
our %EMR_XML_OBJECTS = ();

my $RXNORM; ## rxnorm object ##
my $OPTIONS;
my $DRUG_SYSTEM;
my $DOMAIN_CODES = {};

sub new {
	my $class = shift;
	my $args  = shift;
	my $self  = {};

	bless( $self, $class );
	return ( ref $self eq __PACKAGE__ ? $self->_init($args) : undef );
}

## _init() initializes
##
## Parameters 2
##	1. object
##	2. argument hash
##
## Returns object
##
sub _init {
	my $self = shift;
	my $args = shift;

	$self->_set_confidential_codes($args);
	$self->{'db'} = ( defined $args->{'dbh'} ? $args->{'dbh'} : TPED::DB->new() );
	$OPTIONS      = ( ref $args->{'options'} eq 'HASH' ? $args->{'options'} : '');
	eval { $RXNORM = RXNorm->new() };
	return undef unless ( $self->_set_drugsystem_name() );

	return ( ref $OPTIONS eq 'HASH'   &&
		 scalar(keys %{$OPTIONS}) &&
		 ! $@ && ref $RXNORM eq 'RXNorm'   ? $self : undef
	);
}

## _get_rxnorm()
##	- accessor method to return RXNorm object
##
## Parameters - 0
##
## returns $RXNORM which is RXNorm object
##
sub _get_rxnorm {
	return $RXNORM;
}

## Returns domain code settings
## 	1. 'confidentiality' returns hash with OID, code and display name
## parameters 1 - code name tag
##
sub _get_domain_codes {
	shift if (ref $_[0] eq __PACKAGE__);
	return (exists $DOMAIN_CODES->{$_[0]} && $DOMAIN_CODES->{$_[0]} =~ /\S/ ? $DOMAIN_CODES->{$_[0]} : '');
}

## _set_drugsystem_name()
##	- sets the name of the drug system being used
##
## returns
## failure: undef
## success: $DRUG_SYSTEM
##
sub _set_drugsystem_name {
	my $self = shift;
	my $dbh  = $self->{'db'};

	my $type;
	eval {$type = $self->{'db'}->exec_sql(
			"SELECT data_version FROM database_info",'multum')->[0]->{'data_version'};
	};

	if ($@) {
		print STDERR (caller(0))[3]." - $@\r\n";
		return undef;
	}

	if ( $type =~ /\d+/ ) {
		$DRUG_SYSTEM = 'MULTUM';
	} else {
		$DRUG_SYSTEM = 'FDB';
	}

	return $DRUG_SYSTEM;
}

## _get_drugsystem_name()
##	- returns name of the drug system being used
##
## returns drug systems name
##
sub _get_drugsystem_name {
	return $DRUG_SYSTEM;
}

## Adds key/values to $DOMAIN_CODES for retreival
##
## parameters 2 - OID value of system
##	1. object
##	2. hash ref
##
sub _set_confidential_codes {
	my $self = shift;
	my $args = shift;

	$DOMAIN_CODES->{'confidentiality_code'}->{'oidcodesystem'} = (  exists $args->{'confidentiality_oid_code'} &&
									$args->{'confidentiality_oid_code'} =~ /\S/ ?
									$args->{'confidentiality_oid_code'} : CONFIDENTIALITY_OID );

	$DOMAIN_CODES->{'confidentiality_code'}->{'codesystemname'} = ( exists $args->{'confidentiality_code_system_name'} &&
									$args->{'confidentiality_code_system_name'} =~ /\S/ ?
									$args->{'confidentiality_code_system_name'} : CONFIDENTIALITY_NAME );

	## These values are defaulted prior to building the element
	## and attributes further down in the process_ccd method
	#
	if ( exists $args->{'confidentiality_code_display'} ) {
		$DOMAIN_CODES->{'confidentiality_code'}->{'display'} = $args->{'confidentiality_code_display'} || '';
	}

	if ( exists $args->{'confidentiality_code'} ) {
		$DOMAIN_CODES->{'confidentiality_code'}->{'code'} = $args->{'confidentiality_code'} || '';
	}
}

##############################
# Method:  process_ccd
# Purpose: Generate the chart XML output for each patient in the patient list
# Params:  0: Scalar reference to self
#          1: Scalar reference to heap
#          2: Scalar identifying patient to process
# Returns: Scalar containing the CCD xml
##############################
sub process_ccd{
  my ( $self, $heap, $ibex ) = @_;

  $self->{'paths'} = $heap->{'paths'};
  $self->_reset();
  $self->process_patients($heap, $ibex );

  my %attribs = (
     'xmlns' => 'urn:hl7-org:v3',
     'xmlns:voc' => 'urn:hl7-org:v3/voc',
     'xmlns:xsi' => 'http://www.w3.org/2001/XMLSchema-instance',
     'xsi:schemaLocation' => 'urn:hl7-org:v3 CDA.xsd'
  );

  my $xml = join(
                  '',
                  '<?xml version="1.0" encoding="ISO-8859-1"?>',
                  "\n",
                  $self->_make_tag_and_attribs(
                    CLINICAL_DOCUMENT, 'xmlns', $attribs{'xmlns'}, 'xmlns:voc', $attribs{'xmlns:voc'},
                    'xmlns:xsi', $attribs{'xmlns:xsi'}, 'xsi:schemaLocation', $attribs{'xsi:schemaLocation'},
                  ),
                  "\n",
                  @{ $self->{ 'XML' } },
                  $self->_make_tag_and_attribs( '/' . CLINICAL_DOCUMENT ),
                );

  return $xml;
}

##############################
# Method:  process_patients
# Purpose: Generate the chart XML output for each patient in the patient list
# Params:  0: Scalar reference to self
#          1: Scalar reference to heap
#          2: Scalar identifying patient to process
# Returns: None
##############################
sub process_patients {
  my $self = shift;
  my $heap = shift;
  my $ibex = shift;
  my $results = [];

  my $sql = "SELECT ".COLUMNS.",exitdate FROM hst WHERE ibex='$ibex' AND site > 0";

  eval {
        $results = $self->{'db'}->exec_sql($sql)
  };

  if ( $@ ) {
  	 print STDERR "Error in process_patients reading hst - $@ \n";
  }

  my $pat = $results->[0];

  unless ( $pat->{ 'site' } ) {
  	my $sql = "SELECT ".COLUMNS.",ord21,naalert,ord31,ptrack,ord33 FROM pat WHERE ibex='$ibex' AND site > 0" ;
  	eval{
  	       $results = $self->{'db'}->exec_sql($sql)
         };
    if ( $@ ) {
    	 print STDERR "Error in process_patients reading pat - $@ \n";
    }
    $pat = $results->[0];

    return 0 unless ( $pat->{ 'site' } );
  }

	## set withdraw consent values
	##
	my $confidentiality_code = ( exists $pat->{'withdraw'} && $pat->{'withdraw'} =~ /\S/ ?
				     $pat->{'withdraw'} =~ /y/i ? 'R' : 'N' : 'N' );

	$self->_set_confidential_codes({'confidentiality_code' => $confidentiality_code,
					'confidentiality_code_display' => ( $confidentiality_code eq 'N' ? 'Normal' : 'Restricted' )});

	## Picis registered OID
	##
	$self->{'orgid'} = $self->_get_opt_val('s'.$pat->{'site'}) || PICIS_OID;

	$self->{'site'}  = $pat->{ 'site' };
	$self->{ 'org' } = $self->_setup_org( );
	$self->{ 'org' }->{'name'} =~ s/\_/ /g;

	my $results= [];
	eval{
	 $results = $self->{ 'db' }->exec_sql(
          "SELECT "
            . join( ',', @{ ADDR_COLUMNS() })
            . " FROM adr WHERE site = $pat->{ 'site' } AND medrec = '$pat->{ 'medrec' }'"
            );
          };


  if ( $@ ) {
   print STDERR "Error in process_patients reading pat addr - $@ \n";
  }

  my $adr = $results->[0];
  foreach my $key ( @{ ADDR_COLUMNS() } ) {
  	$pat->{$key} = $adr->{$key};
  }

  $self->_idx_lookup(MEDICATION_UNIT,'unit_lookup');
  $self->_idx_lookup(PRESCRIPTION_SCHEDULE,'sched_lookup');
  $self->_idx_lookup(MEDICATION_ROUTE ,'route_lookup');

  my $chart_xml = $self->_get_xml_chart(
                                        'ibex_root' => Win32::GetFullPathName( $heap->{ 'paths' }->{ 'root' } . 'root' ) . "\\" ,
                                        'ibex'      => $ibex
                                       );
  unless( defined $chart_xml ) {
    print STDERR sprintf( "%s::process_patients() - Failed to create patient xml chart for ibex: %d - %s", __PACKAGE__, $ibex, $! );
    return 1;
  }

  my $xp;
  eval {
    $xp = XML::XPath->new( 'xml' => $chart_xml );
  };

  if ( $@ ) {
    print STDERR sprintf( "%s::process_patients() - Failed to create XML::Xpath instance for ibex: %d - %s", __PACKAGE__, $ibex, $@ );
    return 1;
  }

  $self->_make_ccd_header( $pat );
  $self->_make_ccd_body( $pat, $xp );

  return;
}

## _get_xml_chart - builds XML patient chart from external perl call to ibex5l program
##
## Parameters - 2
##  1. object - CCDBuilder instance
##  2. hash - 2 key/value pairs
##    a. ibex_root => ibex root path from org table
##    b. ibex      => patients ibex number
##
## returns
##  success - XML string
##  failure - undef
##
sub _get_xml_chart {
  my ( $self, %args ) = @_;

  my ( $chart_fh, $chart_xml );

  my $chart_program  = $args{ 'ibex_root' } . CHART_PROGRAM();
  my $ibex_parameter = 'p=' . $args{ 'ibex' };

  my $command = sprintf( "%s -I%s %s %s %d", PERLEXE(), $args{ 'ibex_root' }, $chart_program, $ibex_parameter, USER() );

  unless( open( $chart_fh, "$command |") ) {
    print STDERR sprintf( "%s::_get_xml_chart() - Failed to execute %s - %s", __PACKAGE__, $command, $! );
    return undef;
  }

  ## populate return string with patient xml content
  ##
  while( <$chart_fh> ) {
    $chart_xml .= $_;
  }
  close $chart_fh;

  $chart_xml =~ /(\<\?xml.*\>)/sm;

  return  defined $1 ? $1 : undef;
}

##############################
# Method:  _escape
# Purpose: Remove/convert characters in a scalar to prevent the scalar
#          breaking the XML output
# Params:  0: Scalar reference to self
#          1: Scalar to process
# Returns: Processed scalar
##############################
sub _escape {
  my ($self, $value) = @_;

  $value = IBEX::Escape::xml_escape($value, 0);
  $value =~ s/\s+$//;

  return $value;
}
##############################
# Method:  _escape_attrib
# Purpose: Remove/convert characters in an attribute scalar to prevent the
#          scalar breaking the XML output
# Params:  0: Scalar reference to self
#          1: Scalar to process
# Returns: Processed scalar
##############################
sub _escape_attrib {
  my ($self, $value) = @_;

  return $self->_escape( $value );
}
##############################
# Method: _get_uuid
# Purpose: Generate a uuid
# Params:  None
# Returns: uuid in 36 byte string
##############################
sub _get_uuid {
  my $ug = Data::UUID->new();
  my $string36byte = $ug->create_str();
  return $string36byte;
}
##############################
# Method: _idx_lookup
# Purpose: Lookup the idx values and store them.
# Params:  0: Scalar reference to self
#          1: Scalar code in idx table
#          2: Name where the information will be stored in $self
# Returns: Requested value
##############################
sub _idx_lookup {
  my ( $self, $code, $cache_name ) = @_;
  
  # Check for code sharing
  if (! exists CODE_SHARING()->{ $code } ) {
    print STDERR __PACKAGE__."::_idx_lookup() Unknown code sharing code: $code".(caller())[0]."\r\n"; 
  }
  my $site = $self->{'site'} == $self->{'org'}->{ CODE_SHARING()->{ $code } } ?
    $self->{'site'} : $self->{'org'}->{ CODE_SHARING()->{ $code } };

  my $sql = "SELECT id,name FROM idx WHERE site=$site AND type='$code'";
  my $results  = [];

  eval{$results = $self->{'db'}->exec_sql($sql)};
  if ( $@ ) {
    print STDERR __PACKAGE__."::_idx_lookup() $@".(caller())[0]."\r\n";
  }
  foreach ( @{$results} ) {
    $self->{ $cache_name }->{ $_->{ 'id' } } = $_->{ 'name' };
  }
  
}
##############################
# Method:  _make_advanceDirectives
# Purpose: Generate the XML for the advance directives Section of the CCD
# Params:  0: Scalar reference to self
#          1: Hash of discrete override values
#          2: Xpath information
#          3: Object for xpath
# Returns: XML tag scalar
##############################
sub _make_advanceDirectives {
	my ( $self, $overides, $xpaths, $xpathobj ) = @_;
  my @xml;

  $self->_make_section_header('ADVDIRECTIVES');
  $self->_make_text_table_header('ADVDIRECTIVES');

  $self->{'defaultextpath'} = '/ibex_medical_charts/ibex_medical_chart/chart/entry/data[@clinical_id="NNN"]/text';
  $self->{'defaultimepath'} = '/ibex_medical_charts/ibex_medical_chart/chart/entry/data[@clinical_id="NNN"]/../timestamp';

  my ( $context, @context,@date, @text, @formatdate, @directive);

  foreach my $key (sort keys %{$xpaths->{'advdirectives'}}) {
    my $xmlpath = $self->{'defaultextpath'};
    $xmlpath =~ s/NNN/$key/g;
  	my $nodevalue = $xpathobj->findvalue($xmlpath,$context);
  	next if ( ! $nodevalue);
		push @text, $nodevalue;
    my $xmlpath = $self->{'defaultimepath'};
    $xmlpath =~ s/NNN/$key/g;
  	my $nodevalue = $xpathobj->findvalue($xmlpath,$context);
  	my $datestr = ($nodevalue =~ /\d+/) ? IBEX::Time::date2str($nodevalue,1) : '&#160;' ;
		push @formatdate, $datestr;
		push @date, $nodevalue;
		push @directive, $overides->{$key};
  }

  my ( @rows, $cnt );
  my $rowtotal = $#text;
  if ($rowtotal < 0) {
    push @rows, [ 'No Known Directives', '&#160;', '&#160;', '&#160;' ];
  } else {
    for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
      push @rows, [ DIRECTIVES->{$directive[$cnt]}, "AD-$cnt|".$text[$cnt], '&#160;', '&#160;'];
    }
  }

  $self->_make_text_table_body('ADVDIRECTIVES',\@rows);

  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
    push( @xml, $self->_make_tag_and_attribs('entry','typeCode','DRIV'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('observation',
                'classCode','OBS',
                'moodCode', 'EVN'),"\n"
        );
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.17'),"\n" );
    my $rootid = $self->_get_uuid();

    push( @xml, $self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
    push( @xml, $self->_make_tag_and_attribs('code',
                  'code', $directive[$cnt],
                  'codeSystem', '2.16.840.1.113883.6.96',
                  'displayName',DIRECTIVES->{$directive[$cnt]} ),
                "\n" );
    my $ref = "#AD-$cnt";
    push( @xml, $self->_make_tag_and_attribs('originalText'),"\n"  );
    push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref ),"\n"  );
    push( @xml, $self->_make_tag_and_attribs('/originalText'),"\n"  );
    push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('low','nullFlavor','UNK'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('high','nullFlavor','UNK'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );

    push( @xml, $self->_make_tag_and_attribs('entryRelationship','typeCode','REFR'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('observation',
                'classCode','OBS',
                'moodCode', 'EVN'),"\n"
        );
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.37'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('code',
                  'code', '33999-4',
                  'codeSystem', '2.16.840.1.113883.6.1',
                  'displayName','Status' ),
                "\n" );
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('value','xsi:type','CE'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );
  }
  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_section_footer();
}

##############################
# Method:  _make_alert_entry_end
# Purpose: Generate the end of an XML <entry> node for the alerts section of the CCD
# Params:  0: Scalar reference to self
# Returns: Array of generated XML nodes, from </observation> within <entryRelationship>, through </entry>
##############################
sub _make_alert_entry_end {
  my $self = shift;

  return (
    $self->_make_tag_and_attribs('/observation'),"\n",
    $self->_make_tag_and_attribs('/entryRelationship'),"\n",
    $self->_make_tag_and_attribs('/act'),"\n",
    $self->_make_tag_and_attribs('/entry'),"\n",
  );
}

##############################
# Method:  _make_alert_entry_start
# Purpose: Generate the start of an XML <entry> node for the alerts section of the CCD
# Params:  0: Scalar reference to self
#          1: Optional scalar nullFlavor attribute value. Defaults to 'UNK'
# Returns: Array of generated XML nodes, down to <id> within <entryRelationship>
##############################
sub _make_alert_entry_start {
  my ($self, $nullFlavor_value) = @_;

  $nullFlavor_value ||= 'UNK';

  return (
    $self->_make_tag_and_attribs('entry','typeCode','DRIV'),"\n",
    $self->_make_tag_and_attribs('act','classCode','ACT','moodCode','EVN'),"\n",
    $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.27'),"\n",
    $self->_make_fulltag_and_attribs('id','root',$self->_get_uuid()),"\n",
    $self->_make_fulltag_and_attribs('code','nullFlavor','NA'),"\n",
    $self->_make_fulltag_and_attribs('statusCode','code','active'),"\n",
    $self->_make_tag_and_attribs( 'effectiveTime'),"\n",
    $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', $nullFlavor_value),"\n",
    $self->_make_tag_and_attribs( '/effectiveTime'),"\n",
    $self->_make_tag_and_attribs( 'entryRelationship','typeCode','SUBJ'),"\n",
    $self->_make_tag_and_attribs( 'observation','classCode','OBS','moodCode','EVN'),"\n",
    $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.18'),"\n",
    $self->_make_fulltag_and_attribs('id','root',$self->_get_uuid()),"\n",
  );
}

##############################
# Method:  _make_alerts
# Purpose: Generate the XML for the alerts Section of the CCD
# Params:  0: Scalar reference to self
#          1: Hash of discrete override values
#          2: Xpath information
#          3: Object for xpath
# Returns: XML tag scalar
##############################
sub _make_alerts {
	my ( $self, $overides, $xpaths, $xpathobj) = @_;
  my @xml;

  $self->_make_section_header('ALERTS');
  $self->_make_text_table_header('ALERTS');

  my ( @context, @drugid, @druginfo, @drugstatus, @drugname, @drugcmt, @drugdate);
  foreach my $key (sort keys %{$xpaths->{'alert'}}) {
  	my $xmlpath = $xpaths->{'alert'}->{$key}->{'xmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context);
		foreach my $nn (@{$nodeset}){
		  push @drugid, $nn->string_value;
		}

		## @druginfo contains one @list for each row
		## @list positions
		##   0 - name of drug
		##   1 - date entered
		##   2 - user entered
		##   3 - comment
		##   4 - reaction
		##   5 - severity
		##   6 - source
		##   7 - previous visit number
		##   8 - rxnorm code
		##   9 - rxnorm description
		##  10  - ndc code
		##  11 - allergy drug id
		##  12 - entered name
		##  13 - entered drug id
		##  14 - vendor
		##  15 - vendor oid
		if ($key eq '_01a') {  # Active current medications only
    	my $xmlpath = $xpaths->{'alert'}->{$key}->{'descxmladdress'};
    	my $nodeset = $xpathobj->find($xmlpath,@context);
  		foreach my $nn (@{$nodeset}){
  	    my @list = split(/\n/,$nn->string_value);
  	    push @druginfo, [ @list ];
  		}
  	}
    my $xmlpath = $xpaths->{'alert'}->{$key}->{'descxmladdress'};
  	$xmlpath .= '/@is_inactive';
  	my $nodeset = $xpathobj->find($xmlpath,@context);
		foreach my $nn (@{$nodeset}){
			my $status = $nn->string_value =~ /\S/  ? 'Inactive' : 'Active';
		  push @drugstatus, $status;
		}
  } # end foreach

  my ( @rows, $cnt );
  my $rowtotal = $#drugid;
  if ($rowtotal < 0) {
    push @rows, [ 'noallergies|No Known Allergies', '&#160;', '&#160;', '&#160;', '&#160;' ];
  } else {
    for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
      push @rows, [ "alg-$cnt|".$druginfo[$cnt][0], "reac-$cnt|".$druginfo[$cnt][4], "sev-$cnt|".$druginfo[$cnt][5], "comm-$cnt|".$druginfo[$cnt][3],"cstat-$cnt|".$drugstatus[$cnt] ];
    }
  }

  $self->_make_text_table_body('ALERTS',\@rows);

  if ($rowtotal < 0) {
    push( @xml,
      $self->_make_alert_entry_start('NA'),
      $self->_make_fulltag_and_attribs('code', 'code', '420134006', 'codeSystem', '2.16.840.1.113883.6.96', 'displayName', 'Propensity to adverse reactions (disorder)', 'codeSystemName', 'SNOMED CT'), "\n",
      $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n",
      $self->_make_tag_and_attribs('effectiveTime'),"\n",
      $self->_make_fulltag_and_attribs('low','nullFlavor','UNK'),"\n",
      $self->_make_tag_and_attribs('/effectiveTime'),"\n",
  	  $self->_make_tag_and_attribs('value',
  		  'xsi:type','CD',
  		  'code','160244002',
  		  'codeSystem','2.16.840.1.113883.6.96',
  		  'displayName','No Known Allergies', 'codeSystemName', 'SNOMED CT'),"\n",
  		$self->_make_tag_and_attribs('originalText'), "\n",
  		$self->_make_fulltag_and_attribs('reference','value', '#noallergies'), "\n",
  		$self->_make_tag_and_attribs( '/originalText'),"\n",
  		$self->_make_tag_and_attribs( '/value'), "\n",
      $self->_make_alert_entry_end(),
    );
  }

  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
    push( @xml, $self->_make_alert_entry_start() );
    push( @xml, $self->_make_fulltag_and_attribs('code', 'code', '420134006',
               'codeSystem', '2.16.840.1.113883.6.96',
               'displayName', 'Propensity to adverse reactions (disorder)',
               'codeSystemName', 'SNOMED CT'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );

  	my $dcode = $drugid[$cnt] =~ /ft/i ? '419199007' : '416098002' ;
  	my $dname = $drugid[$cnt] =~ /ft/i ? 'Allergy to substance' : 'Drug Allergy' ;
  	push( @xml, $self->_make_fulltag_and_attribs('value',
  		'xsi:type','CD',
  		'code',$dcode,
  		'codeSystem','2.16.840.1.113883.6.96',
  		'displayName',$dname),"\n" );

    push( @xml, $self->_make_tag_and_attribs( 'participant','typeCode','CSM'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'participantRole','classCode','MANU'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'playingEntity','classCode','MMAT'),"\n" );

    my $ref = '#alg-'.$cnt;
  	if ( !$druginfo[$cnt][8] || $drugid[$cnt] =~ /ft/i ) {
  		push( @xml, $self->_make_tag_and_attribs('code'),"\n" );
  		push( @xml, $self->_make_tag_and_attribs('originalText') );
  		push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );
  		push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );
  		push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );
  		push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]));
  	} else {
  		push ( @xml, $self->_make_tag_and_attribs('code',
				  'code'          , $druginfo[$cnt][8],
				  'codeSystemName', 'RXNORM',
				  'codeSystem'    , RXNORM_OID,
				  'displayName'   , $druginfo[$cnt][9]
				  ),"\n"
			);
			push( @xml, $self->_make_tag( 'originalText',$druginfo[$cnt][12] || $druginfo[$cnt][0] ) );
			push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );
			push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][9] ) );  		
  	}

    push( @xml, $self->_make_tag_and_attribs( '/playingEntity'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/participantRole'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/participant'),"\n" );

    # reactions
    if ($druginfo[$cnt][4]) {
      push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','MFST'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( 'observation',
                              'classCode','OBS',
                              'moodCode','EVN'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.54'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('code','code','ASSERTION','codeSystem','2.16.840.1.113883.5.4'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('effectiveTime'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('low','nullFlavor','UNK'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('high','nullFlavor','UNK'),"\n" );
      push( @xml, $self->_make_tag_and_attribs('/effectiveTime'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('value',
                       'xsi:type','CD'),"\n" );
      my $reaction = '#reac-'.$cnt;
      push( @xml, $self->_make_tag_and_attribs('originalText') );
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$reaction) );
      push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/value'),"\n" );

      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    }  	# end reactions
    # severity
    if ($druginfo[$cnt][5]) {
      push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','SUBJ','inversionInd','true'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( 'observation',
                              'classCode','OBS',
                              'moodCode','EVN'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.55'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.1'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('code','code','SEV','displayName','Severity',
                                                   'codeSystem','2.16.840.1.113883.5.4',
                                                   'codeSystemName','ActCode'),"\n" );
      my $severity= '#sev-'.$cnt;
      push( @xml, $self->_make_tag_and_attribs('text') );
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$severity) );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      my $sevcode = uc(substr($druginfo[$cnt][5],0,1,));
      push( @xml,$self->_make_fulltag_and_attribs('value',
                       'xsi:type','CD','code',$sevcode,
                       'codeSystem','2.16.840.1.113883.5.1063',
                       'codeSystemName','ObservationValue'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    }  	# end severity
    # status
    push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','REFR','inversionInd','false'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'observation',
                            'classCode','OBS',
                            'moodCode','EVN'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.39'),"\n" );
    # push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.57'),"\n" );
    # push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.55'),"\n" );
    # push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.1.1'),"\n" );
    push( @xml,$self->_make_fulltag_and_attribs('code',
                          'code','33999-4',
                          'codeSystem','2.16.840.1.113883.6.1',
                          'codeSystemName','LOINC',
                          'displayName','Status'),"\n" );
    my $stat = 'cstat-'.$cnt;
    push( @xml, $self->_make_tag_and_attribs( 'text') );
    push( @xml, $self->_make_fulltag_and_attribs( 'reference','value',$stat) );
    push( @xml, $self->_make_tag_and_attribs( '/text') ,"\n");
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('value', 'xsi:type','CD',
                                   'code','55561003',
                                   'displayName','Active',
                                   'codeSystem','2.16.840.1.113883.6.96',
                                   'codeSystemName','SNOMED CT') ,"\n" );

    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    # end of status
    # comments
    if ($druginfo[$cnt][3]) {
      push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','SUBJ','inversionInd','true'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( 'act',
                              'classCode','ACT',
                              'moodCode','EVN'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.40'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.2'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('code','code','48767-8','displayName','Annotation Comment',
                                                   'codeSystem','2.16.840.1.113883.6.1',
                                                   'codeSystemName','LOINC'),"\n" );
      my $comment = '#comm-'.$cnt;
      push( @xml, $self->_make_tag_and_attribs('text') );
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$comment) );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    }  	# end comments

    push( @xml, $self->_make_alert_entry_end() );
  }

  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_section_footer();
}

##############################
# Method:  _make_hdr_author
# Purpose: Generate an XML block for the header section of author
#          The author element represents the humans and/or machines that authored the document.
# Params:  0: Scalar reference to self
#          1: Scalar to patient hash
# Returns: Tag block XML scalar
##############################
sub _make_hdr_author {
  my ( $self,$pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('author'),"\n"
      );
  my $offset= IBEX::Time::utc_offset();
  $offset .= '00';
  $offset = sprintf("%05d", $offset);
  push(
        @xml,
          $self->_make_fulltag_and_attribs('time',
               'value', IBEX::Time::timestamp().$offset ) ,"\n"
      );
  push( @xml, $self->_make_tag_and_attribs('assignedAuthor'),"\n" );
  my $rootid = $self->_get_uuid();
  push( @xml, $self->_make_fulltag_and_attribs('id', 'root', $rootid),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );

  push( @xml, $self->_make_tag_and_attribs('assignedPerson'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('name'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('given'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('family'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/name'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/assignedPerson'),"\n" );
  push(
        @xml,
          $self->_make_tag_and_attribs('representedOrganization'),"\n"
      );

  push(
        @xml,
          $self->_make_tag_and_attribs('id',
             'root',$self->{'orgid'})
      );
  push( @xml, $self->_make_tag_and_attribs( '/id'),"\n" );

  push(
        @xml,
          $self->_make_tag('name', $self->{'org'}->{'name'})
      );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/representedOrganization'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/assignedAuthor'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/author'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );

}
##############################
# Method:  _make_block_and_attribs
# Purpose: Generate an XML block (tags with child tags) scalar (which
#          optionally contains one or more name="value" pairs within it)
# Params:  0: Scalar reference to self
#          1: No escape flag (if set, the value is not escaped)
#          2: Tag name
#          3: Tag value
#          4+: List of name, value pairs of attributes
# Returns: Tag block XML scalar
##############################
sub _make_block_and_attribs {
  my $self     = shift;
  my $noescape = shift;
  my $name     = shift;
  my $value    = shift;

  return
    join( '',
          $self->_make_tag_and_attribs( $name, @_ ),
          ( $noescape ? $value : $self->_escape( $value ) ), "</$name>\n" );
}
##############################
# Method:  _make_ccd_body
# Purpose: Generate XML for ccd document body
# Params:  0: Scalar reference to self
#          1: Scalar reference to Patient hash
#          2: Xpath information
#          3: Scalar reference to the chart xml
# Returns: Documents and forms XML scalar
##############################
sub _make_ccd_body  {
  my ( $self, $pat, $xp ) = @_;
  my $sql;
  my %sections;

	my $results  = [];
	$sql = "SELECT id,description,xmladdress,descxmladdress,datexmladdress,dtype,ccdsection
	          FROM cli where ccdsection <> ''";
  eval{ $results = $self->{'db'}->exec_sql($sql)};
  if ( $@ ) {
    print STDERR __PACKAGE__."::_make_ccd_body() $@".(caller())[0]."\r\n";
  }

  foreach ( @{$results} ) {
        	$sections{$_->{'ccdsection'}}{$_->{'id'}} = $_;
  }

  my %overides;
  my $intidvalue = $OPTIONS->{overrideintid}->{val};
  $sql = "select id,overide FROM clif WHERE overide > '' AND $intidvalue = 'Y'";

	$results  = [];
  eval{ $results = $self->{'db'}->exec_sql($sql)};
  if ( $@ ) {
    print STDERR __PACKAGE__."::_make_ccd_body() $@".(caller())[0]."\r\n";
  }

  foreach ( @{$results} ) {
      $overides{ $_->{ id } } = $_->{ overide };
  }

  my ( @xml);
  push(
        @xml,
           '<!-- ',"\n",
           '********************************************************',"\n",
           ' CDA Body ',"\n",
           '********************************************************',"\n",
           '-->',"\n",
       );

  push( @xml, $self->_make_tag_and_attribs( 'component'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( 'structuredBody'),"\n" );


  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_purpose();
  $self->_make_advanceDirectives(\%overides,\%sections,$xp);

  ## If problem list is enabled for this site then add problem list to CCD
  ##
  my $org = IBEX::Org->new( $pat->{ 'site'} );
  if ( $org->get_org_option( IBEX::OrgOptions::PROBLEM_LIST() ) eq 'Y' ) {
    ## make_problemlist section
    ##
    my $ibex_db = IBEX::DB->create( 'ibex' );
    push( @{ $self->{ 'XML' } }, @{ $self->_make_problemlist( 'ibex' => $pat->{ 'ibex' } , 'site' => $pat->{ 'site' }, 'dbh' => $ibex_db ) } );
  }

  $self->_make_alerts(\%overides,\%sections,$xp);
  $self->_make_medications($pat,\%overides,\%sections,$xp);
  $self->_make_vitalSigns(\%sections,$xp);
  $self->_make_results($pat);
  $self->_make_procedures($pat);

  @xml = ();

  push( @xml, $self->_make_tag_and_attribs( '/structuredBody'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );
}
##############################
# Method:  _make_ccd_header
# Purpose: Generate XML for ccd docment
# Params:  0: Scalar reference to self
#          1: Scalar reference to Patient hash
# Returns: Documents and forms XML scalar
##############################
sub _make_ccd_header {
  my ( $self, $pat) = @_;
  my ( @xml);
  push(
        @xml,
           '<!-- ',"\n",
           '********************************************************',"\n",
           ' CDA Header ',"\n",
           '********************************************************',"\n",
           '-->',"\n",
       );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('realmCode',
              'code','US',),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('typeId',
              'root','2.16.840.1.113883.1.3',
              'extension','POCD_HD000040'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',
              'root','2.16.840.1.113883.10.20.1'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',
              'root','2.16.840.1.113883.10.20.2'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',
              'root','2.16.840.1.113883.10.20.3'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',
              'root','1.3.6.1.4.1.19376.1.5.3.1.1.1'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',
              'root','2.16.840.1.113883.3.88.11.32.1'),"\n"
      );

  my $rootid = $self->_get_uuid();

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
              'root',$rootid)  ,"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('code',
              'code','34133-9',
              'codeSystem','2.16.840.1.113883.6.1',
              'codeSystemName','LOINC',
              'displayName','Summarization of episode note'),"\n"
      );
  push(
        @xml,
          $self->_make_tag('title',
              $self->{'org'}->{'name'}.' Continuity of Care Document'),
      );
  ### add timezone to effectiveTime - length of 5 needed to account for the sign
  my $offset= IBEX::Time::utc_offset();
  $offset .= '00';
  $offset = sprintf("%05d", $offset);

  my $confidential_code = $self->_get_domain_codes('confidentiality_code');

  push(
        @xml,
          $self->_make_fulltag_and_attribs('effectiveTime', 'value',
              IBEX::Time::timestamp().$offset ),"\n"
      );

  ## codes for confidentiality - N=normal R=restricted
  ##
  push(
        @xml,
          $self->_make_fulltag_and_attribs('confidentialityCode',
             'code', $confidential_code->{'code'},
             'displayName', $confidential_code->{'display'},
             'codeSystem',$confidential_code->{'oidcodesystem'},
             'codeSystemName',$confidential_code->{'codesystemname'}),"\n"
      );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('languageCode',
             'code', 'en-US'),"\n"
      );

  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_hdr_recordTarget($pat);
  $self->_make_hdr_author($pat);
  $self->_make_hdr_informant();
  $self->_make_hdr_custodian();
  $self->_make_hdr_legalAuthenticator();
  $self->_make_hdr_documentationOf($pat);
}

#######################
# Method:  _make_hdr_custodian
# Purpose: Generate an XML block for the header section of custodian
#          The custodian element represents the organization that is in charge of maintaining the document.
# Params:  0: Scalar reference to self
#          1: scalar reference to patient hash
# Returns: Tag block XML scalar
#######################
sub _make_hdr_custodian {
  my ( $self,$pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('custodian'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('assignedCustodian'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('representedCustodianOrganization'),"\n"
      );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'root',$self->{'orgid'}),"\n"
      );
  push(
        @xml,
          $self->_make_tag('name', $self->{'org'}->{'name'})
      );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'ASKU'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'ASKU'),"\n" );

  push( @xml, $self->_make_tag_and_attribs( '/representedCustodianOrganization'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/assignedCustodian'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/custodian'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );

}
######################
# Method:  _make_hdr_documentationOf
# Purpose: Generate an XML block for the header section of documentationOf
#          These elements describe the encounter during which the subject was seen
#          and may include a code to describe the encounter as well as identifying
#          the provider, location, time.
# Params:  0:  Scalar reference to self
#          1:  Scalar reference to patient hash
# Returns: Tag block XML scalar
######################
sub _make_hdr_documentationOf {
  my ( $self, $pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('documentationOf'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('serviceEvent',
             'classCode','PCPR'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('effectiveTime'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('low',
             'value',$pat->{'ibex'}),"\n"
      );
  my $highvalue = $pat->{'exitdate'} ? $pat->{'exitdate'} : IBEX::Time::timestamp();
  push(
        @xml,
          $self->_make_fulltag_and_attribs('high',
             'value',$highvalue),"\n"
      );
  push( @xml,$self->_make_tag_and_attribs('/effectiveTime'),"\n" );
  push(
        @xml,
          $self->_make_tag_and_attribs('performer',
               'typeCode', 'PRF'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('assignedEntity'),"\n"
      );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'root',$self->{'orgid'}),"\n"
      );

  push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );

  push(
        @xml,
          $self->_make_tag_and_attribs('representedOrganization'),"\n"
      );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'root',$self->{'orgid'}),"\n"
      );
  push(
        @xml,
          $self->_make_tag('name', $self->{'org'}->{'name'})
      );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" );

  push( @xml, $self->_make_tag_and_attribs( '/representedOrganization'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/assignedEntity'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/performer'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/serviceEvent'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/documentationOf'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );
}

########################
# Method:  _make_fulltag_and_attribs
# Purpose: Generate an XML tag scalar (which optionally contains one or more
#          name="value" pairs within it)
# Params:  0: Scalar reference to self
#          1: Scalar of Tag name
#          2+: List of attribute names and values
# Returns: Tag and attributes XML scalar
########################
sub _make_fulltag_and_attribs {
  my $self = shift;
  my $name = shift;
  my ( $ix, @att );

  unless ( @_ % 2 ) {
    for ( $ix = 0; $ix < @_; $ix += 2 ) {
      last unless $_[$ix] =~ /\S/;

      my $value = $_[ $ix + 1 ];
      $value =~ s/\s+$//;

      push( @att,
            join( '', $_[$ix], '="', $self->_escape_attrib( $value ), '"' ) );
    }
  }

  return ( '<' . join( ' ', $name, @att ) . "/>" );
}

#############################
# Method:  _make_functionalStatus
# Purpose: Generate the XML for the Functional Status Section of the CCD
# Params:  0: Scalar reference to self
# Returns: XML tag scalar
#############################
sub _make_functionalStatus {
	my ( $self ) = @_;
  my @xml;

  $self->_make_section_header('FUNCTIONALSTATUS');
  $self->_make_text_table_header('FUNCTIONALSTATUS');

  my @rows;
  $self->_make_text_table_body('FUNCTIONALSTATUS',\@rows);

  my @xml;
  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_section_footer();
}

#############################
# Method:  _make_hdr_informat
# Purpose: Generate an XML block for the header section of informant
#          The informant element represents person, organization or reference for the
#          information source of the document.
# Params:  0:  Scalar reference to self
#          1:  Scalar reference to Patient hash
# Returns: Tag block XML scalar
#############################
sub _make_hdr_informant {
  my ( $self,$pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('informant'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('assignedEntity'),"\n"
      );
  push( @xml, $self->_make_fulltag_and_attribs('id','nullFlavor','NA'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );

  push( @xml, $self->_make_tag_and_attribs('assignedPerson'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('name'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('given'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('family'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/name'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/assignedPerson'),"\n" );
  push(
        @xml,
          $self->_make_tag_and_attribs('representedOrganization'),"\n"
      );

  push(
        @xml,
          $self->_make_tag_and_attribs('id',
             'root',$self->{'orgid'})
      );
  push( @xml, $self->_make_tag_and_attribs( '/id'),"\n" );

  push(
        @xml,
          $self->_make_tag('name', $self->{'org'}->{'name'})
      );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/representedOrganization'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/assignedEntity'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/informant'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );

}

#############################
# Method:  _make_hdr_legalAuthenticator
# Purpose: Generate an XML block for the header section of legalAuthenticator
#          This element declares the entity that is legally empowered to authenticate
#          the contents of the document. This entity must be an individual and cannot
#          be an organization or institution.
# Params:  0:  Scalar reference to self
#          1:  Scalar reference to patient hash
# Returns: Tag block XML scalar
#############################
sub _make_hdr_legalAuthenticator {
  my ( $self,$pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('legalAuthenticator '),"\n"
      );
  push( @xml, $self->_make_fulltag_and_attribs('time','value', IBEX::Time::timestamp()), "\n" );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('signatureCode',
             'code','U'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('assignedEntity'),"\n"
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'nullFlavor','NI'),"\n"
      );
  push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );
  push(
        @xml,
          $self->_make_tag_and_attribs('assignedPerson'),"\n"
      );

  push( @xml, $self->_make_tag_and_attribs('name'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('given'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('family'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/name'),"\n" );
  push(
        @xml,
          $self->_make_tag_and_attribs('/assignedPerson'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('representedOrganization'),"\n"
      );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'root',$self->{'orgid'}),"\n"
      );
  push( @xml, $self->_make_tag('name') );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" );

  push( @xml, $self->_make_tag_and_attribs( '/representedOrganization'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/assignedEntity'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/legalAuthenticator '),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );

}

##############################
# Method:  _make_medication_entry_end
# Purpose: Generate the end of an XML <entry> node for the medications section of the CCD
# Params:  0: Scalar reference to self
# Returns: Array of generated XML nodes, from </manufacturedMaterial> within <manufacturedProduct>, through </entry>
##############################
sub _make_medication_entry_end {
  my $self = shift;

  return (
    $self->_make_tag_and_attribs( '/manufacturedMaterial'),"\n",
    $self->_make_tag_and_attribs( '/manufacturedProduct'),"\n",
    $self->_make_tag_and_attribs( '/consumable'),"\n",
    $self->_make_tag_and_attribs( '/substanceAdministration'),"\n",
    $self->_make_tag_and_attribs( '/entry'),"\n",
  );
}

##############################
# Method:  _make_medication_entry_start
# Purpose: Generate the start of an XML <entry> node for the medications section of the CCD
# Params:  0: Scalar reference to self
# Returns: Array of generated XML nodes, down to <id> within <entryRelationship>
##############################
sub _make_medication_entry_start {
  my $self = shift;

  return (
    $self->_make_tag_and_attribs('entry','typeCode','DRIV'),"\n",
    $self->_make_tag_and_attribs('substanceAdministration','classCode','SBADM','moodCode','EVN'),"\n",
    $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.24','assigningAuthorityName','CCD'),"\n",
    $self->_make_fulltag_and_attribs('id','root',$self->_get_uuid()),"\n",
  );
}

#############################
# Method:  _make_medications
# Purpose: Generate the XML for the Medications Section of the CCD
# Params:  0: Scalar reference to self
#          1: Scalar reference to Patient information hash
#          2: Scalar reference to Hash of discrete override values
#          3: Scalar reference to Xpath information
#          4: Scalar reference to Object for xpath
# Returns: XML tag scalar
#############################
sub _make_medications {
	my ( $self, $pat, $overides, $xpaths, $xpathobj) = @_;
  my @xml;

  $self->_make_section_header('MEDICATIONS');
  $self->_make_text_table_header('MEDICATIONS');

  my ( @druginfo, @context, @drugid, @drugtext, @drugstatus, @drugdate,  @date);
  foreach my $key (sort keys %{$xpaths->{'medications'}}) {
  	my $xmlpath = $xpaths->{'medications'}->{$key}->{'xmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context);
		foreach my $nn (@{$nodeset}){
		  push @drugid, $nn->string_value;
		}
  		## @druginfo contains one @list for each row
  		## @list positions
  		##   0 - name of drug
  		##   1 - date entered
  		##   2 - user entered
  		##   3 - is multidrug component
  		##   4 - comment
  		##   5 - dose (qty)
  		##   6 - unit
  		##   7 - route
  		##   8 - schedule
  		##   9 - last taken
  		##  10 - recon status
  		##  11 - recon note
  		##  12 - rxnorm code
  		##  13 - rxnorm description
  		##  14 - ndc code
  		##  15 - entered name
  		##  16 - entered drug id
  		##  17 - vendor
  		##  18 - vendor oid
  		##  19 - doseform
  		##
		if ($key eq '_05a') {  # Active current medications only
    	my $xmlpath = $xpaths->{'medications'}->{$key}->{'descxmladdress'};
    	my $nodeset = $xpathobj->find($xmlpath,@context);
  		foreach my $nn (@{$nodeset}){
  	    my @list = split(/\n/,$nn->string_value);
  	    push @druginfo, [ @list ];
  	    my $textline = $list[5].' '.$list[6].' '.$list[7].' '.$list[8].' '.$list[4];
  			my $text = ($textline =~ /\s/) ? $textline : '' ;
  		  push @drugtext, $text;
  		}
  	}
    my $xmlpath = $xpaths->{'medications'}->{$key}->{'descxmladdress'};
  	$xmlpath .= '/@is_inactive';
  	my $nodeset = $xpathobj->find($xmlpath,@context);
		foreach my $nn (@{$nodeset}){
			my $status = $nn->string_value =~ /\S/  ? 'Inactive' : 'Active';
		  push @drugstatus, $status;
		}
    my $xmlpath = $xpaths->{'medications'}->{$key}->{'datexmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context);
		foreach my $nn (@{$nodeset}){
			my $date = $nn->string_value;
			push @date, $date;
			my $datestr = ($date =~ /\d+/) ? IBEX::Time::date2str($date,1) : '&#160;' ;
		  push @drugdate, $datestr;
		}

  } # end foreach

  my ( @rows, $cnt );
  my $rowtotal = $#drugid;
  if ($rowtotal < 0) {
    push @rows, [ 'nomeds|No Known Medications', '&#160;', '&#160;','&#160;' ];
  } else {
    for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
     push @rows, [ "med-$cnt|".$druginfo[$cnt][0], $drugtext[$cnt], $drugdate[$cnt], "mstat-$cnt|".$drugstatus[$cnt] ];
    }
  }

  $self->_make_text_table_body('MEDICATIONS',\@rows);

  $self->_make_hdr_informant($pat);

  if ($rowtotal < 0) {
    push( @xml,
      $self->_make_medication_entry_start(),
      $self->_make_fulltag_and_attribs('code', 'code', '182904002', 'codeSystem', '2.16.840.1.113883.6.96', 'displayName', 'Drug Treatment Unknown', 'codeSystemName', 'SNOMED CT'), "\n",
      $self->_make_fulltag_and_attribs('statusCode', 'code', 'completed'), "\n",
      $self->_make_tag_and_attribs('consumable'), "\n",
      $self->_make_tag_and_attribs('manufacturedProduct'), "\n",
      $self->_make_fulltag_and_attribs('templateId', 'root', '2.16.840.1.113883.10.20.1.53', 'assigningAuthorityName', 'CCD'), "\n",
      $self->_make_tag_and_attribs('manufacturedMaterial'), "\n",
      $self->_make_tag_and_attribs('code'), "\n",
      $self->_make_tag_and_attribs('originalText'), "\n",
      $self->_make_fulltag_and_attribs('reference', 'value', '#nomeds'), "\n",
      $self->_make_tag_and_attribs('/originalText'), "\n",
      $self->_make_tag_and_attribs('/code'), "\n",
      $self->_make_medication_entry_end(),
    );
  }

  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
  	push @xml, $self->_make_medication_entry_start();
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );

    #EFFECTIVE - START/STOP TIME
    push( @xml, $self->_make_tag_and_attribs('effectiveTime', 'xsi:type','IVL_TS'), "\n");
    my $startdate = $date[$cnt] ? $date[$cnt].'00' : '';
    push( @xml, $self->_make_fulltag_and_attribs('low','value',$startdate) , "\n");
    push( @xml, $self->_make_fulltag_and_attribs('high','nullFlavor','UNK'), "\n");
    push( @xml, $self->_make_tag_and_attribs('/effectiveTime'), "\n");

    #EFFECTIVE - interval
    $self->{addschedtocomment} = '';
    if ($druginfo[$cnt][8]) {
      if ( SCHED_CODES->{$druginfo[$cnt][8]} ) {
        foreach my $list ( @{SCHED_CODES->{$druginfo[$cnt][8]}}) {
          push( @xml, $self->_make_tag_and_attribs( @{$list} ), "\n" );
        }
        if ($druginfo[$cnt][8] =~ /\,(\S+)$/i) {
        	if ($1 eq "PC") {
        		$self->{addtocomment} .= 'after meals ';
        	} elsif ($1 eq "AC") {
        		$self->{addtocomment} .= 'before meals ';
        	} elsif ($1 eq "WM") {
        		$self->{addtocomment} .= 'with meals ';
        	} elsif ($1 eq "PM") {
        		$self->{addtocomment} .= 'in the evening ';
        	} elsif ($1 eq "WA") {
        		$self->{addtocomment} .= 'while awake ';
        	}
        }
        if ($druginfo[$cnt][8] eq "Q4HWA") {
        	$self->{addtocomment} .= 'while awake ';
        }
      } else {
      	$self->{addtocomment} .= $self->{'sched_lookup'}->{$druginfo[$cnt][8]};
      }
    }

    if ($druginfo[$cnt][7]) {
    	my $routename = $self->{'route_lookup'}->{$druginfo[$cnt][7]}?$self->{'route_lookup'}->{$druginfo[$cnt][7]} : "UNK";
      push( @xml, $self->_make_fulltag_and_attribs( 'routeCode',
                   'code', $druginfo[$cnt][7],
                   'displayName',$routename,
                   'codeSystem','2.16.840.1.113883.5.112',
                   'codeSystemName','RouteOfAdministration'), "\n" );
    } else {
      push( @xml, $self->_make_fulltag_and_attribs( 'routeCode', 'code', 'UNK'),  "\n" );
    }

    if ($druginfo[$cnt][5]) {
    	push( @xml, $self->_make_fulltag_and_attribs( 'doseQuantity', 'value', $druginfo[$cnt][5] ), "\n" );
    }

    if ($druginfo[$cnt][6]) {
    	my $displayname = $self->{'unit_lookup'}->{$druginfo[$cnt][6]} || "UNK";
    	push( @xml, $self->_make_fulltag_and_attribs( 'administrationUnitCode',
                         'code', $druginfo[$cnt][6],
                         'codeSystem', '2.16.840.1.113883.6.96',
                         'displayName',$displayname), "\n"
          );
    }

    push( @xml, $self->_make_tag_and_attribs( 'consumable' ), "\n" );
    push( @xml, $self->_make_tag_and_attribs( 'manufacturedProduct' ), "\n" );

    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.53'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'manufacturedMaterial' ), "\n" );

    ## only using freetext drugs
    ##
    my $ref = '#med-'.$cnt;
    if ( !$druginfo[$cnt][12] || $drugid[$cnt] =~ /ft/i ) {
   		push( @xml, $self->_make_tag_and_attribs('code'),"\n" );
    } else {
		 	push ( @xml, $self->_make_tag_and_attribs('code',
							  'code'          , $druginfo[$cnt][12],
							  'codeSystemName', 'RXNORM',
							  'codeSystem'    , $self->_get_codesystem_oid(),
							  'displayName'   , $druginfo[$cnt][13]
							  ),"\n"
		 	);	
	  }		

    push( @xml, $self->_make_tag_and_attribs('originalText'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('reference','value',$ref),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/reference'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );
    if ( $druginfo[$cnt][14] ) {
    	push ( @xml, $self->_make_fulltag_and_attribs('translation',
	    					'code'          , $druginfo[$cnt][14],
	    					'codeSystemName', 'NDC',
	    					'codeSystem'    , NDC_OID,
								'displayName'   , $druginfo[$cnt][0]
								),"\n"
			);
    }
    push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );
    push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]) );
    push( @xml, $self->_make_tag_and_attribs( '/manufacturedMaterial' ), "\n" );
    push( @xml, $self->_make_tag_and_attribs( '/manufacturedProduct' ), "\n" );
    push( @xml, $self->_make_tag_and_attribs( '/consumable' ), "\n" );

    # med status
    push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','REFR'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'observation',
                            'classCode','OBS',
                            'moodCode','EVN'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.47'),"\n" );
    push( @xml,$self->_make_fulltag_and_attribs('code',
                          'code','33999-4',
                          'codeSystem','2.16.840.1.113883.6.1',
                          'codeSystemName','LOINC',
                          'displayName','Status'),"\n" );
  
    my $stat = 'mstat-'.$cnt;
    push( @xml, $self->_make_tag_and_attribs( 'text') );
    push( @xml, $self->_make_fulltag_and_attribs( 'reference','value',$stat) );
    push( @xml, $self->_make_tag_and_attribs( '/text') ,"\n");
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    
    my $statuscode =  $drugstatus[$cnt] eq 'Inactive' ? '73425007' : '55561003' ;
    push( @xml, $self->_make_fulltag_and_attribs('value', 'xsi:type','CE',
                                   'code',$statuscode,
                                   'displayName',$drugstatus[$cnt],
                                   'codeSystem','2.16.840.1.113883.6.96',
                                   'codeSystemName','SNOMED CT') ,"\n" );

    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    # end of status
    
    if ($self->{'addtocomment'}) {
      push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','COMP'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( 'sequenceNumber','value',$self->{'addtocomment'}));
      push( @xml, $self->_make_tag_and_attribs( '/sequenceNumber',$self->{'addtocomment'}));
      push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
    }

    if ( $druginfo[$cnt][4] ){
      push( @xml, $self->_make_tag_and_attribs( 'precondition' ), "\n" );
      push( @xml, $self->_make_tag_and_attribs( 'criterion' ), "\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'code',
                  'code','ASSERTION',
                  'codeSystem','2.16.840.1.113883.5.4'
                  ), "\n"
          );
      my $precond = '#precon-'.$cnt;
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$precond),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );

      push( @xml, $self->_make_tag_and_attribs( '/criterion' ), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/precondition' ), "\n" );
    }

    push( @xml, $self->_make_tag_and_attribs( '/substanceAdministration'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );
  }

  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_section_footer();
}


#############################
# Method:  _make_hdr_recordTarget
# Purpose: Generate the XML for the recordTarget.
#          The recordTarget represents the person to whom chart this document belongs.
# Params:  0: Scalar reference to self
#          1: Scalar reference to Patient hash
# Returns: XML tag scalar
#############################
sub _make_hdr_recordTarget {
  my ( $self,$pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('recordTarget'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('patientRole'),"\n"
      );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'extension', $pat->{'medrec'},
             'root',$self->{'orgid'}),"\n"
      );
  if ($pat->{'addr1'}) {
    push( @xml, $self->_make_tag_and_attribs('addr'),"\n" );
    push( @xml, $self->_make_tag('streetAddressLine',$pat->{'addr1'}) );
    if ($pat->{'addr2'}){
    	push( @xml, $self->_make_tag('streetAddressLine',$pat->{'addr2'}) );
    }
   	push( @xml, $self->_make_tag('city',$pat->{'city'}) );
   	push( @xml, $self->_make_tag('state',$pat->{'state'}) );
   	push( @xml, $self->_make_tag('postalCode',$pat->{'zip'}) );
    push( @xml, $self->_make_tag_and_attribs('/addr'),"\n" );
  } else {
  	push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" );
  }
  if ($pat->{'h_phone'}) {
  	push( @xml, $self->_make_fulltag_and_attribs('telecom', 'value', 'tel:'.$pat->{'h_phone'}),"\n");
  } else {
    push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );
  }

  push(
        @xml,
          $self->_make_tag_and_attribs('patient'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('name'),"\n"
      );
  push(
        @xml,
          $self->_make_tag('given', $pat->{'fname'})
      );
  push(
        @xml,
          $self->_make_tag('family', $pat->{'lname'})
      );
  if ($pat->{'suffix'}) {
    push(
         @xml,
           $self->_make_tag('suffix', $pat->{'suffix'})
       );
  }
  push( @xml, $self->_make_tag_and_attribs( '/name'),"\n" );
  if (  $pat->{'gender'} ) {
    push(
          @xml,
            $self->_make_fulltag_and_attribs('administrativeGenderCode',
               'code', $pat->{'gender'},
               'codeSystem','2.16.840.1.113883.5.1'),"\n"
        );
  }
  if (  $pat->{'dob'} ) {
    push(
          @xml,
            $self->_make_fulltag_and_attribs('birthTime',
               'value', $pat->{'dob'} ),"\n"
        ),
  }

  push( @xml, $self->_make_tag_and_attribs('/patient'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('providerOrganization'),"\n" );

  push(
        @xml,
          $self->_make_fulltag_and_attribs('id',
             'root',$self->{'orgid'}),"\n"
      );
  push(
        @xml,
          $self->_make_tag('name', $self->{'org'}->{'name'})
      );
  push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n"  );
  push( @xml, $self->_make_fulltag_and_attribs('addr'),"\n");
  push( @xml, $self->_make_tag_and_attribs( '/providerOrganization'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/patientRole'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/recordTarget'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );
}

##############################
# Method:  _make_problemlist_entry_end
# Purpose: Generate the end of an XML <entry> node for the problem list section of the CCD
# Params:  0: Scalar reference to self
# Returns: Array of generated XML nodes, from </observation> within <entryRelationship>, through </entry>
##############################
sub _make_problemlist_entry_end {
  my $self = shift;

  return (
    $self->_make_tag_and_attribs('/observation'),"\n",
    $self->_make_tag_and_attribs('/entryRelationship'),"\n",
    $self->_make_tag_and_attribs('/act'),"\n",
    $self->_make_tag_and_attribs('/entry'),"\n",
  );
}

##############################
# Method:  _make_problemlist_entry_start
# Purpose: Generate the start of an XML <entry> node for the problem list section of the CCD
# Params:  0: Scalar reference to self
# Returns: Array of generated XML nodes, down to <templateId> within <entryRelationship>
##############################
sub _make_problemlist_entry_start {
  my $self = shift;

  return (
    $self->_make_tag_and_attribs( 'entry', 'typeCode', 'DRIV' ),"\n",
    $self->_make_tag_and_attribs( 'act', 'classCode', 'ACT', 'moodCode', 'EVN' ), "\n",
    $self->_make_fulltag_and_attribs( 'templateId', 'root', '2.16.840.1.113883.3.88.11.83.7','assigningAuthorityName','HITSP C83' ), "\n",
    $self->_make_fulltag_and_attribs( 'templateId', 'root', '2.16.840.1.113883.10.20.1.27','assigningAuthorityName','CCD' ), "\n",
    $self->_make_fulltag_and_attribs( 'templateId', 'root', '1.3.6.1.4.1.19376.1.5.3.1.4.5.1','assigningAuthorityName','IHE PCC' ), "\n",
    $self->_make_fulltag_and_attribs( 'templateId', 'root', '1.3.6.1.4.1.19376.1.5.3.1.4.5.2','assigningAuthorityName','IHE PCC' ), "\n",
    $self->_make_fulltag_and_attribs( 'id', 'root', $self->_get_uuid() ),"\n",
    $self->_make_fulltag_and_attribs( 'code', 'nullFlavor', 'NA' ),"\n",
    $self->_make_fulltag_and_attribs( 'statusCode', 'code', 'active' ),"\n",
    $self->_make_tag_and_attribs( 'effectiveTime' ),"\n",
    $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK' ),"\n",
    $self->_make_tag_and_attribs( '/effectiveTime' ),"\n",
    $self->_make_tag_and_attribs( 'entryRelationship', 'typeCode', 'SUBJ','inversionInd', 'false' ),"\n",
    $self->_make_tag_and_attribs( 'observation', 'classCode', 'OBS', 'moodCode', 'EVN' ), "\n",
    $self->_make_fulltag_and_attribs( 'templateId', 'root', '2.16.840.1.113883.10.20.1.28', 'assigningAuthorityName', 'CCD' ), "\n",
    $self->_make_fulltag_and_attribs( 'templateId', 'root', '1.3.6.1.4.1.19376.1.5.3.1.4.5', 'assigningAuthorityName', 'IHE PCC' ), "\n",
  );
}

##############################
# Method:  _make_problemlist
# Purpose: Generate the XML for the Problem List Section of the CCD
# Params:  0: CCDBuilder Object
#          1: Hash of key / values
#             - key: site value: patients site value
#             - key: ibex value: patients ibex value
#
# Returns Scalar array
#
##############################
sub _make_problemlist {
  my ( $self, %args ) = @_;

  my $problem_list = IBEX::ProblemList->new( 'patient' => $args{ 'ibex' } );
  my $ccdmapping   = IBEX::Problem::Episode::Interface::CCDMapping->new( $args{ 'dbh' }, $args{ 'site' } );
  my $snomed_system_name = IBEX::CodeSystem->new(SNOMED_SYSTEM_ID())->get_display();

  my @xml;
  my @rows;
  my @rowref;
  my $ctr =  0;

  my @parent;
  push @parent, '1.3.6.1.4.1.19376.1.5.3.1.3.6'; #IHE PCC
  push @parent, '2.16.840.1.113883.3.88.11.83.103';  # HITSP/C83

  $self->_make_section_header( 'PROBLEMLIST', \@parent);
  $self->_make_text_table_header( 'PROBLEMLIST' );

  for my $problem ( $problem_list->get_problems ) {
  	for my $episode ( $problem->get_episodes() ) {
  	  $episode->site($args{'site'});

      my $ref = 'prb-'.$ctr;
      my $refdesc     = 'prbdesc-'.$ctr;
      my $refstat     = 'prbstat-'.$ctr;

      ## Comment reference
      ##
      my $comment_reference = ( $episode->comment =~ /\S/ ? 'comment-' . $ctr : '' );

      my $episode_text_onset_date  = IBEX::Time::date2str( $episode->onset_date =~ /\d+/
                                                         ? $episode->onset_date
                                                         : '&#160;', 1 );

      my $episode_text_resolution_date  = IBEX::Time::date2str( $episode->resolution_date =~ /\d+/
                                                         ? $episode->resolution_date
                                                         : '&#160;', 1 );

      my ($status_code, $status_code_name, $status_code_system, $status_code_system_name);

      if ($ccdmapping->check_if_snomed($episode->status_code_system)) {
        $status_code = $episode->status_code;
        $status_code_name = $episode->status_display;
        $status_code_system = $episode->status_code_system;
        $status_code_system_name = $snomed_system_name;
      }
      else {
        $status_code = $ccdmapping->get_ccd_status_code( $episode->status_code );
        $status_code_name = $ccdmapping->get_ccd_status_name( $episode->status_code );
        $status_code_system = $ccdmapping->get_ccd_status_code_system( $episode->status_code );
        $status_code_system_name = $ccdmapping->get_ccd_status_code_system_name( $episode->status_code );
      }

      ## Build Text section entries
      ##
      push @rows, [ "$refdesc|" . $episode->get_problem_name(), $episode_text_onset_date,$episode_text_resolution_date,"$refstat|". $status_code_name, $comment_reference . '|' . $episode->comment ];
      push @rowref, $ref;


      ## Top section <entryRelationship /> through <observation />
      ##
      push( @xml,
        $self->_make_problemlist_entry_start(),
        $self->_make_fulltag_and_attribs( 'id', 'root', $episode->external_id() ),"\n",
      );

      push( @xml, $self->_make_fulltag_and_attribs( 'code', 'code', '55607006',
           'codeSystem', '2.16.840.1.113883.6.96',
           'displayName', 'Problem',
           'codeSystemName', 'SNOMED CT' ),"\n" );

      push( @xml, $self->_make_tag_and_attribs( 'text' ), "\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'reference', 'value', '#'.$ref ), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text' ), "\n" );

      push( @xml, $self->_make_fulltag_and_attribs( 'statusCode', 'code', 'completed' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs( 'effectiveTime' ),"\n" );
      if ( $episode->onset_date =~ /\S/ ) {
      	push( @xml, $self->_make_fulltag_and_attribs( 'low', 'value', $episode->onset_date ),"\n" );
      } else {
      	push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK' ),"\n" );
      }

      if ( $episode->resolution_date =~ /\S/ ) {
        push( @xml, $self->_make_fulltag_and_attribs( 'high', 'value', $episode->resolution_date ),"\n" );
      }

      push( @xml, $self->_make_tag_and_attribs( '/effectiveTime' ),"\n" );

      push( @xml, $self->_make_tag_and_attribs( 'value',
                                                    'xsi:type', 'CD',
                                                    'code', $problem->get_code(),
                                                    'codeSystem', $problem->get_code_system(),
                                                    'displayName', $problem->get_name() ), "\n" );

      push( @xml, $self->_make_tag_and_attribs( 'originalText'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'reference', 'value', '#'.$refdesc ),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/value'),"\n" );

      ## if we don't have a status code, skip the status <entryRelationship>
      if ($status_code =~ /\S/) {
        ## New sub section <entryRelationship />
        ##
        push( @xml, $self->_make_tag_and_attribs( 'entryRelationship', 'typeCode', 'REFR', 'inversionInd','false' ), "\n" );
        push( @xml, $self->_make_tag_and_attribs( 'observation', 'classCode', 'OBS', 'moodCode', 'EVN' ), "\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'templateId', 'root', '2.16.840.1.113883.10.20.1.57' ),"\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'templateId', 'root', '2.16.840.1.113883.10.20.1.50' ),"\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'templateId', 'root', '1.3.6.1.4.1.19376.1.5.3.1.4.1.1' ),"\n" );

        push( @xml, $self->_make_fulltag_and_attribs( 'code',
                                                      'code', '33999-4',
                                                      'codeSystem', '2.16.840.1.113883.6.1',
                                                      'displayName', 'Status',
                                                      'codeSystemName', 'LOINC' ), "\n" );

        push( @xml, $self->_make_tag_and_attribs( 'text' ), "\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'reference', 'value', '#'.$refstat ), "\n" );
        push( @xml, $self->_make_tag_and_attribs( '/text' ), "\n" );


        push( @xml, $self->_make_fulltag_and_attribs( 'statusCode','code','completed' ),"\n" );

        push( @xml, $self->_make_fulltag_and_attribs( 'value',
                                                      'xsi:type', 'CE',
                                                      'code', $status_code,
                                                      'displayName', $status_code_name,
                                                      'codeSystem', $status_code_system,
                                                      'codeSystemName', $status_code_system_name ), "\n" );
        ## Closing tags
        ##
        push( @xml, $self->_make_tag_and_attribs( '/observation' ),"\n" );
        push( @xml, $self->_make_tag_and_attribs( '/entryRelationship' ),"\n" );
      }


      ## If comments exist add to document
      ##
      if ( $episode->comment =~ /\S/ ) {
        push( @xml, $self->_make_tag_and_attribs( 'entryRelationship', 'typeCode', 'SUBJ', 'inversionInd','true' ), "\n" );
        push( @xml, $self->_make_tag_and_attribs( 'act', 'classCode', 'ACT', 'moodCode', 'EVN' ), "\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'templateId', 'root', '2.16.840.1.113883.10.20.1.40' ),"\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'templateId', 'root', '1.3.6.1.4.1.19376.1.5.3.1.4.2' ),"\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'code',
                                                      'code', '48767-8',
                                                      'displayName', 'Annotation Comment',
                                                      'codeSystem', '2.16.840.1.113883.6.1',
                                                      'codeSystemName', 'LOINC' ),"\n" );

        push( @xml, $self->_make_tag_and_attribs( 'text' ), "\n" );
        push( @xml, $self->_make_fulltag_and_attribs( 'reference', 'value', '#' . $comment_reference ), "\n" );
        push( @xml, $self->_make_tag_and_attribs( '/text' ), "\n" );

        push( @xml, $self->_make_fulltag_and_attribs( 'statusCode', 'code', 'completed' ), "\n" );
        push( @xml, $self->_make_tag_and_attribs( '/act' ), "\n" );
        push( @xml, $self->_make_tag_and_attribs( '/entryRelationship' ), "\n" );

      } ## end comment section

      push( @xml, $self->_make_problemlist_entry_end() );

      ## Increment reference counter
      ##
      $ctr++;
    }
  }

  ## There must be 1 episode per problem minimal
  ##
  unless( $ctr ) {
    my $no_known_display = 'No current problems or disability';

    my $ref = 'prb';
  	push @rowref, $ref;
    push(@rows, [ "noproblems|$no_known_display", '&#160;', '&#160;', '&#160;', '&#160;' ] );
    push( @xml,
      $self->_make_problemlist_entry_start(),
      $self->_make_fulltag_and_attribs('id', 'root', $self->_get_uuid()),"\n",
      $self->_make_fulltag_and_attribs('code', 'code', '55607006', 'codeSystem', '2.16.840.1.113883.6.96', 'displayName', 'Problem', 'codeSystemName', 'SNOMED CT'), "\n",
      $self->_make_tag_and_attribs( 'text' ), "\n",
      $self->_make_fulltag_and_attribs( 'reference', 'value', '#'.$ref), "\n",
      $self->_make_tag_and_attribs( '/text' ), "\n",
      $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n",
      $self->_make_tag_and_attribs('effectiveTime'),"\n",
      $self->_make_fulltag_and_attribs('low','nullFlavor','UNK'),"\n",
      $self->_make_tag_and_attribs('/effectiveTime'),"\n",
  	  $self->_make_tag_and_attribs('value',
  		  'xsi:type','CD',
  		  'code','160245001',
  		  'codeSystem','2.16.840.1.113883.6.96',
  		  'displayName',$no_known_display, 'codeSystemName', 'SNOMED CT'),"\n",
  		$self->_make_tag_and_attribs('originalText'), "\n",
  		$self->_make_fulltag_and_attribs('reference','value', '#noproblems'), "\n",
  		$self->_make_tag_and_attribs( '/originalText'),"\n",
  		$self->_make_tag_and_attribs( '/value'), "\n",
      $self->_make_alert_entry_end(),
    );
  }

  $self->_make_text_table_body( 'PROBLEMLIST', \@rows, \@rowref );

  push( @xml, $self->_get_section_footer() );

  return \@xml;

}

##############################
# Method:  _make_procedures
# Purpose: Generate the XML for the Procedures Section of the CCD
# Params:  0: Scalar reference to self
#          1: Reference to a hash of patient information
# Returns: XML tag scalar
##############################
sub _make_procedures {
  my ( $self, $pat ) = @_;

  $self->_make_section_header('PROCEDURES');

  require IBEX::Procedures;
  my $procedures_obj = IBEX::Procedures->new({'ibex' => $pat->{'ibex'}, 'site' => $pat->{'site'}});
  my $procedures = $procedures_obj->get_procedures();

  my (@rows, @xml, $ctr);
  if (@{$procedures} < 1) {
    push(@rows, [ 'No Known Procedures', '&#160;', '&#160;' ]);
  } else {
    foreach my $procedure (@{$procedures}) {
      $ctr++;
      push(@xml,
        $self->_make_tag_and_attribs('entry', 'typeCode', 'DRIV'), "\n",
        $self->_make_tag_and_attribs('procedure', 'classCode', 'PROC', 'moodCode', 'EVN'),"\n",
        $self->_make_fulltag_and_attribs('templateId', 'root', '2.16.840.1.113883.10.20.1.29'),"\n",
        $self->_make_fulltag_and_attribs('id', 'root', $self->_get_uuid()) ,"\n",
      );

      my $code = $procedure->get_code();
      my $procedure_id = "Proc$ctr";
      my $rowdata = [$procedure_id . '|' . $code->get_display_name()];
      push(@xml,
        $self->_make_tag_and_attribs('code', 'code', $code->get_code(),
          'codeSystem', $code->get_code_system(), 'displayName', $code->get_display_name(),
          'codeSystemName', $code->get_code_system_name(),
        ),"\n",
        $self->_make_tag_and_attribs('originalText'),"\n",
        $self->_make_fulltag_and_attribs('reference','value', "#$procedure_id"),"\n",
        $self->_make_tag_and_attribs('/originalText'),"\n",
      );

      if ($rowdata->[0] =~ /\S/ && @{$code->get_qualifiers()}) {
        $rowdata->[0] .= ', ' . join('; ', map { $_->get_display_name() } @{$code->get_qualifiers()} );
      }
      foreach my $qualifier (@{$code->get_qualifiers()}) {
        push(@xml,
          $self->_make_tag_and_attribs('qualifier'),"\n",
          $self->_make_fulltag_and_attribs('value', 'code', $qualifier->get_code(), 'displayName', $qualifier->get_display_name()),"\n",
          $self->_make_tag_and_attribs('/qualifier'),"\n",
        );
      }
      push(@xml, $self->_make_tag_and_attribs('/code'),"\n");

      my ($low_value, $high_value) = $procedure->get_effective_times();
      $low_value = 'UNK' unless $low_value =~ /\S/;
      $high_value = 'UNK' unless $high_value =~ /\S/;

      push(@{$rowdata}, ($low_value eq 'UNK' ? '&#160;' : IBEX::Time::date2str($low_value, 1)));
      push(@{$rowdata}, ($high_value eq 'UNK' ? '&#160;' : IBEX::Time::date2str($high_value, 1)));

      push(@xml,
        $self->_make_fulltag_and_attribs('statusCode', 'code', 'completed'),"\n",
        $self->_make_tag_and_attribs( 'effectiveTime' ),"\n",
        ($low_value ne 'UNK' ?
      	  $self->_make_fulltag_and_attribs( 'low', 'value', $low_value ) :
          $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK' )
        ),
        ($high_value ne 'UNK' ?
      	  $self->_make_fulltag_and_attribs( 'high', 'value', $high_value ) :
          $self->_make_fulltag_and_attribs( 'high', 'nullFlavor', 'UNK' )
        ),
        $self->_make_tag_and_attribs('/effectiveTime'),"\n",
        $self->_make_tag_and_attribs('/procedure'),"\n",
        $self->_make_tag_and_attribs('/entry'),"\n",
      );

      push(@rows, $rowdata);
    }
  }

  $self->_make_text_table_header( 'PROCEDURES' );
  $self->_make_text_table_body('PROCEDURES', \@rows);
  push(@{$self->{'XML'}}, @xml);
  $self->_make_section_footer();
}

#############################
# Method:  _make_purpose
# Purpose: Generate the XML for the purpose Section of the CCD
#          Represents the specific reason for which the summarization was generated.
#          typeCode = 'DRIV' -> Derived
#          typeCode = 'RSON' -> Reason
# Params:  0: Scalar reference to self
# Returns: XML tag scalar
#############################
sub _make_purpose {
	my ( $self ) = @_;
  my @xml;

  $self->_make_section_header('PURPOSE');

  push(
        @xml,
          $self->_make_tag('title','Summary Purpose')
      );
  push(
        @xml,
          $self->_make_tag('text','Tranfer of care')
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('entry',
                 'typeCode','DRIV'),"\n"
      );
  push(
        @xml,
          $self->_make_tag_and_attribs('act',
                 'classCode','ACT',
                 'moodCode', 'EVN'),"\n"
      );
  push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.30'),"\n" );
  push( @xml,$self->_make_fulltag_and_attribs('code',
                'code','23745001',
                'displayName','Documentation procedure',
                'codeSystem','2.16.840.1.113883.6.96',
                'codeSystemName','SNOMED CT'),"\n" );
  push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( 'entryRelationship',
                       'typeCode','RSON'),"\n" );
  push(
        @xml,
          $self->_make_tag_and_attribs('act',
                 'classCode','ACT',
                 'moodCode', 'EVN'),"\n"
      );
  push( @xml,$self->_make_fulltag_and_attribs('code',
                'code','308292007',
                'displayName','Transfer of care',
                'codeSystem','2.16.840.1.113883.6.96',),"\n" );
  push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );

  $self->_make_section_footer();
}

##############################
# Method:  _make_results
# Purpose: Generate the XML for the Results Section of the CCD
# Params:  0: Scalar reference to self
#          1: Reference to a hash of patient information
# Returns: XML tag scalar
##############################
sub _make_results {
  my ( $self, $pat ) = @_;

  my $results_obj = IBEX::Results->new({'account_number' => $pat->{'acctnum'}, 'ibex' => $pat->{'ibex'}, 'site' => $pat->{'site'}});
  my $results = $results_obj->get_results(ONLY_POSTED_RESULTS);

  my (@rows, @xml, $ctr, $rowdata);
  if (@{$results} < 1) {
    return;
  } else {
    # get configresults for the lab source information
  	my $CONFIG = $self->{'paths'}->{ 'root' } . 'inc' . $IBEX::DIR . $pat->{'site'} . $IBEX::DIR . 'configresults.xml';
  	unless ( -e $CONFIG ) {
  		$CONFIG = $self->{'paths'}->{ 'root' } . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'configresults.xml';
    }
    my $config = new IBEX::Results::Config( { config_file => $CONFIG } );

    foreach my $result (@{$results}) {
    	if ( $config->get_entry( 'lab sources', $result->get_source() ) eq 'LAB' ){ # only send tabular data
        $ctr++;
      push(@xml,
        $self->_make_tag_and_attribs('entry', 'typeCode', 'DRIV'), "\n",
        $self->_make_tag_and_attribs('organizer', 'classCode', 'BATTERY', 'moodCode', 'EVN'),"\n",
        $self->_make_fulltag_and_attribs('templateId', 'root', '2.16.840.1.113883.10.20.1.32'),"\n",
        $self->_make_fulltag_and_attribs('id', 'root', $self->_get_uuid()) ,"\n",
      );

      my ($code,$name,$code_system_oid,$code_system_name);
      if ( $result->get_alternate_code_system_name() ) {
        $code = $result->get_alternate_code();
        $name = $result->get_alternate_text();
        $code_system_name = $result->get_alternate_code_system_name() || 'LAB';
        $code_system_oid = CODESYSTEM->{$code_system_name};
      } else {
        $code = $result->get_code();
        $name = $result->get_name();
        $code_system_name = $result->get_source() || 'LAB';
        $code_system_oid = CODESYSTEM->{$code_system_name};
      }


      my $results_id = "Result$ctr";
      my $rowdata = [$results_id . '|' . $name,'&#160;', '&#160;'];
      push(@rows, $rowdata);
      if ( $code_system_oid ) {
        push(@xml,
        $self->_make_fulltag_and_attribs('code', 'code', $code,
          'codeSystem', $code_system_oid, 'displayName', $name,
          'codeSystemName', $code_system_name,
        ),"\n", );
      } else {
        push(@xml,
        $self->_make_fulltag_and_attribs('code', 'nullFlavor', 'UNK',
           'displayName', $name  ),"\n", );
      }
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $result->get_observation_date()),"\n" );

      my $tests = $result->get_components();

      foreach my $test ( @{$tests} ) {
        push( @xml, $self->_make_tag_and_attribs('component'),"\n" );
        push( @xml, $self->_make_tag_and_attribs('observation',
                   'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
        push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
        push( @xml,$self->_make_fulltag_and_attribs('id','root',$self->_get_uuid()),"\n" );


        my ($test_code,$test_name,$test_code_system_oid,$test_code_system_name);
        if ( $test->get_alternate_code_system_name() ) {
          $test_code = $test->get_alternate_code();
          $test_name = $test->get_alternate_description();
          $test_code_system_name = $test->get_alternate_code_system_name() || 'LAB';
          $test_code_system_oid = CODESYSTEM->{$test_code_system_name};
        } else {
          $test_code = $test->get_code();
          $test_name = $test->get_name();
          $test_code_system_name = $test->get_code_system_name() || 'LAB';
          $test_code_system_oid = CODESYSTEM->{$test_code_system_name};
        }
        if ( $test_code_system_oid ) {
        	push( @xml,$self->_make_fulltag_and_attribs('code','code', $test_code,
                                       'displayName', $test_name,
                                       'codeSystem', $test_code_system_oid,
                                       'codeSystemName',$test_code_system_name ),"\n" );
        } else {
          push( @xml,$self->_make_fulltag_and_attribs('code','nullFlavor', 'UNK',
                                       'displayName', $test_name  ),"\n" );
        }

        push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
        my $date = $test->get_test_date();

        push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $test->get_test_date() ),"\n" );
        my $result =  $test->get_result();
        my $units = $test->get_units();
        push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                        'value', $test->get_result(), 'unit', $test->get_units()),"\n" );
        push( @xml,$self->_make_fulltag_and_attribs(
              'interpretationCode', 'code','N','codeSystem', INTERP_OID ),"\n" );
        push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
        push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
        my $range = $test->get_range();
        push( @xml,$self->_make_tag('text', $range ) );
        push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
        push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
        push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
        push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );

        push(@rows, [ '&#160;',$test_name ." ($range)", $result.' '.$units ]);
      }

        push( @xml,
          $self->_make_tag_and_attribs('/organizer'),"\n",
          $self->_make_tag_and_attribs('/entry'),"\n",
        );
      }
    }
  }

  if ( $ctr > ZERO ) {
    $self->_make_section_header('RESULTS');
    $self->_make_text_table_header( 'RESULTS' );
    $self->_make_text_table_body('RESULTS', \@rows);
    push(@{$self->{'XML'}}, @xml);
    $self->_make_section_footer();
  };
}

#############################
# Method:  _make_tag
# Purpose: Generate a tag with a given name and value
# Params:  0: Scalar reference to self
#          1: Scalar Tag name
#          2: Scalar Tag value
# Returns: XML tag scalar
#############################
sub _make_tag {
  my ( $self, $name, $value ) = @_;

  return
   join( '',
          '<', $name, '>', $self->_escape( $value ),
          '</', $name, '>', "\n" );
}

#############################
# Method:  _make_tag_and_attribs
# Purpose: Generate an XML tag scalar (which optionally contains one or more
#          name="value" pairs within it)
# Params:  0: Scalar reference to self
#          1: Scalar Tag name
#          2+: List of attribute names and values
# Returns: Tag and attributes XML scalar
#############################
sub _make_tag_and_attribs {
  my $self = shift;
  my $name = shift;
  my ( $ix, @att );

  unless ( @_ % 2 ) {
    for ( $ix = 0; $ix < @_; $ix += 2 ) {
      last unless $_[$ix] =~ /\S/;

      my $value = $_[ $ix + 1 ];
      $value =~ s/\s+$//;

      push( @att,
            join( '', $_[$ix], '="', $self->_escape_attrib( $value ), '"' ) );
    }
  }

  return ( '<' . join( ' ', $name, @att ) . ">" );
}

#############################
# Method:  _make_text_table_body
# Purpose: Generate the XML for a user viewable text display of table body
# Params:  0: Scalar reference to self
#          1: Scalar to section name
#          2: Scalar reference to list of rows
# Returns: XML tag scalar
#############################
sub _make_text_table_body {
	my ( $self, $section, $rows, $rowref) = @_;

	my @xml;
	my $ctr = ZERO;

  push( @xml, $self->_make_tag_and_attribs('tbody'),"\n" );

  foreach my $datarows ( @{$rows} ) {
  	if ( ref $rowref eq 'ARRAY' ) {
  	  push( @xml, $self->_make_tag_and_attribs('tr','ID', @{$rowref}[$ctr]),"\n" );
  	  $ctr++;
  	}
  	else {
 	    push( @xml, $self->_make_tag_and_attribs('tr'),"\n" );
  	}
    foreach my $value ( @{$datarows} ) {
    	if ($value =~ /\|/) {
    		my ($id ,$data ) = split(/\|/,$value);
    		$id = $self->_escape($id);
    		$data = $self->_escape($data);
        if ($data =~ /\S/) {
    		  push( @xml, $self->_make_tag_and_attribs('td','ID', $id) );
    		  push( @xml, $data );
    		  push( @xml, $self->_make_tag_and_attribs('/td'),"\n" );
    		}else {
    			$data = '&#160;';
          push( @xml, $self->_make_tag('td',$data) );
    	  }
    	} else {
    		$value = $self->_escape($value);
    	  if ($value !~ /\S/) { $value = '&#160;'}
        push( @xml, $self->_make_tag('td',$value) );
      }
    }
    push( @xml, $self->_make_tag_and_attribs('/tr'),"\n" );
  }

  push( @xml, $self->_make_tag_and_attribs('/tbody'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/table'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/text'),"\n" );
  push( @{ $self->{ 'XML' } }, @xml );
}

#############################
# Method:  _make_text_table_header
# Purpose: Generate the XML for a user viewable text display in table format
# Params:  0: Scalar reference to self
#          1: Scalar Section name
# Returns: XML tag scalar
#############################
sub _make_text_table_header {
  my ( $self, $section) = @_;
  my @xml;

  push( @xml, $self->_make_tag('title',TITLE->{$section}) );
  push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('table','border','1','width','100%'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('thead'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('tr'),"\n" );
  foreach ( @{TABLE_HEADINGS->{$section}} ) {
  	push( @xml, $self->_make_tag('th',$_) );
  }
  push( @xml, $self->_make_tag_and_attribs('/tr'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('/thead'),"\n" );
  push( @{ $self->{ 'XML' } }, @xml );
}

#############################
# Method:  _make_user
# Purpose: Generate a user block (type varies based on input tag name) XML
#          scalar or list of element scalars
# Params:  0: Scalar reference to self
#          1: Scalar Tag name
#          2: Scalar drs.num value
#          3: Separate element flag.  If provided, this routine will
#             return a list of element scalars where each element's name
#             and value are the name and value of what would normally be
#             included in the element as attributes.  The first element
#             will be the element in its usual format (with attributes)
# Returns: User block XML scalar or list of scalars
#############################
sub _make_user {
  my ( $self, $tag, $drsnum, $attribute_elements_flag ) = @_;
  my $ref_staff = $self->_staff_lookup( $drsnum );

  my $element = $self->_make_block_and_attribs( NOESCAPE, $tag, $self->_username( $drsnum ), %{ $ref_staff } );
  return $element unless $attribute_elements_flag;

  my @elements = ($element);
  foreach (keys (%{$ref_staff})) {
    push(@elements, $self->_make_block_and_attribs( NOESCAPE, $tag . '_' . $_, $ref_staff->{$_} ));
  }
  return @elements;
}

#############################
# Method:  _reset
# Purpose: Reset object information that should get reset after a call to
#          output()
# Params:  0: Scalar reference to self
# Returns: None
#############################
sub _reset {
  my $self = shift;
  $self->{ 'patient_count' } = 0;
  $self->{ 'XML' }           = [];

  return;
}
#############################
# Method:  _setup_org
# Purpose: Set up and return org table information hash ref for object.  Tries
#          to use provided hash ref and will look up any columns that it needs
#          if they are not provided.
# Params:  0: Scalar reference to Self
#          1: Options hash ref (might contain 'org' key)
# Returns: Org table information hash ref
#############################
sub _setup_org {
  my $self    = shift;
  my $results = [];
  my @columns =
    qw(root anyname1 anyname2 anyname3 anyname4 anyname5 anyname6
    anyname7 anyname8 admitcs exitcs paycs concs racecs langcs
    ttrancs dtrancs urgcs anycs1 anycs2 anycs3 anycs4 anycs5
    anycs6 anycs7 anycs8 admdoc attdoc refdoc callbackcs vscs
    nctcs site name medroutecs tidcs medunitcs
    );

  my $cols = join( ',', @columns );

  my $sql = "SELECT $cols FROM org  WHERE site=".$self->{'site'};
  eval{ $results = $self->{'db'}->exec_sql($sql)};
  if ( $@ ) {
    print STDERR __PACKAGE__."::_setup_org() $@".(caller())[0]."\r\n";
  }
  my $org = $results->[0];
  $self->{ 'nctcs_cache' }->{ $org->{ 'site' } } = $org->{ 'nctcs' };

  if (    ( $org->{ 'anycs1' } != $self->{ 'site' } )
       || ( $org->{ 'anycs2' } != $self->{ 'site' } )
       || ( $org->{ 'anycs3' } != $self->{ 'site' } )
       || ( $org->{ 'anycs4' } != $self->{ 'site' } )
       || ( $org->{ 'anycs5' } != $self->{ 'site' } )
       || ( $org->{ 'anycs6' } != $self->{ 'site' } )
       || ( $org->{ 'anycs7' } != $self->{ 'site' } )
       || ( $org->{ 'anycs8' } != $self->{ 'site' } ) )
  {

    my $sql = "SELECT site,anyname1,anyname2,anyname3,anyname4,anyname5,
                      anyname6,anyname7,anyname8,site
               FROM org
               WHERE
                 site IN ('$org->{anycs1}','$org->{anycs2}','$org->{anycs3}',
                          '$org->{anycs4}','$org->{anycs5}','$org->{anycs6}',
                          '$org->{anycs7}','$org->{anycs8}')";

    $results = [];
    eval{ $results = $self->{'db'}->exec_sql($sql)};
    if ( $@ ) {
      print STDERR __PACKAGE__."::_setup_org() $@".(caller())[0]."\r\n";
    }

   foreach my $site ( @{$results} ) {
      foreach my $cnt ( 1 .. 8 ) {
        if ( $site->{ 'site' } == $org->{ "anycs$cnt" } ) {
          $org->{ "anyname$cnt" } = $site->{ "anyname$cnt" };
        }
      }
    }
  }
  foreach ( @columns ) {
    $org->{ $_ } =~ tr/ /_/;
  }

  return $org;
}

#############################
# Method:  _make_section_footer
# Purpose: Generate the XML for the end a section
#          Builds closing component and section tags,
# Params:  0: Scalar reference to self
# Returns: XML tag scalar
#############################
sub _make_section_footer {
  my ( $self ) = @_;
  my @xml;

  push( @xml, $self->_make_tag_and_attribs( '/section'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );
}

#############################
# Method:  _get_section_footer
# Purpose: Generate the XML for the end a section
#          Builds closing component and section tags,
# Params:  0: Hash reference to self
# Returns: XML tag scalar
#############################
sub _get_section_footer {
  my ( $self ) = @_;
  my @xml;

  push( @xml, $self->_make_tag_and_attribs( '/section'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );

  return @xml;
}

#############################
# Method:  _make_section_header
# Purpose: Generate the XML for the start of each section
#          Builds the comment title, initial component and section tags,
#          templateid, and section code and codesystem
# Params:  0: Scalar reference to self
#          1: Scalar Section name
#          2: Scalar reference list of parentids
# Returns: XML tag scalar
#############################
sub _make_section_header {
	my ( $self, $section, $parent ) = @_;
	my @xml;
  push(
        @xml,
           '<!-- ',"\n",
           '********************************************************',"\n",
           TITLE->{$section}.' Section',"\n",
           '********************************************************',"\n",
           '-->',"\n",
       );
  push( @xml, $self->_make_tag_and_attribs('component'), "\n" );
  push( @xml, $self->_make_tag_and_attribs('section'), "\n" );
  foreach my $parentid (@{$parent})  {
    push( @xml, $self->_make_fulltag_and_attribs('templateId',
                 'root',$parentid), "\n"
        );
  }
  push( @xml, $self->_make_fulltag_and_attribs('templateId',
                 'root',TEMPLATEID->{$section}), "\n"
      );

  push( @xml, $self->_make_fulltag_and_attribs('code',
                 'code',SECTION_CODE->{$section}->{'code'},
                 'displayName',SECTION_CODE->{$section}->{'display_name'},
                 'codeSystem', SECTION_CODE->{$section}->{'code_system'},
                 'codeSystemName', SECTION_CODE->{$section}->{'code_system_name'} ), "\n"
      );
  push( @{ $self->{ 'XML' } }, @xml );
}

#############################
# Method:  _staff_lookup
# Purpose: If necessary, look up the caregiver information for a given drs.num.
#          Uses caching, so if the value has been previously retrieved, it is
#          returned from the cache.
# Params:  0: Scalar reference to self
#          1: Scalar drs.num value
# Returns: Caregiver information hash ref
#############################
sub _staff_lookup {
  my ( $self, $drsnum ) = @_;

  return { map { $_, '' } @{ DRS_FIELDS() } } unless defined $drsnum;

  unless ( exists $STAFF{ $drsnum } ) {
    my $sql = 'SELECT ' . join( ',', @{ DRS_FIELDS() } ) . " FROM drs WHERE num=$drsnum";
    my $results = [];
    eval{ $results = $self->{'db'}->exec_sql($sql) };
    if ( $@ ) {
      print STDERR __PACKAGE__."::_staff_lookup() $@".(caller())[0]."\r\n";
    }

    $STAFF{ $drsnum } = $results->[0];

    unless ( $STAFF{ $drsnum }->{ 'num' } ) {
      $STAFF{ $drsnum } =
        { map { $_ eq 'num' ? ( $_, 0 ) : ( $_, '' ) }
          @{ DRS_FIELDS() } };
    }
  }
  return $STAFF{ $drsnum };
}

#############################
# Method:  _username
# Purpose: Return the user name (last, first) for a given drs.num value
# Params:  0: Scalar reference to self
#          1: Scalar drs.num
# Returns: User name
#############################
sub _username {
  my ($self, $usernum) = @_;

  return '' unless $usernum;

  return $self->_escape(   $STAFF{ $usernum }{ 'last' } . ', '
                  . $STAFF{ $usernum }{ 'first' } );
}

##############################
# Method:  _make_vitalSigns
#
# Purpose: Generate the XML for the Vital Signs Section of the CCD
#
# Params:  0: Scalar reference to Xpath information
#          1: Scalar reference to Object for xpath
# Returns: XML tag scalar
##############################
sub _make_vitalSigns{
	my ( $self, $xpaths, $xpathobj ) = @_;
  my @xml;
  my $section = 'VITALSIGNS';
  my $path = $xpaths->{'vitalsigns'};
  my @parent;
   push @parent, '1.3.6.1.4.1.19376.1.5.3.1.3.25';

  # build tags for component/section
  $self->_make_section_header($section, \@parent);
  $self->_make_text_table_header('VITALSIGNS');
  # get the data
  my ( @context, @BP, @PULSE, @RESP, @TEMP, @O2SAT, @DATETIME ,@TS);

		## get all the vital fields
		## @vitalinfo contains one @list for each row
		## @list positions
		##
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;
  	my $nodeset = $xpathobj->find($xmlpath,@context);

		if ($key eq '_a161' ) {  # All BPs
			foreach my $nn (@{$nodeset}){
  	    push @BP,$nn->string_value || '';
  	  }
  	}
  	elsif ($key eq '_a162' ) {  # All TEMPs
			foreach my $nn (@{$nodeset}){
  	    push @TEMP,$nn->string_value || '';
  	  }
  	}
  	elsif ($key eq '_a163' ) {  # All PULSEs
			foreach my $nn (@{$nodeset}){
  	    push @PULSE,$nn->string_value || '';
  	  }
  	}
		elsif ($key eq '_a164' ) {  # All RESPs
			foreach my $nn (@{$nodeset}){
  	    push @RESP,$nn->string_value || '';
  	  }
  	}
		elsif ($key eq '_a165' ) {  # All O2SATs
			foreach my $nn (@{$nodeset}){
  	    push @O2SAT,$nn->string_value || '';
  	  }
  	}
		elsif ($key eq '_a166' ) {  # All TIMEs
			foreach my $nn (@{$nodeset}){
				my $formatdate = $nn->string_value;
  	    push @DATETIME, $formatdate || '';
        # change the formatted date back to a timestamp
  	    if ($formatdate ne '') {
    	    my ($dt, $tm) = split(' ',$formatdate);
    	    my $separator;
    	    if ( $dt =~ '/') {
    	    	$separator = '/';
    	    } else {
    	    	$separator = '-';
    	    }
    	    my ($mm, $dd, $yy) = split($separator,$dt);
    	    if (length($mm) < 2) { $mm = '0'.$mm; }
    	    if (length($dd) < 2) { $dd = '0'.$dd; }
    	    $tm =~ s/\://;
    	    my $TS = $yy.$mm.$dd.$tm;
  	      push @TS, $TS;
  	    } else {
  	      push @TS, '';
  	    }
  	  }
  	}
	}
  ## build the rows for text display
  my ( @rows, $cnt );
  my $rowtotal = $#BP;
  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
     push @rows, [ $DATETIME[$cnt], "bp-$cnt|".$BP[$cnt], "temp-$cnt|".$TEMP[$cnt], "pulse-$cnt|".$PULSE[$cnt], "resp-$cnt|".$RESP[$cnt], "o2sat-$cnt|".$O2SAT[$cnt]]
         if ( $BP[$cnt] ne '' || $TEMP[$cnt] ne '' || $PULSE[$cnt] ne '' || $RESP[$cnt] ne '' || $O2SAT[$cnt] ne '' );
  }
  if ($#rows < 0) {
    push @rows, [ 'No Recorded Vital Signs', '&#160;', '&#160;','&#160;', '&#160;','&#160;'];
  }

  $self->_make_text_table_body('VITALSIGNS',\@rows);

  push( @xml, $self->_make_tag_and_attribs('entry'),"\n" );
  push( @xml, $self->_make_tag_and_attribs('organizer',
                'classCode','CLUSTER',
                'moodCode', 'EVN'),"\n"
        );
  push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.32'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.35'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.1'),"\n" );

  my $rootid = $self->_get_uuid();
  push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid,
                               'extension','Vital Signs'),"\n" );
  push( @xml,$self->_make_fulltag_and_attribs('code','code','46680005',
                                 'displayName', 'Vital signs',
                                 'codeSystem','2.16.840.1.113883.6.96',
                                 'codeSystemName','SNOMED CT' ),"\n" );

  push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
  push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );
  my $rootid;
  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
    my ($BPS,$BPD) = split('/',$BP[$cnt]);

    # Blood pressure - INTRAVASCULAR SYSTOLIC
    if ($BP[$cnt] =~ /\S/) {
      push( @xml, $self->_make_tag_and_attribs('component',
                  'typeCode','COMP'),"\n"
          );
      push( @xml, $self->_make_tag_and_attribs('observation',
                  'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.2'),"\n" );
      $rootid = $self->_get_uuid();
      push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('code','code','8480-6',
                                     'displayName', 'INTRAVASCULAR SYSTOLIC',
                                     'codeSystem','2.16.840.1.113883.6.1' ,
                                     'codeSystemName','LOINC' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      my $BPSref = '#bp-'.$cnt;
      push( @xml, $self->_make_fulltag_and_attribs('reference', 'value', $BPSref),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $TS[$cnt]),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                      'value', $BPS, 'unit', 'mm[Hg]'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('interpretationCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('methodCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('targetSiteCode '),"\n" );
      push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );
    }

    # Blood pressure - INTRAVASCULAR DIASTOLIC
    if ($BP[$cnt] =~ /\S/) {
      push( @xml, $self->_make_tag_and_attribs('component',
                  'typeCode','COMP'),"\n"
          );
      push( @xml, $self->_make_tag_and_attribs('observation',
                  'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.2'),"\n" );
      $rootid = $self->_get_uuid();
      push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('code','code','8462-4',
                                     'displayName', 'INTRAVASCULAR DIASTOLIC',
                                     'codeSystem','2.16.840.1.113883.6.1' ,
                                     'codeSystemName','LOINC' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      my $BPDref = '#bp-'.$cnt;
      push( @xml, $self->_make_fulltag_and_attribs('reference', 'value', $BPDref), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $TS[$cnt]),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                      'value', $BPD, 'unit', 'mm[Hg]'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('interpretationCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('methodCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('targetSiteCode '),"\n" );
      push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );
    }

    # Temperature
    if ($TEMP[$cnt] =~ /\S/) {
      push( @xml, $self->_make_tag_and_attribs('component',
                  'typeCode','COMP'),"\n"
          );
      push( @xml, $self->_make_tag_and_attribs('observation',
                  'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.2'),"\n" );
      $rootid = $self->_get_uuid();
      push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('code','code','8310-5',
                                     'displayName', 'BODY TEMPERATURE',
                                     'codeSystem','2.16.840.1.113883.6.1' ,
                                     'codeSystemName','LOINC' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      my $tempref = '#temp-'.$cnt;
      push( @xml, $self->_make_fulltag_and_attribs('reference', 'value', $tempref), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $TS[$cnt]),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                      'value', $TEMP[$cnt], 'unit', '[degF]'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('interpretationCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('methodCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('targetSiteCode '),"\n" );
      push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );
    }

    # Pulse
    if ($PULSE[$cnt] =~ /\S/) {
      push( @xml, $self->_make_tag_and_attribs('component',
                  'typeCode','COMP'),"\n"
          );
      push( @xml, $self->_make_tag_and_attribs('observation',
                  'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.2'),"\n" );
      $rootid = $self->_get_uuid();
      push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('code','code','8867-4',
                                     'displayName', 'HEART BEAT',
                                     'codeSystem','2.16.840.1.113883.6.1' ,
                                     'codeSystemName','LOINC' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      my $pulseref = '#pulse-'.$cnt;
      push( @xml, $self->_make_fulltag_and_attribs('reference', 'value', $pulseref), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $TS[$cnt]),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                      'value', $PULSE[$cnt], 'unit', '/min'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('interpretationCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('methodCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('targetSiteCode '),"\n" );
      push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );
    }

    # Respiration
    if ($RESP[$cnt] =~ /\S/) {
      push( @xml, $self->_make_tag_and_attribs('component',
                  'typeCode','COMP'),"\n"
          );
      push( @xml, $self->_make_tag_and_attribs('observation',
                  'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.2'),"\n" );
      $rootid = $self->_get_uuid();
      push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('code','code','9279-1',
                                     'displayName', 'RESPIRATION RATE',
                                     'codeSystem','2.16.840.1.113883.6.1' ,
                                     'codeSystemName','LOINC' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      my $respref = '#resp-'.$cnt;
      push( @xml, $self->_make_fulltag_and_attribs('reference', 'value', $respref), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $TS[$cnt]),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                      'value', $RESP[$cnt], 'unit', '/min'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('interpretationCode'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );
    }

    # O2 Saturation
    if ($O2SAT[$cnt] =~ /\S/) {
      push( @xml, $self->_make_tag_and_attribs('component',
                  'typeCode','COMP'),"\n"
          );
      push( @xml, $self->_make_tag_and_attribs('observation',
                  'classCode','OBS',
                  'moodCode', 'EVN'),"\n"
          );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.31'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.13.2'),"\n" );
      $rootid = $self->_get_uuid();
      push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('code','code','2710-2',
                                     'displayName', 'OXYGEN SATURATION',
                                     'codeSystem','2.16.840.1.113883.6.1' ,
                                     'codeSystemName','LOINC' ),"\n" );
      push( @xml, $self->_make_tag_and_attribs('text'),"\n" );
      my $o2satref = '#o2sat-'.$cnt;
      push( @xml, $self->_make_fulltag_and_attribs('reference', 'value', $o2satref), "\n" );
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'effectiveTime','value', $TS[$cnt]),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs( 'value', 'xsi:type','PQ',
                                      'value', $O2SAT[$cnt], 'unit', '%'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('interpretationCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('methodCode'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('targetSiteCode '),"\n" );
      push( @xml,$self->_make_tag_and_attribs('referenceRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/observationRange'),"\n" );
      push( @xml,$self->_make_tag_and_attribs('/referenceRange'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );
    }
  }
  push( @xml, $self->_make_tag_and_attribs( '/organizer'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );

  push( @{ $self->{ 'XML' } }, @xml );

  # build end tag for component/section
  $self->_make_section_footer();
}

## _get_opt_val()
##	- new accessor method for returning the
##	  value of a option or undef
## parameters - 2
##	1. object
##	2. option name
##
## returns
##	1. value associated with option
##	2. undef
##
sub _get_opt_val {
	my $self = shift;
	my $opt_name = shift;

	if ( exists $OPTIONS->{$opt_name} && $OPTIONS->{$opt_name}->{'val'} =~ /\S/ ) {
		return $OPTIONS->{$opt_name}->{'val'};
	}

	return '';
}

## _get_codesystem_oid()
##	- returns the OID value for the drug coding being translated to
##	  it defaults to the RXNORM code system
##
sub _get_codesystem_oid {
	my $self = shift;

	my $system = $self->_get_opt_val('drugsystemoutput');

	if ( $system =~ /fdb/ ) {
		return FDB_OID;
	} elsif ( $system =~ /multum/i ) {
		return MULTUM_OID;
	} else {
		return RXNORM_OID;
	  }

}


1;