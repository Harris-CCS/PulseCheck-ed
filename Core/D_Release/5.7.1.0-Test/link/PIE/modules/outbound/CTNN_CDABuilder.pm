# Package: CTNN_CDABuilder
#
# Purpose: Generate an Triage Note (TN) as CDA XML view of the Chart
#
# Methods: new
#          process_ccd
#          process_patients
#
#          _escape
#          _escape_attrib
#          _idx_info
#          _idx_lookup
#          _make_advanceDirectives
#          _make_alerts
#          _make_block_and_attribs
#          _make_ccd_body
#          _make_ccd_header
#          _make_disposition
#          _make_encounters
#          _make_familyHistory
#          _make_functionalStatus
#          _make_fulltag_and_attribs
#          _make_hdr_author
#          _make_hdr_custodian
#          _make_hdr_documentationOf
#          _make_hdr_informant
#          _make_hdr_legalAuthenicator
#          _make_hdr_participant
#          _make_hdr_recordTarget
#          _make_immunizations
#          _make_medicalEquipment
#          _make_medications
#          _make_payers
#          _make_planOfCare
#          _make_problems
#          _make_procedures
#          _make_purpose
#          _make_results
#          _make_section_footer
#          _make_section_header
#          _make_socialHistory
#          _make_tag
#          _make_tag_and_attribs
#          _make_text_table_body
#          _make_text_table_header
#          _make_user
#          _make_vitalSigns
#          _reset
#          _setup_caches
#          _setup_org
#          _staff_lookup
#          _strip_markup
#          _username
#          _write_chart_view
#
# Tests: 

package CTNN_CDABuilder;

use strict;
use UUID;
use Config;
use RXNorm;
use TPED::DB;
use IBEX::Time;
use XML::XPath;
use XML::Simple;
use IBEX::Escape;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::XML;

use constant {
  # Escape flags
  NOESCAPE => 1,
  ESCAPE   => 0,
  

  # XML tags used in output.  Tags only, not attributes.
  CLINICAL_DOCUMENT  => 'ClinicalDocument',
  NAME           => 'name',
  TEXT           => 'text',
  VALUE          => 'value',
  DATA           => 'data',

  # idx column names for lookups
  NAME => 'name',
  ID   => 'id',
    
  # Columns to pull from pat/hst
  COLUMNS =>
    'site,medrec,acctnum,lname,fname,mname,suffix,person,ibex,gender,
              dob,zip,complaint,weight,height,ssn,admitarea,follow,admitroom,
              phone,ttranscode,admdoc,attdoc,refdoc,admid,attid,refid,eun,race,
              extender,primarynurse,chargenurse,triagenurse,doctor,resident,
              concode,exitcode,exittype,admitcode,language,paycode,dtranscode,acuity,
              drextender,anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,
              anycode7,anycode8,withdraw',
                     
};

  # Columns to pull from address
use constant ADDR_COLUMNS => ['addr1','city','state','zip','h_phone'];
use constant FDB_OID              => '2.16.840.1.113883.6.63';
use constant MULTUM_OID           => '2.16.840.1.113883.6.27';
use constant RXNORM_OID           => '2.16.840.1.113883.6.88';
use constant PICIS_OID            => '1.3.6.1.4.1.23279';
use constant CONFIDENTIALITY_OID  => '2.16.840.1.113883.5.25';
use constant CONFIDENTIALITY_NAME => 'Confidentiality';

use constant TITLE => {
  'ACUITYASSESSMENTS'   => 'Acuity Assessments',		
  'ASSESSMENTS'   => 'Assessments',	
  'ALERTS'   => 'Allergies and Adverse Reactions',
  'CHIEFCOMPLAINT' => 'Chief Complaint',  
  'DISPOSITION' => 'ED Disposition',
  'FAMILYHISTORY' => 'Family History',   
  'HISTORYPRESENTILLNESS' => 'History of Present Illness',  
  'HISTORYPASTILLNESS' => 'History of Past Illness', 
  'HISTORYPREGNANCY' => 'History of Pregnancies',  
  'IMMUNIZATIONS' => 'Immunizations', 
  'INTRAVENEOUSFLUIDS' => 'Intraveneous Fluids Administered',        
  'LISTOFSURGERIES' => 'List of Surgeries',   
  'MEDICATIONS' => 'Current Medications', 
  'MEDICATIONSADMIN' => 'Medications Administered',   
  'TRANSPORTMODE' => 'Mode of Arrival',  
  'PROCEDURES' => 'Procedures and Interventions',  
  'REASONFORVISIT' => 'Reason for Visit', 
  'SOCIALHISTORY' => 'Social History', 
  'VITALSIGNS' => 'Vital signs', 
}; 

use constant TEMPLATEID => {
  'ACUITYASSESSMENTS'   => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.2',		
  'ASSESSMENTS'   => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.4',		
  'ALERTS'   => '1.3.6.1.4.1.19376.1.5.3.1.3.13',
  'CHIEFCOMPLAINT' => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.1',  
  'DISPOSITION' => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.10',  
  'FAMILYHISTORY' => '1.3.6.1.4.1.19376.1.5.3.1.3.14',   
  'HISTORYPRESENTILLNESS' => '1.3.6.1.4.1.19376.1.5.3.1.3.4',  
  'HISTORYPASTILLNESS' => '1.3.6.1.4.1.19376.1.5.3.1.3.8', 
  'HISTORYPREGNANCY' => '1.3.6.1.4.1.19376.1.5.3.1.1.5.3.4',  
  'IMMUNIZATIONS' => '1.3.6.1.4.1.19376.1.5.3.1.3.23', 
  'INTRAVENEOUSFLUIDS' => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.6',        
  'LISTOFSURGERIES' => '1.3.6.1.4.1.19376.1.5.3.1.3.11',   
  'MEDICATIONS' => '1.3.6.1.4.1.19376.1.5.3.1.3.19', 
  'MEDICATIONSADMIN' => '1.3.6.1.4.1.19376.1.5.3.1.3.21',    
  'PROCEDURES' => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.11',  
  'REASONFORVISIT' => '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.1.1', 
  'SOCIALHISTORY' => '1.3.6.1.4.1.19376.1.5.3.1.3.16', 
  'TRANSPORTMODE' => '1.3.6.1.4.1.19376.1.5.3.1.1.10.3.2',    
  'VITALSIGNS' => '1.3.6.1.4.1.19376.1.5.3.1.1.5.3.2',   
}; 

use constant SECTION_CODE => {
  'ACUITYASSESSMENTS' => { 'code' => '11283-9',  
                'display_name' => 'ACUITY ASSESSMENT ',
                'code_system' => '2.16.840.1.113883.6.1',
                'code_system_name' => 'LOINC'
              },   
  'ASSESSMENTS' => { 'code' => 'X-ASSESS',  
                     'display_name' => 'ASSESSMENTS',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },    
  'ALERTS' => { 'code' => '48765-2',  
                'display_name' => 'Allergies, adverse reactions, alerts',
                'code_system' => '2.16.840.1.113883.6.1',
                'code_system_name' => 'LOINC'
              },  
  'CHIEFCOMPLAINT' => { 'code' => '10154-3',  
                        'display_name' => 'CHIEF COMPLAINT',
                        'code_system' => '2.16.840.1.113883.6.1',
                        'code_system_name' => 'LOINC'
                      },
  'DISPOSITION'    => { 'code' => '11302-7',  
                        'display_name' => 'ED Disposition',
                        'code_system' => '2.16.840.1.113883.6.1',
                        'code_system_name' => 'LOINC'
                      },                      
  'FAMILYHISTORY' => { 'code' => '10157-6',  
                        'display_name' => 'HISTORY OF FAMILY ILLNESS',
                        'code_system' => '2.16.840.1.113883.6.1',
                        'code_system_name' => 'LOINC'
                      },    
  'HISTORYPRESENTILLNESS' => { 'code' => '10164-2',  
                               'display_name' => 'HISTORY OF PRESENT ILLNESS',
                               'code_system' => '2.16.840.1.113883.6.1',
                               'code_system_name' => 'LOINC'
                             },    
  'HISTORYPASTILLNESS' => { 'code' => '11348-0',  
                            'display_name' => 'HISTORY OF PAST ILLNESS',
                            'code_system' => '2.16.840.1.113883.6.1',
                            'code_system_name' => 'LOINC'
                          },      
  'HISTORYPREGNANCY' => { 'code' => '10162-6',  
                          'display_name' => 'HISTORY OF PREGNANCIES',
                          'code_system' => '2.16.840.1.113883.6.1',
                          'code_system_name' => 'LOINC'
                        },      
  'IMMUNIZATIONS' => { 'code' => '11369-6',  
                       'display_name' => 'HISTORY OF IMMUNIZATIONS',
                       'code_system' => '2.16.840.1.113883.6.1',
                       'code_system_name' => 'LOINC'
                     },   
#  'INTRAVENEOUSFLUIDS' => { 'code' => 'XIVFLU-X',  
  'INTRAVENEOUSFLUIDS' => { 'code' => 'X-IVFLU', 
                            'display_name' => 'INTRAVENOUS FLUID ADMINISTERED',
                            'code_system' => '2.16.840.1.113883.6.1',
                            'code_system_name' => 'LOINC'
                          },        
  'LISTOFSURGERIES' => { 'code' => '47519-4',  
                         'display_name' => 'HISTORY OF PRIOR SURGERIES',
                         'code_system' => '2.16.840.1.113883.6.1',
                         'code_system_name' => 'LOINC'
                       },            
  'MEDICATIONS' => { 'code' => '10160-0',  
                     'display_name' => 'HISTORY OF MEDICATION USE',
                     'code_system' => '2.16.840.1.113883.6.1',
                     'code_system_name' => 'LOINC'
                   },  
  'MEDICATIONSADMIN' => { 'code' => '18610-6',
                          'display_name' => 'MEDICATION ADMINISTERED',
                          'code_system' => '2.16.840.1.113883.6.1',
                          'code_system_name' => 'LOINC'
                        },    
  'PROCEDURES' => { 'code' => '29544-3',   
                    'display_name' => 'PROCEDURES AND INTERVENTIONS',
                    'code_system' => '2.16.840.1.113883.6.1',
                    'code_system_name' => 'LOINC'
                  },  
  'REASONFORVISIT' => { 'code' => '29299-6',  
                        'display_name' => 'REASON FOR VISIT',
                        'code_system' => '2.16.840.1.113883.6.1',
                        'code_system_name' => 'LOINC'
                      },        
  'SOCIALHISTORY' => { 'code' => '29762-2', 
                       'display_name' => 'SOCIAL HISTORY',  
                       'code_system' => '2.16.840.1.113883.6.1',
                       'code_system_name' => 'LOINC'
                     },    
  'TRANSPORTMODE' => { 'code' => '11459-5',  
                       'display_name' => 'TRANSPORT MODE',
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
  'ALERTS'   =>   [ 'Substance', 'Reaction', 'Status' ],
  'MEDICATIONS' => [ 'Medication', 'Instructions', 'Start Date', 'Status' ],
  'VITALSIGNS' =>  [ 'Date', 'Blood Pressure', 'Temperature', 'Pulse', 'Respiration', 'O2 Saturation' ],
};
 
# drs table fields to read and display
use constant DRS_FIELDS => [ 'last', 'first', 'num', 'hospid', 'npi', 'init' ];

# Default values for staff
use constant DEFAULT_STAFF => {
  'num'   => 0,
  'first' => 'System',
  'last'  => 'System',
  'init'  => 'System',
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
        'QW' => [ ['effectiveTime','xsi:type','PIVL_TS','institutionSpecified','true','operator','A'],
                  ['period', 'value','1','unit','w'],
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
    
# Lazy lookups (with caching) are performed on drs entries.  Values are cached
# in this hash table.  Include values for an empty entry and drs.num 0
our %STAFF = (
  0  => DEFAULT_STAFF,
  '' => DEFAULT_STAFF,
);

my $RXNORM; ## rxnorm object ##
my $OPTIONS;
my $DRUG_SYSTEM;
my $DOMAIN_CODES = {};

sub new {
	my $class   = shift;
	my $args    = shift;
	my $self    = {};

	bless( $self, $class );
	return ( ref $self eq __PACKAGE__ ? $self->_init($args) : undef );
}

## _init() initializes
##
## Arguments 2
##	1. object
##	2. argument hash
##
## Returns object
##
sub _init {
	my $self = shift;
	my $args = shift;

	$self->_set_confidential_codes($args);
	$self->{'db'} = (defined $args->{'dbh'} ? $args->{'dbh'} : TPED::DB->new());
	$OPTIONS         = ( ref $args->{'options'} eq 'HASH' ? $args->{'options'} : {});
	eval { $RXNORM = RXNorm->new() };
	return undef unless ( $self->_set_drugsystem_name() );

	return ( ref $OPTIONS eq 'HASH'   && 
		 scalar(keys %{$OPTIONS}) && 
		 ! $@ && ref $RXNORM eq 'RXNorm' ? $self : undef
	);
	return (ref $OPTIONS eq 'HASH' && scalar(keys %{$OPTIONS}) ? $self : undef);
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

## Returns domain code settings
## 	1. 'confidentiality' returns hash with OID, code and display name
##
sub _get_domain_codes {
	shift if (ref $_[0] eq __PACKAGE__);
	return (exists $DOMAIN_CODES->{$_[0]} && $DOMAIN_CODES->{$_[0]} =~ /\S/ ? $DOMAIN_CODES->{$_[0]} : ''); 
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

sub process_ccd{
  my ( $self, $heap, $ibex ) = @_;

  # define the Rxnorm object   
  #$self->{rx_object} = RXNorm->new( $heap->{'dbh'} );
   
  $self->_reset();
  $self->process_patients($heap, $ibex );
  
  my %attribs = (
     'xmlns' => 'urn:hl7-org:v3',
     'xmlns:voc' => 'urn:hl7-org:v3/voc',
     'xmlns:xsi' => 'http://www.w3.org/2001/XMLSchema-instance',
#     'xsi:schemaLocation' => 'urn:hl7-org:v3 CDA.xsd'
     'xsi:schemaLocation' => 'urn:hl7-org:v3 http://reg2.nist.gov:8080/hitspValidation/schema/cdar2/infrastructure/cda/CDA.xds'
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

# Method:  process_patients
#
# Purpose: Generate the chart XML output for each patient in the patient list
#
# Params:  None
#
# Returns: None
sub process_patients {
  my $self = shift;
  my $heap = shift;
  my $ibex = shift;
  my $results = [];

  # Patient should be in hst 
	my $sql = "SELECT ".COLUMNS.",exitdate FROM hst WHERE ibex='$ibex' AND site > 0";
  eval{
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

	$DOMAIN_CODES->{'confidentiality_code'}->{ 'code'}    = $confidentiality_code;
	$DOMAIN_CODES->{'confidentiality_code'}->{ 'display'} = ( $confidentiality_code eq 'N' ? 'Normal' : 'Restricted' );


	## Picis registered OID
	##
	$self->{'orgid'} = $self->_get_opt_val('s'.$pat->{'site'}) || PICIS_OID;

	$self->{'site'} = $pat->{ 'site' };
	$self->{ 'org' } = $self->_setup_org();  
	$self->{ 'org' }->{'name'} =~ s/\_/ /g;  
  
	my $chartxml = $heap->{'paths'}->{'root'}.'temp'.${IBEX::DIR}.'_ccd_'.$ibex.'.xml';
	my $exfile = $heap->{'paths'}->{'root'} . 'root'.${IBEX::DIR}.'ibex5l.ibx';
	my $experl = $Config{'perlpath'};
	my $PGMDIR = $heap->{'paths'}->{'root'}.'root';	
	my $USER = 1;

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

	# idx information to send out the display name
	$self->_idx_lookup('BE','unit_lookup');
	##  NEED "S" prescription -- here for "BS" medication
  #	$self->_idx_lookup('BS','sched_lookup');
	$self->_idx_lookup('S','sched_lookup');	
  $self->_idx_lookup('AC','route_lookup');	
	
	my $PARMS = 'p='.$ibex;
	open(CHART,">$chartxml");
  open(XMLPROG, "$experl -I$PGMDIR $exfile $PARMS $USER |"
  ); 
  my $startxml = 0;
    	while(<XMLPROG>){
    		if($_ =~ /^\<\?xml/){ $startxml = 1; }
    		if($startxml == 0){  next; }
 	   		print CHART $_; 
      	} 
	  	close(XMLPROG);
     	close(CHART);

  my $xp;
	eval{
		$xp = XML::XPath->new(filename=>$chartxml);
	};

	if ($@) {
		return 1;	
	}    
	
  $self->_make_cda_header($pat);
  $self->_make_cda_body($pat,$xp);    
   
  return;
}

# Method:  _escape
#
# Purpose: Remove/convert characters in a scalar to prevent the scalar
#          breaking the XML output
#
# Params:  0: Scalar to process
#
# Returns: Processed scalar
sub _escape {
  my ($self, $value) = @_;

  $value = IBEX::Escape::xml_escape($value, 0);
  $value =~ s/\s+$//;

  return $value;
}

# Method:  _escape_attrib
#
# Purpose: Remove/convert characters in an attribute scalar to prevent the
#          scalar breaking the XML output
#
# Params:  0: Scalar to process
#
# Returns: Processed scalar
sub _escape_attrib {
  my ($self, $value) = @_;

  return $self->_escape( $value );
}

# Method: _get_uuid
#
# Purpose: Generate a uuid
#
# Params:  0: 
#
# Returns: uuid in 36 byte string
#
sub _get_uuid {
	## Generate UUID for message
	my $uuid128;
	my $string36byte;
	my $rc = UUID::generate($uuid128);
	UUID::unparse($uuid128, $string36byte);
  return $string36byte;	
}

# Method: _idx_lookup
#
# Purpose: Lookup the idx values and store them.
#
# Params:  0: Code in idx table
#          1: Name where the information will be stored in $self
#
# Returns: Requested value
sub _idx_lookup {
  my ( $self, $code, $cache_name ) = @_;

    my $sql = "SELECT id,name FROM idx WHERE site=$self->{'site'} AND type='$code'";
	  my $results  = [];

    eval{$results = $self->{'db'}->exec_sql($sql)};
    if ( $@ ) { 
  	  print STDERR __PACKAGE__."::_idx_lookup() $@".(caller())[0]."\r\n";
    }
    foreach ( @{$results} ) {
      $self->{ $cache_name }->{ $_->{ 'id' } } = $_->{ 'name' };
    }     
}
# Method:  _make_acuityAssessment
#
# Purpose: Generate the XML for the acuity assessment section of the CDA
#
# Params:  0: Hash of discrete override values
#          1: Xpath information 
#          2: Object for xpath
#
# Returns: XML tag scalar
sub _make_acuityAssessment {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'ACUITYASSESSMENTS';
  my @parent;
#  push @parent,'1.3.6.1.4.1.19376.1.5.3.1.1.13.3.1';
  
  # build tags for component/section
  $self->_make_section_header($section, \@parent);
  
  # get the data
  my ( @context, $text, $code);
  my $path = $xpaths->{'acuityassessment'};
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));
  if ($code) {
    push( @xml, $self->_make_tag_and_attribs( 'content', 'ID','aa1')); 
  }   
    push( @xml, $self->_escape($text));
  if ($code) {       
    push( @xml, $self->_make_tag_and_attribs( '/content'));   
  }
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	

  if ($code) {
    push( @xml, $self->_make_tag_and_attribs('entry'),"\n" ); 
    push( @xml,
            $self->_make_tag_and_attribs('observation',
                   'classCode','OBS',
                   'moodCode', 'EVN'),"\n"      
        );                                                    
    push( @xml, $self->_make_fulltag_and_attribs('templateId',
                  'root','1.3.6.1.4.1.19376.1.5.3.1.1.13.3.1'),"\n"
       );   
    my $rootid = $self->_get_uuid(); 
    push( @xml, $self->_make_fulltag_and_attribs('id',
                  'root',$rootid,
                  'extension','Urgency',),"\n"
          );   
                
    push( @xml,$self->_make_tag_and_attribs('code',
                             'code',$code,
                             'displayName', $text,
                             'codeSystem','2.16.840.1.113883.6.96'  ,
                             'codeSystemName','SNOMED CT'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'originalText'));
    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#aa1'));    
    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
    push( @xml, $self->_make_tag_and_attribs( '/originalText'), "\n");   
    push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" ); 
      
    push( @xml, $self->_make_tag_and_attribs( 'text'));
    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#aa1'));    
    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
    push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 
    
    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
    if ($pat->{'exitdate'}) {
    	push( @xml, $self->_make_fulltag_and_attribs( 'low', 'value', $pat->{'ibex'}),"\n" ); 
      push( @xml, $self->_make_fulltag_and_attribs( 'high', 'value', $pat->{'exitdate'}),"\n" );
    } else {
      push( @xml, $self->_make_fulltag_and_attribs( 'high', 'nullFlavor', 'UNK'),"\n" );  
    }      
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );          
    
     
    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );      
    push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );     

  }                                                             	
                                                       
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();    	

}

# Method:  _make_reasonForVisit
#
# Purpose: Generate the XML for the family history Section of the CCD 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_reasonForVisit {
	my ( $self, $xpaths, $xpathobj ) = @_;  
  my @xml;
  my $section = 'REASONFORVISIT';

  # build tags for component/section
  $self->_make_section_header($section);    
  
  # get the data here 
  my ( @context, $text);
#  foreach my $key (sort keys %{$xpaths->{'reasonforvisit'}}) {
  	## define the path 
  	my $xmlpath = '/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="1" and section="TRIAGE" and sub_section="COMMENT"]/data/text';
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $text .= $nn->string_value;	
		}   
#	}
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );    	
  push( @xml, $self->_make_tag('text',$text ) );                                                           
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();   
}

# Method:  _make_alerts
#
# Purpose: Generate the XML for the alerts Section of the CCD 
#
# Params:  0: Hash of discrete override values
#          1: Xpath information 
#          2: Object for xpath
#
# Returns: XML tag scalar
sub _make_alerts {
	my ( $self, $overides, $xpaths, $xpathobj) = @_;
  my @xml;

  my @parent;
  push @parent, '2.16.840.1.113883.10.20.1.2';  
  
  $self->_make_section_header('ALERTS', \@parent);
  $self->_make_text_table_header('ALERTS');

  my ( @context, @drugid, @druginfo, @drugstatus, @drugname, @drugcmt, @drugdate);
  foreach my $key (sort keys %{$xpaths->{'alert'}}) {
  	## get the drug id field
  	my $xmlpath = $xpaths->{'alert'}->{$key}->{'xmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  push @drugid, $nn->string_value;	
		}     	

		## 
		## get all the text fields 	
		## @druginfo contains one @list for each row
		## @list positions 
		##   0 - name of drug
		##   1 - date entered
		##   2 - user entered
		##   3 - comment 
		##  
		if ($key eq '_01a') {  # Active current medications only
    	my $xmlpath = $xpaths->{'alert'}->{$key}->{'descxmladdress'};
    	my $nodeset = $xpathobj->find($xmlpath,@context); 
  		foreach my $nn (@{$nodeset}){
  	    my @list = split(/\n/,$nn->string_value);
  	    push @druginfo, [ @list ];
  		}   
  	}			
    ## get the status	
    my $xmlpath = $xpaths->{'alert'}->{$key}->{'descxmladdress'};
  	$xmlpath .= '/@is_inactive'; 
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
			my $status = $nn->string_value =~ /\S/  ? 'Inactive' : 'Active';
		  push @drugstatus, $status;	
		}		
  } # end foreach
	  
  ## build the rows for text display
  my ( @rows, $cnt );
  my $rowtotal = $#drugid;
  if ($rowtotal < 0) {
    push @rows, [ 'No Known Allergies', '&#160;', '&#160;' ];
  } else {  
    for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
      push @rows, [ "alg-$cnt|".$druginfo[$cnt][0], $druginfo[$cnt][3], "cstat-$cnt|".$drugstatus[$cnt] ];
    }
  }
  
  $self->_make_text_table_body('ALERTS',\@rows);
 
  # build array of discrete data 
  my $rootid;
  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
    my $ref = '#alg-'.$cnt;    	
    push( @xml, $self->_make_tag_and_attribs('entry'),"\n" ); 
    push( @xml, $self->_make_tag_and_attribs('act',
                'classCode','ACT',
                'moodCode', 'EVN'),"\n"
        );  
            
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.27'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.5.1'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.5.3'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.18'),"\n" ); 
     
    push( @xml,$self->_make_fulltag_and_attribs('id','root','ignore',
                                 'extension','ignore'),"\n" );                                  
    push( @xml,$self->_make_fulltag_and_attribs('code','nullFlavor','NA'),"\n" );
    push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','active'),"\n" ); 
    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );       
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" ); 
                                        
    push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','SUBJ',
                             'inversionInd','false'),"\n" );    
    push( @xml, $self->_make_tag_and_attribs( 'observation','classCode','OBS','moodCode','EVN'),"\n" ); 
#    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.18'),"\n" );    
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.6'),"\n" );       
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.28'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.5'),"\n" ); 
                 

           
    push( @xml,$self->_make_fulltag_and_attribs('id','root','ignore',
                                 'extension','ignore'),"\n" );     
                                                              
    push( @xml,$self->_make_fulltag_and_attribs('code','code','ALG',
                                  'codeSystem','2.16.840.1.113883.5.4',
                                  'codeSystemName','ObservationIntoleranceType'),"\n"
                     );
    push( @xml, $self->_make_tag_and_attribs('text') ); 
    push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );    
    push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );          	 	                     
            
    push( @xml,$self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'high', 'nullFlavor', 'UNK'),"\n" );     
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" ); 
    push( @xml,$self->_make_fulltag_and_attribs('value',
                       'xsi:type','CD',),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'participant','typeCode','CSM'),"\n" );  
    push( @xml, $self->_make_tag_and_attribs( 'participantRole','classCode','MANU'),"\n" );  
    push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );    
    push( @xml, $self->_make_tag_and_attribs( 'playingEntity','classCode','MMAT'),"\n" );  
    if ($drugid[$cnt] =~ /ft/i ) {
     # push( @xml, $self->_make_tag_and_attribs('code','code','IGNORE', 'codeSystem','2.16.840.1.113883.6.88' ),"\n" ); 
      push( @xml, $self->_make_tag_and_attribs('code'),"\n" );
      push( @xml, $self->_make_tag_and_attribs('originalText') ); 
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );    
      push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );       
      push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );     	
    	
      push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]));             
    } else {
     # push( @xml, $self->_make_tag_and_attribs('code','code','IGNORE', 'codeSystem','2.16.840.1.113883.6.88' ),"\n" ); 
      push( @xml, $self->_make_tag_and_attribs('code'),"\n" ); 
      push( @xml, $self->_make_tag_and_attribs('originalText') ); 
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );     
      push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );       
      push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );     	
    	    	
    	push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]));      
#      ### Will be changed to coded when RXnorm available/or how to code for multum/FDB codeSystem
#      ### 1) get the multum number from multum DB multum_denorm table send in drugid
#      push( @xml, $self->_make_tag_and_attribs( 'code',
#      	               'code',$drugid[$cnt],
#                       'codeSystem','2.16.840.1.113883.6.96',
#                       'displayName',$druginfo[$cnt][0]),"\n" );   
#      push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );                               	
    }
    push( @xml, $self->_make_tag_and_attribs( '/playingEntity'),"\n" );   
    push( @xml, $self->_make_tag_and_attribs( '/participantRole'),"\n" );          
    push( @xml, $self->_make_tag_and_attribs( '/participant'),"\n" );     
     
    push( @xml, $self->_make_tag_and_attribs( 'entryRelationship',
                                 'typeCode','SUBJ'),"\n" );   
    push( @xml, $self->_make_tag_and_attribs( 'observation','classCode','OBS','moodCode','EVN'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.28'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.54'),"\n" );               
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.5'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.6'),"\n" ); 
    $rootid = $self->_get_uuid();      
    push( @xml, $self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('code','code','64572001',
                       'codeSystem','2.16.840.1.113883.6.96',
                       'codeSystemName', 'SNOMED CT'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('text') );  
    push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );      
    push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );    
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs('low','nullFlavor','UNK'),"\n" );
    push( @xml, $self->_make_tag_and_attribs('/effectiveTime'),"\n" );
        
    push( @xml,$self->_make_fulltag_and_attribs('value',
                       'xsi:type','CD',
                       'code','282100009',
                       'codeSystem','2.16.840.1.113883.6.96',
                       'displayName','Adverse reaction to substance'),"\n" );
           
  	## process the drugname
    push( @xml, $self->_make_tag_and_attribs( 'participant','typeCode','CSM'),"\n" );  
    push( @xml, $self->_make_tag_and_attribs( 'participantRole','classCode','MANU'),"\n" );  
    push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );    
    push( @xml, $self->_make_tag_and_attribs( 'playingEntity','classCode','MMAT'),"\n" );  
    if ($drugid[$cnt] =~ /ft/i ) {
      push( @xml, $self->_make_tag_and_attribs('code','code','UNK', 'codeSystem','2.16.840.1.113883.6.88' ),"\n" ); 
      push( @xml, $self->_make_tag_and_attribs('originalText') ); 
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );    
      push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );       
      push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );     	
    	
      push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]));             
    } else {
 	## Flag value used to create un-coded entry
	##
	my $code_convert_flag = 0;

	if ( scalar(@drugid) ) {
		## Default code system is rxnorm
		##
		if ( $drugid[$cnt] =~ /^(r|l)/i ) {
			## FDB coding system
			##
			my $conv = $self->_convert_drugcode($drugid[$cnt]);

			if ( ref $conv eq 'HASH' && $conv->{'code'} ) {
				## Set flag value code coverted
				##
				$code_convert_flag = 1;

				$conv->{'description'} = ( $conv->{'description'} =~ /\S/ ? 
							   $conv->{'description'}         : 
							   $druginfo[$cnt]->[0]
				);
	
				push ( @xml, $self->_make_tag_and_attribs('code',
					  'code'          , $conv->{'code'}, 
					  'codeSystemName', uc( $self->_get_opt_val('drugsystemoutput') ),
					  'codeSystem'    , $self->_get_codesystem_oid(), 
					  'displayName'   , $conv->{'description'}
					  ),"\n"
				);
				push( @xml, $self->_make_tag( 'originalText',$druginfo[$cnt]->[0]) );      
				push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );     	
				push( @xml, $self->_make_tag( 'name',$conv->{'description'}) );      
			}
		} else {
			## Multum logic would go hear when tables are implemented
		  }
	}

	unless ( $code_convert_flag ) {
		push( @xml, $self->_make_tag_and_attribs('code'),"\n" );
		push( @xml, $self->_make_tag_and_attribs('originalText') ); 
		push( @xml, $self->_make_fulltag_and_attribs('reference','value',$ref) );     
		push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );       
		push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );     	
		push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]));      
	}  
    }

    push( @xml, $self->_make_tag_and_attribs( '/playingEntity'),"\n" );   
    push( @xml, $self->_make_tag_and_attribs( '/participantRole'),"\n" );          
    push( @xml, $self->_make_tag_and_attribs( '/participant'),"\n" );  
    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );       
    ## process the comment(reaction)           		                    		
  
    if ($druginfo[$cnt][3]) { 
      push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','MFST'),"\n" );              
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.6.1'),"\n" );        

      
      push( @xml, $self->_make_tag_and_attribs( 'observation',
                              'classCode','OBS',
                              'moodCode','EVN'),"\n" );  
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.54'),"\n" );           
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.28'),"\n" );        
      push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.5'),"\n" );  
      push( @xml,$self->_make_fulltag_and_attribs('id','root','ignore',
                                 'extension','ignore'),"\n" );           
      push( @xml, $self->_make_fulltag_and_attribs('code','code','418799008',
                               'displayName','Condition',
                               'codeSystem','2.16.840.1.113883.6.96',
                               'codeSystemName','SNOMED CT'),"\n" );
      my $comment = 'comm-'.$cnt;
      push( @xml, $self->_make_tag_and_attribs( 'text') );   
      push( @xml, $self->_make_fulltag_and_attribs( 'reference','value',$comment) );  
      push( @xml, $self->_escape($druginfo[$cnt][3]));         
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );
      push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );  
      push( @xml,$self->_make_tag_and_attribs('effectiveTime'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('low','nullFlavor','UNK'),"\n" );
      push( @xml,$self->_make_fulltag_and_attribs('high','nullFlavor','UNK'),"\n" );      
      push( @xml, $self->_make_tag_and_attribs('/effectiveTime'),"\n" );
        
      push( @xml,$self->_make_tag_and_attribs('value',
                       'xsi:type','CD',
                       'code','ignore',
                       'codeSystem','2.16.840.1.113883.6.96',
                       'codeSystemName','SNOMED-CT',
                       'displayName','hives'),"\n" );
      push( @xml, $self->_make_tag_and_attribs('originalText') ); 
      push( @xml, $self->_make_fulltag_and_attribs('reference','value',$comment) );    
      push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );  
      push( @xml, $self->_make_tag_and_attribs( '/value'),"\n" );                  
                          
      push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
      push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );   
    }  	
 
    ## process the status at a later time
    push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','REFR'),"\n" );  
    push( @xml, $self->_make_tag_and_attribs( 'observation',
                            'classCode','OBS',
                            'moodCode','EVN'),"\n" );  
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.39'),"\n" );    
    push( @xml, $self->_make_fulltag_and_attribs('code',
                          'code','33999-4',
                          'codeSystem','2.16.840.1.113883.6.1',
                          'displayName','Status'),"\n" );

    my $stat = 'cstat-'.$cnt;
    push( @xml, $self->_make_tag_and_attribs( 'text') );   
    push( @xml, $self->_make_fulltag_and_attribs( 'reference','value',$stat) );    
    push( @xml, $self->_make_tag_and_attribs( '/text') );
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );
    
    push( @xml, $self->_make_fulltag_and_attribs('value', 'xsi:type','CD',
                                   'code','55561003',
                                   'displayName','Active',
                                   'codeSystem','2.16.840.1.113883.6.96',
                                   'codeSystemName','SNOMED CT') ,"\n" );
             
    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );
       	
    push( @xml, $self->_make_tag_and_attribs( '/observation'),"\n" );       
    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );    
    push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );
  }        
                                                               
  push( @{ $self->{ 'XML' } }, @xml );  
  
  $self->_make_section_footer();         
      
}

# Method:  _make_hdr_author
#
# Purpose: Generate an XML block for the header section of author
#          The author element represents the humans and/or machines that authored the document.
#
# Params:  0:  patient hash
#
# Returns: Tag block XML scalar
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

# Method:  _make_block_and_attribs
#
# Purpose: Generate an XML block (tags with child tags) scalar (which
#          optionally contains one or more name="value" pairs within it)
#
# Params:  0:  No escape flag (if set, the value is not escaped)
#          1:  Tag name
#          2:  Tag value
#          3+: List of name, value pairs of attributes
#
# Returns: Tag block XML scalar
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

# Method:  _make_cda_body
#
# Purpose: Generate XML for ccd document body
#
# Params:  0: 
#
# Returns: Documents and forms XML scalar
sub _make_cda_body {
  my ( $self, $pat, $xp) = @_;
  my $sql;
  my %sections;
	my $results  = [];   
	$sql = "SELECT id,description,xmladdress,descxmladdress,datexmladdress,dtype,cdasection
	          FROM cli where cdasection <> ''";      
  eval{ $results = $self->{'db'}->exec_sql($sql)};
  if ( $@ ) { 
    print STDERR __PACKAGE__."::_make_cda_body() $@".(caller())[0]."\r\n";
  }  
  
  foreach ( @{$results} ) {
        	$sections{$_->{'cdasection'}}{$_->{'id'}} = $_;       		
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
  
  $self->_make_chiefComplaint(\%sections,$xp);
  $self->_make_reasonForVisit(\%sections,$xp);
  $self->_make_transportationMode(\%sections,$xp);    
  $self->_make_presentIllnessHistory(\%sections,$xp);  
#  $self->_make_pastIllnessHistory();  
#  $self->_make_listOfSurgeries(); 
#  $self->_make_immunizations();  
#  $self->_make_familyHistory();  
#  $self->_make_socialHistory();  
#  $self->_make_pregnancyHistory();
  $self->_make_medications($pat,\%overides,\%sections,$xp);    
  $self->_make_alerts(\%overides,\%sections,$xp);    
  $self->_make_acuityAssessment($pat,\%sections,$xp,);  
  $self->_make_vitalSigns(\%sections,$xp); 
#  $self->_make_assessments();  
  $self->_make_procedures($pat,\%sections,$xp);  
#  $self->_make_medicationsAdministered();     
#  $self->_make_IVFluidsAdministered(); 
  $self->_make_disposition(\%sections,$xp); 
  @xml = ();

  push( @xml, $self->_make_tag_and_attribs( '/structuredBody'),"\n" );
  push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" );  
 
  push( @{ $self->{ 'XML' } }, @xml );         
}

# Method:  _make_cda_header
#
# Purpose: Generate XML for ccd docment
#
# Params:  0: Patient information hash ref
#
# Returns: Documents and forms XML scalar
sub _make_cda_header {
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
          $self->_make_fulltag_and_attribs('typeId',  
              'root','2.16.840.1.113883.1.3',
              'extension','POCD_HD000040'), "\n" 
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',  
              'root','1.3.6.1.4.1.19376.1.5.3.1.1.1'), "\n" 
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',  
              'root','1.3.6.1.4.1.19376.1.5.3.1.1.13.1.3'), "\n"  
      ); 
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',  
              'root','2.16.840.1.113883.10.20.10'), "\n" 
      );
  push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',  
              'root','2.16.840.1.113883.10.20.20'), "\n"  
      );                 
    push(
        @xml,
          $self->_make_fulltag_and_attribs('templateId',  
              'root','2.16.840.1.113883.10.20.30'), "\n" 
      );
      
  my $rootid = $self->_get_uuid();
  push(
        @xml,
          $self->_make_fulltag_and_attribs('id', 
              'root',$rootid), "\n"         
      );     
  push(
        @xml,
          $self->_make_fulltag_and_attribs('code',  
              'code','X-TRIAGE',
              'codeSystem','2.16.840.1.113883.6.1',
              'codeSystemName','LOINC',              
              'displayName','Triage Note'), "\n" 
      );        
  push(
        @xml,
          $self->_make_tag('title', 'Composite Triage and Nursing Note')
      );
      
  ### need to add the offset for timezone to effectiveTime
  ### sprintf - length of 5 needed to account for the sign
  my $offset= IBEX::Time::utc_offset();  
  $offset .= '00'; 
  $offset = sprintf("%05d", $offset);
	my $confidential_code = $self->_get_domain_codes('confidentiality_code');
  push(
        @xml,
          $self->_make_fulltag_and_attribs('effectiveTime', 'value', 
              IBEX::Time::timestamp().$offset ), "\n" 
      );  
    
  ## codes for confidentiality - N=normal R=restricted
  ##
  push(
        @xml,
          $self->_make_fulltag_and_attribs('confidentialityCode',  
             'code', $confidential_code->{'code'}, 
             'displayName', $confidential_code->{'display'},             
             'codeSystem', $confidential_code->{'oidcodesystem'},
             'codeSystemName', $confidential_code->{'codesystemname'}),"\n"
      );   
                                        
  push(
        @xml,
          $self->_make_fulltag_and_attribs('languageCode',  
             'code', 'en-US'), "\n" 
      );        

  push( @{ $self->{ 'XML' } }, @xml );                   

  $self->_make_hdr_recordTarget($pat);
  $self->_make_hdr_author($pat);  
  $self->_make_hdr_informant();  
  $self->_make_hdr_custodian();  
  $self->_make_hdr_legalAuthenticator();   
# $self->_make_hdr_participant();  
  $self->_make_hdr_documentationOf($pat);      
}

# Method:  _make_hdr_custodian
#
# Purpose: Generate an XML block for the header section of custodian
#          The custodian element represents the organization that is in charge of maintaining the document.
#
# Params:  0:  
#
# Returns: Tag block XML scalar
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
      
  ### the root is the value assigned to the organization        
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

# Method:  _make_hdr_documentationOf
#
# Purpose: Generate an XML block for the header section of documentationOf
#          These elements describe the encounter during which the subject was seen 
#          and may include a code to describe the encounter as well as identifying 
#          the provider, location, time. 
#
# Params:  0:  patient hash
#
# Returns: Tag block XML scalar
sub _make_hdr_documentationOf {
  my ( $self, $pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('documentationOf'),"\n"
      );
  ##     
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
  if ($pat->{'exitdate'} ) {
    push(
          @xml,
            $self->_make_fulltag_and_attribs('high',  
               'value',$pat->{'exitdate'}),"\n" 
        ); 
  }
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
      
  ### the root is the value assigned to the organization        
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

# Method:  _make_assessments
#
# Purpose: Generate the XML for the assessments section of the CDA 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_assessments {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'ASSESSMENTS';
  my $path = $xpaths->{'assessment'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $text);
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	  
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_familyHistory
#
# Purpose: Generate the XML for the family history Section of the CCD 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_familyHistory {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'FAMILYHISTORY';
  my $path = $xpaths->{'familyhistory'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	                           
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();    
}

# Method:  _make_chiefComplaint
#
# Purpose: Generate the XML for the chief complaint section of the CDA 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_chiefComplaint {
	my ( $self, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'CHIEFCOMPLAINT';

  # build tags for component/section
  $self->_make_section_header($section);  
  
  # get the data
  my ( @context, $text);
  foreach my $key (sort keys %{$xpaths->{'chiefcomplaint'}}) {
  	## get the drug id field
  	my $xmlpath = $xpaths->{'chiefcomplaint'}->{$key}->{'xmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $text .= $nn->string_value;	
		}   
	}
	if (! $text) {
		$text = 'No information available';
	}
	
	push( @xml, $self->_make_tag('title',TITLE->{$section}) ); 	
  push( @xml, $self->_make_tag('text',$text ) );                                                           
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();    
}

# Method:  _make_immunizations
#
# Purpose: Generate the XML for the Immunizations Section of the CCD 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_immunizations {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'IMMUNIZATIONS';
  my $path = $xpaths->{'immunizations'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	                                           
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_hdr_informat
#
# Purpose: Generate an XML block for the header section of informant
#          The informant element represents person, organization or reference for the 
#          information source of the document.
#
# Params:  0:  
#
# Returns: Tag block XML scalar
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


# Method:  _make_hdr_legalAuthenticator
#
# Purpose: Generate an XML block for the header section of legalAuthenticator
#          This element declares the entity that is legally empowered to authenticate 
#          the contents of the document. This entity must be an individual and cannot 
#          be an organization or institution.
#
# Params:  0:  
#
# Returns: Tag block XML scalar
sub _make_hdr_legalAuthenticator {
  my ( $self,$pat ) = @_;
  my @xml;
  push(
        @xml,
          $self->_make_tag_and_attribs('legalAuthenticator'),"\n"
      ); 
  my $currtime = IBEX::Time::timestamp();
  push( @xml, $self->_make_fulltag_and_attribs('time','value', $currtime), "\n" );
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
  ### root needs to be the value for the organization   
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

# Method:  _make_presentIllnessHistory
#
# Purpose: Generate the XML for the history for present illness section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_presentIllnessHistory {
	my ( $self, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'HISTORYPRESENTILLNESS';

  # build tags for component/section
  $self->_make_section_header($section);  
    
  # get the data
  my ( @context, $text);
#  foreach my $key (sort keys %{$xpaths->{'presentillnesshistory'}}) {
  	## get the drug id field
  	my $xmlpath = '/ibex_medical_charts/ibex_medical_chart/chart/entry[@num="1" and section="TRIAGE" and sub_section="TRIAGE NOTES"]/data/text';
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $text .= $nn->string_value;	
		}   
#	}
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );   	
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	                
                                                      
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_medicationsAdministered
#
# Purpose: Generate the XML for the medications administered section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_medicationsAdministered {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'MEDICATIONSADMIN';
  my $path = $xpaths->{'medicationsadmin'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	                           
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_medications
#
# Purpose: Generate the XML for the Medications Section of the CCD 
#
# Params:  0: Patient information hash
#          1: Hash of discrete override values
#          2: Xpath information 
#          3: Object for xpath
#
# Returns: XML tag scalar
sub _make_medications {
	my ( $self, $pat, $overides, $xpaths, $xpathobj) = @_;
  my @xml;
  
  my @parent;
  push @parent, '2.16.840.1.113883.10.20.1.8';
  $self->_make_section_header('MEDICATIONS', \@parent);
  $self->_make_text_table_header('MEDICATIONS');
  
  my ( @druginfo, @context, @drugid, @drugtext, @drugstatus, @drugdate);
  foreach my $key (sort keys %{$xpaths->{'medications'}}) {
  	## get the drug id field
  	my $xmlpath = $xpaths->{'medications'}->{$key}->{'xmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  push @drugid, $nn->string_value;	
		} 
		## get all the text fields 	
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
				
    ## get the status	
    my $xmlpath = $xpaths->{'medications'}->{$key}->{'descxmladdress'};
       ## the @ allows a look back to the 'parent' level
  	$xmlpath .= '/@is_inactive'; 
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
			my $status = $nn->string_value =~ /\S/  ? 'Inactive' : 'Active';			
		  push @drugstatus, $status;	
		}		
						
   	## get the date
    my $xmlpath = $xpaths->{'medications'}->{$key}->{'datexmladdress'};
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
			my $date = $nn->string_value;
			my $datestr = ($date =~ /\d+/) ? IBEX::Time::date2str($date,1) : '&#160;' ;	
		  push @drugdate, $datestr;	
		}      	 
								   
  } # end foreach

  ## build the rows for text display
  my ( @rows, $cnt );
  my $rowtotal = $#drugid;
  if ($rowtotal < 0) {
    push @rows, [ 'No Known Medications', '&#160;', '&#160;','&#160;' ];
  } else {  
    for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
     push @rows, [ "med-$cnt|".$druginfo[$cnt][0], "medcmt-$cnt|".$drugtext[$cnt], $drugdate[$cnt], $drugstatus[$cnt] ];     
    }
  }
  
  $self->_make_text_table_body('MEDICATIONS',\@rows);
  
  ## build the array for discrete data
  #$self->_make_hdr_informant($pat);  
  
  for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
    push( @xml, $self->_make_tag_and_attribs('entry', 'typeCode','DRIV' ),"\n" ); 
    push( @xml, $self->_make_tag_and_attribs('substanceAdministration',
                 'classCode','SBADM',
                 'moodCode', 'EVN'),"\n"      
      );        
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','2.16.840.1.113883.10.20.1.24'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.7'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.7.1'),"\n" );      
    
    my $rootid = $self->_get_uuid();      
    push( @xml,$self->_make_fulltag_and_attribs('id','root',$rootid),"\n" );  
    push( @xml, $self->_make_fulltag_and_attribs('statusCode','code','completed'),"\n" );  

    #EFFECTIVE - START/STOP TIME
    push( @xml, $self->_make_tag_and_attribs('effectiveTime', 'xsi:type','IVL_TS'), "\n");
    push( @xml, $self->_make_fulltag_and_attribs('low','nullFlavor','UNK'), "\n");
    push( @xml, $self->_make_fulltag_and_attribs('high','nullFlavor','UNK'), "\n");
    push( @xml, $self->_make_tag_and_attribs('/effectiveTime'), "\n");
    ### EFFECTIVE TIME     
    $self->{addtocomment} = '';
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

    ### ROUTE CODES  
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

    ### doseQuantity CODES 
    if ($druginfo[$cnt][5]) {
    	push( @xml, $self->_make_fulltag_and_attribs( 'doseQuantity', 'value', $druginfo[$cnt][5] ), "\n" );  
    }

    ### administrationUnitCode CODES 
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
    push( @xml, $self->_make_fulltag_and_attribs('templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.7.2'),"\n" ); 
    push( @xml, $self->_make_tag_and_attribs( 'manufacturedMaterial' ), "\n" );

    ## only using freetext drugs 
    my $ref = '#med-'.$cnt;    
    #  push( @xml, $self->_make_tag_and_attribs('code','code','', 'codeSystem','2.16.840.1.113883.6.88', 'codeSystemName', 'RxNorm'),"\n" ); 
    #  push( @xml, $self->_make_tag_and_attribs('code','code','', 'codeSystem','2.16.840.1.113883.6.69', 'codeSystemName', 'NDC'),"\n" ); 
    #  push( @xml, $self->_make_tag_and_attribs('code','code','', 'codeSystem','2.16.840.1.113883.6.63', 'codeSystemName', 'FDDC'),"\n" );     
    #push( @xml, $self->_make_tag_and_attribs('code','code','UNK', 'codeSystem','2.16.840.1.113883.6.88', 'codeSystemName', 'RxNorm'),"\n" ); 


 	if ( scalar(@drugid) ) {
		## Default code system is rxnorm
		##
		if ( $drugid[$cnt] =~ /^(r|l)/i ) {
			## FDB coding system
			##
			my $conv = $self->_convert_drugcode($drugid[$cnt]);
			if ( ref $conv eq 'HASH' && $conv->{'code'} ) {

				$conv->{'description'} = ( $conv->{'description'} =~ /\S/ ? 
							   $conv->{'description'}         : 
							   $druginfo[$cnt]->[0]
				);

				push ( @xml, $self->_make_tag_and_attribs('code',
									  'code'          , $conv->{'code'}, 
									  'codeSystemName', uc( $self->_get_opt_val('drugsystemoutput') ),
									  'codeSystem'    , $self->_get_codesystem_oid(), 
									  'displayName'   , $conv->{'description'}
									  ),"\n"
				);
			} else {
    				push( @xml, $self->_make_tag_and_attribs('code'),"\n" );
		  	  }
		} else {
			## Multum logic would go hear but only FDB required for this version
			##
    			push( @xml, $self->_make_tag_and_attribs('code'),"\n" );
		  }
	} else {
    		push( @xml, $self->_make_tag_and_attribs('code'),"\n" ); 
	  }
    push( @xml, $self->_make_tag_and_attribs('originalText'),"\n" ); 
    push( @xml, $self->_make_tag_and_attribs('reference','value',$ref),"\n" ); 
    push( @xml, $self->_make_tag_and_attribs( '/reference'),"\n" );      
    push( @xml, $self->_make_tag_and_attribs( '/originalText'),"\n" );       
    push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" );     	    
    push( @xml, $self->_make_tag( 'name',$druginfo[$cnt][0]) );      
    ### add RXNorm processing here later. 
    push( @xml, $self->_make_tag_and_attribs( '/manufacturedMaterial' ), "\n" );  
    push( @xml, $self->_make_tag_and_attribs( '/manufacturedProduct' ), "\n" );  
    push( @xml, $self->_make_tag_and_attribs( '/consumable' ), "\n" ); 
    
    if ($self->{'addtocomment'}) {
      push( @xml, $self->_make_tag_and_attribs( 'entryRelationship','typeCode','SUBJ','inversionInd', 'true'),"\n" ); 
      push( @xml, $self->_make_tag_and_attribs( 'act','classCode','ACT','moodCode', 'INT'),"\n" );  
      push( @xml, $self->_make_fulltag_and_attribs( 'templateId','root','2.16.840.1.113883.10.20.1.49'),"\n" );  
      push( @xml, $self->_make_fulltag_and_attribs( 'templateId','root','1.3.6.1.4.1.19376.1.5.3.1.4.3'),"\n" );                  
      push( @xml, $self->_make_fulltag_and_attribs( 'code',
                             'code','PINSTRUCT',
                             'codeSystem','1.3.6.1.4.1.19376.1.5.3.2',
                             'codeSystemName','IHEActCode'),"\n" );         
      push( @xml, $self->_make_tag_and_attribs( 'text') );  
      push( @xml, $self->_make_fulltag_and_attribs( 'reference','value',"#medcmt_$cnt") );  
      push( @xml, $self->_make_tag_and_attribs( '/text'),"\n" );          
      push( @xml, $self->_make_fulltag_and_attribs( 'statusCode','code','completed'),"\n" );   
      push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" ); 
      push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );      
    }   
         	                                                  
    ### precondition 
    ## <value xsi:type="CE" code="56018004" codeSystem="2.16.840.1.113883.6.96"  displayName="Wheezing"/>    
    if ( $druginfo[$cnt][4] ){
      push( @xml, $self->_make_tag_and_attribs( 'precondition' ), "\n" );  
      push( @xml, $self->_make_tag_and_attribs( 'criterion' ), "\n" );  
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

# Method:  _make_hdr_participant
#
# Purpose: Generate an XML block for the header section of participant
#          The participant element represents one or more next of kin
#          typeCode= 'IND' -> indirect participant 
#          classCode= 'NOK' -> next of kin
#          classCode= 'ECON' -> emergency contact 
#          classCode= 'CAREGIVER' -> caregiver
#
# Params:  0:  
#
# Returns: Tag block XML scalar
sub _make_hdr_participant {
  my ( $self,$pat ) = @_;
  my @xml;
  
  ### need to do a foreach if multi persons to display
  ### need to find next of kin from the INS segments of the HL7
  push(
        @xml,
          $self->_make_tag_and_attribs('participant'),"\n"
      );    
  push(
        @xml,
          $self->_make_tag_and_attribs('associatedEntity',
                'classCode','NOK'),"\n"
      ); 

  push( @xml, $self->_make_tag_and_attribs( '/associatedEntity'),"\n" );  
  push( @xml, $self->_make_tag_and_attribs( '/participant'),"\n" );           
           
  push( @{ $self->{ 'XML' } }, @xml );        	
	
}

# Method:  _make_pastIllnessHistory
#
# Purpose: Generate the XML for the history of past illnesses section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_pastIllnessHistory {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'HISTORYPASTILLNESS';
  my $path = $xpaths->{'historypastillness'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	            
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_listOfSurgeries
#
# Purpose: Generate the XML for the list of surgeries section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_listOfSurgeries {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'LISTOFSURGERIES';
  my $path = $xpaths->{'listofsurgeries'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	  
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_hdr_recordTarget
#
# Purpose: Generate the XML for the recordTarget.
#          The recordTarget represents the person to whom chart this document belongs.
#
# Params:  0: 
#
# Returns: XML tag scalar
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
   	push( @xml, $self->_make_tag('city',$pat->{'city'}) );
   	push( @xml, $self->_make_tag('state',$pat->{'state'}) );
   	push( @xml, $self->_make_tag('postalCode',$pat->{'zip'}) );    	    
    push( @xml, $self->_make_tag_and_attribs('/addr'),"\n" );  
  } else { 
  	push( @xml, $self->_make_fulltag_and_attribs('addr'),"\n" );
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
               'codeSystem','2.16.840.1.113883.19.5'),"\n"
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
  ### root should be the one assigned to the organization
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

# Method:  _make_pregnancyHistory
#
# Purpose: Generate the XML for the history of pregnancy section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_pregnancyHistory {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'HISTORYPREGNANCY';
  my $path = $xpaths->{'historypregnancy'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	                                       
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_procedures
#
# Purpose: Generate the XML for the procedures Section of the CCD 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_procedures {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'PROCEDURES';
  my $path = $xpaths->{'procedures'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
#  foreach my $key (sort keys %{$path}) {
#  	## get the procedures
#  	my $xmlpath = $path->{$key}->{'xmladdress'};
#  	$xmlpath =~ s/\s+$//;
#  	$xmlpath =~ s/\n//;    	
#  	my $nodeset = $xpathobj->find($xmlpath,@context); 
#		foreach my $nn (@{$nodeset}){
#		  $code .= $nn->string_value;	
#		}   
#	}
#  foreach my $key (sort keys %{$path}) {
#  	## get the urgency desc 
#  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
#  	$xmlpath2 =~ s/\s+$//;
#  	$xmlpath2 =~ s/\n//;    	
#  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
#		foreach my $nn2 (@{$nodeset2}){
#		  $text .= $nn2->string_value;	
#		}   
#	}	

  my $xmlpath = '/ibex_medical_charts/ibex_medical_chart/orders/order/order_description'; 	
  my $nodeset = $xpathobj->find($xmlpath,@context); 
	foreach my $nn (@{$nodeset}){
		if ( $text =~ /\S/) {$text .= ': ';}
	  $text .= $nn->string_value;	
	}   	

	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text', 'ID', 'pr1'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	         

  
#  ## build the discrete data
  if ( $text ) {
   	if ( $code eq '') { $code = 'undefined'};
    push( @xml, $self->_make_tag_and_attribs('entry'),"\n" );    	
    push( @xml, $self->_make_tag_and_attribs('procedure',
                      'classCode','PROC',
                      'moodCode','EVN'),"\n" ); 

    push( @xml, $self->_make_fulltag_and_attribs('templateId',
                  'root','1.3.6.1.4.1.19376.1.5.3.1.4.19'),"\n" );

# only for moodCode = 'EVN'
    push( @xml, $self->_make_fulltag_and_attribs('templateId',
                  'root','2.16.840.1.113883.10.20.1.29'),"\n" );
# only for moodCode = 'INT'
#    push( @xml, $self->_make_fulltag_and_attribs('templateId',
#                  'root','1.3.6.1.4.1.19376.1.5.3.1.4.19'),"\n" );

    my $rootid = $self->_get_uuid(); 
    push( @xml, $self->_make_fulltag_and_attribs('id',
                  'root',$rootid,
                  'extension','procedures',),"\n" );   
    push( @xml,$self->_make_fulltag_and_attribs('code',
                             'code',$code,
#                             'displayName', $text,
                             'codeSystem','2.16.840.1.113883.5.4',
                             'codeSystemName','ActCode'),"\n" );                              
    push( @xml, $self->_make_tag_and_attribs( 'text'));
    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#pr1'));    
    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
    push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 
    push( @xml, $self->_make_fulltag_and_attribs( 'statusCode', 'code', 'completed'),"\n" );

   my $procdate = '20100206120000';
###   NEED the Disposition TIME !!!        
    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'high', 'value', $procdate),"\n" );         
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );   

#  these may be present -- priority code required for INT
#    push( @xml, $self->_make_fulltag_and_attribs( 'priorityCode', 'valuecode', ''),"\n" );   
#    push( @xml, $self->_make_fulltag_and_attribs( 'approachSiteCode', 
#                'code', '',
#                'displayName','',
#                'codeSystem','',
#                'codeSystemName, ''),"\n" );  
#    push( @xml, $self->_make_fulltag_and_attribs( 'targetSiteCode', 
#                'code', '',
#                'displayName','',
#                'codeSystem','',
#                'codeSystemName, ''),"\n" );                    
#  <author />
#  <informant />
#  <entryRelationship typeCode='COMP' inversionInd='true'>
#    <act classCode='ACT' moodCode=''>
#      <templateId root='1.3.6.1.4.1.19376.1.5.3.1.4.4.1'/>
#      <id root='' extension=''/>
#    </act>
#  </entryRelationship>
#  <entryRelationship typeCode='RSON'>
#    <act classCode='ACT' moodCode='EVN'>
#      <templateId root='1.3.6.1.4.1.19376.1.5.3.1.4.4.1'/>
#      <id root='' extension=''/>
#    </act>
#  </entryRelationship>
    push( @xml, $self->_make_tag_and_attribs( '/procedure'),"\n" );  
    push( @xml, $self->_make_tag_and_attribs('/entry'),"\n" );              
  }
  push( @{ $self->{ 'XML' } }, @xml );   
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _make_IVFluidsAdministered
#
# Purpose: Generate the XML for the IV Fluids section of the CDA
#          Represents the specific reason for which the summarization was generated.
#          typeCode = 'DRIV' -> Derived
#          typeCode = 'RSON' -> Reason
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_IVFluidsAdministered {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'INTRAVENEOUSFLUIDS';
  my $path = $xpaths->{'intraveneousfluids'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	        
  push( @{ $self->{ 'XML' } }, @xml );  
  
  $self->_make_section_footer(); 
}

# Method:  _make_tag
#
# Purpose: Generate a tag with a given name and value
#
# Params:  0: Tag name
#          1: Tag value
#
# Returns: XML tag scalar
sub _make_tag {
  my ( $self, $name, $value ) = @_;

  return
   join( '',
          '<', $name, '>', $self->_escape( $value ),
          '</', $name, '>', "\n" );
}

# Method:  _make_tag_and_attribs
#
# Purpose: Generate an XML tag scalar (which optionally contains one or more
#          name="value" pairs within it)
#
# Params:  0: Tag name
#          1: List of attribute names and values
#
# Returns: Tag and attributes XML scalar
sub _make_tag_and_attribs {
  my $self = shift;
  my $name = shift;
  my ( $ix, @att );

  # Only process @_ if it has an even length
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

# Method:  _make_fulltag_and_attribs
#
# Purpose: Generate an XML tag scalar (which optionally contains one or more
#          name="value" pairs within it)
#
# Params:  0: Tag name
#          1: List of attribute names and values
#
# Returns: Tag and attributes XML scalar
sub _make_fulltag_and_attribs {
  my $self = shift;
  my $name = shift;
  my ( $ix, @att );

  # Only process @_ if it has an even length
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
# Method:  _make_text_table_body
#
# Purpose: Generate the XML for a user viewable text display of table body
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_text_table_body {
	my ( $self, $section, $rows) = @_;
	my @xml; 

  push( @xml, $self->_make_tag_and_attribs('tbody'),"\n" );  
  
  foreach my $datarows ( @{$rows} ) {
    push( @xml, $self->_make_tag_and_attribs('tr'),"\n" );  
    foreach my $value ( @{$datarows} ) {    	
    	if ($value =~ /\|/) {
    		my ($id ,$data ) = split(/\|/,$value);
    		$id = $self->_escape($id);
    		$data= $self->_escape($data);    		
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
   
# Method:  _make_text_table_header
#
# Purpose: Generate the XML for a user viewable text display in table format 
#
# Params:  0: 
#
# Returns: XML tag scalar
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

# Method:  _make_user
#
# Purpose: Generate a user block (type varies based on input tag name) XML
#          scalar or list of element scalars
#
# Params:  0: Tag name
#          1: drs.num value
#          2: Separate element flag.  If provided, this routine will
#             return a list of element scalars where each element's name
#             and value are the name and value of what would normally be
#             included in the element as attributes.  The first element
#             will be the element in its usual format (with attributes)
#
# Returns: User block XML scalar or list of scalars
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

# Method:  _reset
#
# Purpose: Reset object information that should get reset after a call to
#          output()
#
# Params:  None
#
# Returns: None
sub _reset {
  my $self = shift;
  $self->{ 'patient_count' } = 0;
  $self->{ 'XML' }           = [];

  return;
}

# Method:  _setup_org
#
# Purpose: Set up and return org table information hash ref for object.  Tries
#          to use provided hash ref and will look up any columns that it needs
#          if they are not provided.
#
# Params:  0: Options hash ref (might contain 'org' key)
#
# Returns: Org table information hash ref
sub _setup_org {
  my $self    = shift;
  my $results = [];
  my @columns =
    qw(root anyname1 anyname2 anyname3 anyname4 anyname5 anyname6
    anyname7 anyname8 admitcs exitcs paycs concs racecs langcs
    ttrancs dtrancs urgcs anycs1 anycs2 anycs3 anycs4 anycs5
    anycs6 anycs7 anycs8 admdoc attdoc refdoc callbackcs vscs
    nctcs site name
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

# Method:  _make_transportationMode
#
# Purpose: Generate the XML for the Transportation mode section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_transportationMode {
  my $self = shift;
  my $xpaths = shift;
  my $xpathobj = shift;  
  my @xml;
 
  my $section = 'TRANSPORTMODE';
  my @parent;

  # build tags for component/section
  $self->_make_section_header($section, \@parent);   
                
  # get the data here 
  my ( @context, $text, $code);
  my $path = $xpaths->{'transportmode'};

  foreach my $key (keys %{$path}) {
  	## get the transport code field
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;  	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}  
	}

  foreach my $key (keys %{$path}) {
  	## get the transport description field		
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/^\s+//;  	
  	$xmlpath2 =~ s/\s+$//;  
  	$xmlpath2 =~ s/\n//;    		
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   		 
	}
	if (! $text) {
		$text = 'No information available';
	}
	
	push( @xml, $self->_make_tag('title',TITLE->{$section}) ); 
  push( @xml, $self->_make_tag_and_attribs( 'text'));
  if ($code) {
    push( @xml, $self->_make_tag_and_attribs( 'content', 'ID','tm1')); 
  }   
    push( @xml, $text);
  if ($code) {       
    push( @xml, $self->_make_tag_and_attribs( '/content'));   
  }
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	
  if ($code) {
    push( @xml, $self->_make_tag_and_attribs('entry'),"\n" ); 
    push( @xml,
            $self->_make_tag_and_attribs('act',
                   'classCode','ACT',
                   'moodCode', 'EVN'),"\n"      
        );  
                                                  
    push( @xml, $self->_make_fulltag_and_attribs('templateId',
                  'root','1.3.6.1.4.1.19376.1.5.3.1.1.10.4.1'),"\n"
       );   
    my $rootid = $self->_get_uuid(); 
    push( @xml, $self->_make_fulltag_and_attribs('id',
                  'root',$rootid,
                  'extension','Triage_trans',),"\n"
          );   
                
    push( @xml,$self->_make_tag_and_attribs('code',
                             'code',$code,
                             'displayName', $text,
                             'codeSystem','2.16.840.1.113883.6.102.4.2',
                             'codeSystemName','DEEDS4.02'),"\n" );
    push( @xml, $self->_make_tag_and_attribs( 'originalText'));
    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#tm1'));    
    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
    push( @xml, $self->_make_tag_and_attribs( '/originalText'), "\n");   
    push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" ); 
      
    push( @xml, $self->_make_tag_and_attribs( 'text'));
    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#tm1'));    
    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
    push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 
    
    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'high', 'nullFlavor', 'UNK'),"\n" );         
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );          
    
     
    push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );      
    push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );     
  }                                                             
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();   
}

# Method:  _make_disposition
#
# Purpose: Generate the XML for the Disposition section of the CDA
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_disposition {
  my $self = shift;
  my $xpaths = shift;
  my $xpathobj = shift;  
  my @xml;
 
  my $section = 'DISPOSITION';
  my @parent;
# push @parent,'1.3.6.1.4.1.19376.1.5.3.1.1.10.4.2';
  # build tags for component/section
  $self->_make_section_header($section, \@parent);   
                
  # get the data here 
  my ( @context, $text, $code, $dispodate);
  my $path = $xpaths->{'disposition'};

  foreach my $key (keys %{$path}) {
  	## get the disposition code field
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;  	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}  
	}

  foreach my $key (keys %{$path}) {
  	## get the disposition description field		
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/^\s+//;  	
  	$xmlpath2 =~ s/\s+$//;  
  	$xmlpath2 =~ s/\n//;    		
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   		 
	}
	
	 	## get the date 	
  my $path2 = $xpaths->{'dispodate'};		 	
  foreach my $key (keys %{$path2}) {	 	 	
  	my $xmlpath = $path2->{$key}->{'xmladdress'};
  	$xmlpath .= '/@entry_timestamp';   	
   	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
			my $date = $nn->string_value;
			$dispodate = ($date =~ /\d+/) ? IBEX::Time::date2str($date,1) : '&#160;' ;	
		}  
	}
  if ($dispodate eq '') {
  	$dispodate = '20100206120000';
  }
	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) ); 
  push( @xml, $self->_make_tag_and_attribs( 'text'));
  push( @xml, $text);
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	
  
  if ($code) {
    push( @xml, $self->_make_tag_and_attribs('entry'),"\n" ); 
    push( @xml,
            $self->_make_tag_and_attribs('act',
                   'classCode','ACT',
                   'moodCode', 'EVN'),"\n"      
        );  

    push( @xml, $self->_make_fulltag_and_attribs('templateId',
                  'root','1.3.6.1.4.1.19376.1.5.3.1.1.10.4.2'),"\n" );
    my $rootid = $self->_get_uuid(); 
    push( @xml, $self->_make_fulltag_and_attribs('id',
                  'root',$rootid,
                  'extension','Disposition',),"\n" );   
    push( @xml,$self->_make_fulltag_and_attribs('code',
                             'code',$code,
                             'displayName', $text,
                             'codeSystem','2.16.840.1.113883.6.102.4.2',
                             'codeSystemName','DEEDS8.02'),"\n" );                              
    push( @xml, $self->_make_tag_and_attribs( 'text'));
    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#tm1'));    
    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
    push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 
    
    push( @xml, $self->_make_fulltag_and_attribs( 'statusCode', 'code', 'completed'),"\n" );


###   NEED the Disposition TIME !!!        
    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );
    push( @xml, $self->_make_fulltag_and_attribs( 'high', 'value', $dispodate),"\n" );         
    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );      
                 
### person who dispositioned the patient 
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
          $self->_make_tag_and_attribs('assignedPerson'),"\n" 
      );  
                 
  push(
        @xml,
          $self->_make_tag('name', $self->{'org'}->{'name'})
      ); 

  push( @xml, $self->_make_tag_and_attribs( '/assignedPerson'),"\n" );  
  push( @xml, $self->_make_tag_and_attribs( '/assignedEntity'),"\n" );    
  push( @xml, $self->_make_tag_and_attribs( '/performer'),"\n" );         
  
  
# USED for person receiving the patient
    push( @xml, $self->_make_tag_and_attribs( 'participant','typeCode','RCV'),"\n" );  
   
    push( @xml, $self->_make_fulltag_and_attribs('time', 'value', $dispodate),"\n" );       
    push( @xml, $self->_make_tag_and_attribs( 'participantRole','classCode','ROL'),"\n" );  
      push(
        @xml,
          $self->_make_fulltag_and_attribs('id',  
             'root',$self->{'orgid'}),"\n"
      );     
    push( @xml, $self->_make_fulltag_and_attribs('addr', 'nullFlavor', 'UNK'),"\n" ); 
    push( @xml, $self->_make_fulltag_and_attribs('telecom', 'nullFlavor', 'UNK'),"\n" );    
    push( @xml, $self->_make_tag_and_attribs( 'playingEntity'),"\n" );  
    push( @xml, $self->_make_tag_and_attribs('name', ) );
        push( @xml, 'some name' );
    push( @xml, $self->_make_tag_and_attribs('/name', ),"\n" );    
    push( @xml, $self->_make_tag_and_attribs( '/playingEntity'),"\n" );   
    push( @xml, $self->_make_tag_and_attribs( '/participantRole'),"\n" );          
    push( @xml, $self->_make_tag_and_attribs( '/participant'),"\n" );  

# used for a Transfer to another facility   
#    push( @xml, $self->_make_tag_and_attribs( 'entryRelationship', 'typeCode', 'COMP'),"\n" );                 
#    push( @xml,
#            $self->_make_tag_and_attribs('act',
#                   'classCode','ACT'),"\n"      
#        );                                       
#### OLD BELOW FOR TRIAGE TRANSPORT                                                 
#    push( @xml, $self->_make_fulltag_and_attribs('templateId',
#                  'root','1.3.6.1.4.1.19376.1.5.3.1.1.10.4.1'),"\n"
#       );   
#    my $rootid = $self->_get_uuid(); 
#    push( @xml, $self->_make_fulltag_and_attribs('id',
#                  'root',$rootid,
#                  'extension','Triage_trans',),"\n"
#          );   
#                
#    push( @xml,$self->_make_tag_and_attribs('code',
#                             'code',$code,
#                             'displayName', $text,
#                             'codeSystem','2.16.840.1.113883.6.102.4.2',
#                             'codeSystemName','DEEDS4.02'),"\n" );
#    push( @xml, $self->_make_tag_and_attribs( 'originalText'));
#    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#tm1'));    
#    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
#    push( @xml, $self->_make_tag_and_attribs( '/originalText'), "\n");   
#    push( @xml, $self->_make_tag_and_attribs( '/code'),"\n" ); 
#      
#    push( @xml, $self->_make_tag_and_attribs( 'text'));
#    push( @xml, $self->_make_tag_and_attribs( 'reference', 'value','#tm1'));    
#    push( @xml, $self->_make_tag_and_attribs( '/reference'));   
#    push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 
#    
#    push( @xml, $self->_make_tag_and_attribs( 'effectiveTime'),"\n" );
#    push( @xml, $self->_make_fulltag_and_attribs( 'low', 'nullFlavor', 'UNK'),"\n" );
#    push( @xml, $self->_make_fulltag_and_attribs( 'high', 'nullFlavor', 'UNK'),"\n" );         
#    push( @xml, $self->_make_tag_and_attribs( '/effectiveTime'),"\n" );          
#  
#    push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );      
#    push( @xml, $self->_make_tag_and_attribs( '/entryRelationship'),"\n" );      
     
    push( @xml, $self->_make_tag_and_attribs( '/act'),"\n" );      
    push( @xml, $self->_make_tag_and_attribs( '/entry'),"\n" );     
  }                                                             
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();   
}


# Method:  _make_section_footer
#
# Purpose: Generate the XML for the end a section
#          Builds closing component and section tags,
#        
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_section_footer {
	my ( $self ) = @_;
	my @xml; 	

  push( @xml, $self->_make_tag_and_attribs( '/section'),"\n" );  
  push( @xml, $self->_make_tag_and_attribs( '/component'),"\n" ); 
    
  push( @{ $self->{ 'XML' } }, @xml );       	  
}   

# Method:  _make_section_header
#
# Purpose: Generate the XML for the start of each section
#          Builds the comment title, initial component and section tags,
#          templateid, and section code and codesystem 
#
# Params:  0: 
#
# Returns: XML tag scalar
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
  if ($section eq 'disposition') {
	  my $rootid = $self->_get_uuid(); 
    push( @xml, $self->_make_fulltag_and_attribs('id',
                  'root',$rootid,
                  'extension','Disposition'),"\n" ); 	  
  }                    
  push( @xml, $self->_make_fulltag_and_attribs('code',
                 'code',SECTION_CODE->{$section}->{'code'},
                 'displayName',SECTION_CODE->{$section}->{'display_name'},                 
                 'codeSystem', SECTION_CODE->{$section}->{'code_system'},
                 'codeSystemName', SECTION_CODE->{$section}->{'code_system_name'} ), "\n"                    
      ); 
  push( @{ $self->{ 'XML' } }, @xml );       	  
}

# Method:  _make_socialHistory
#
# Purpose: Generate the XML for the social history Section of the CCD 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_socialHistory {
	my ( $self, $pat, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'SOCIALHISTORY';
  my $path = $xpaths->{'socialhistory'};  

  # build tags for component/section
  $self->_make_section_header($section);
  
  # get the data
  my ( @context, $text, $code);
    
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath = $path->{$key}->{'xmladdress'};
  	$xmlpath =~ s/\s+$//;
  	$xmlpath =~ s/\n//;    	
  	my $nodeset = $xpathobj->find($xmlpath,@context); 
		foreach my $nn (@{$nodeset}){
		  $code .= $nn->string_value;	
		}   
	}
  foreach my $key (sort keys %{$path}) {
  	## get the urgency desc 
  	my $xmlpath2 = $path->{$key}->{'descxmladdress'};
  	$xmlpath2 =~ s/\s+$//;
  	$xmlpath2 =~ s/\n//;    	
  	my $nodeset2 = $xpathobj->find($xmlpath2,@context); 
		foreach my $nn2 (@{$nodeset2}){
		  $text .= $nn2->string_value;	
		}   
	}	
	if (! $text) {
		$text = 'No information available';
	}

	push( @xml, $self->_make_tag('title',TITLE->{$section}) );  
  push( @xml, $self->_make_tag_and_attribs( 'text'));   
  push( @xml, $self->_escape($text));
  push( @xml, $self->_make_tag_and_attribs( '/text'), "\n"); 	              
  push( @{ $self->{ 'XML' } }, @xml );  
  
  # build end tag for component/section
  $self->_make_section_footer();     
}

# Method:  _staff_lookup
#
# Purpose: If necessary, look up the caregiver information for a given drs.num.
#          Uses caching, so if the value has been previously retrieved, it is
#          returned from the cache.
#
# Params:  0: drs.num value
#
# Returns: Caregiver information hash ref
sub _staff_lookup {
  my ( $self, $drsnum ) = @_;

  # Allow the return of all blank values if an undefined drs.num
  # value is passed in.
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

# Method:  _strip_markup
#
# Purpose: Strip markup from an element scalar
#
# Params:  0: Element scalar
#
# Returns: Modified element scalar
sub _strip_markup {
  my $ele = shift;

  $ele =~ s/\<LF\>/\n/g;
  $ele =~ s/\<BR\>/\n/gi;
  $ele =~ s/\<(\/)?pre\>//gi;
  $ele =~ s/<SPAN [^>]*>/ /g;
  $ele =~ s/<\/SPAN>/ /g;
  $ele =~ s/<NEWPAGE>/ /g;

  return $ele;
}

# Method:  _username
#
# Purpose: Return the user name (last, first) for a given drs.num value
#
# Params:  0: drs.num
#
# Returns: User name
sub _username {
  my ($self, $usernum) = @_;

  return '' unless $usernum;

  return $self->_escape(   $STAFF{ $usernum }{ 'last' } . ', '
                  . $STAFF{ $usernum }{ 'first' } );
}

# Method:  _make_vitalSigns
#
# Purpose: Generate the XML for the Vital Signs Section of the CCD 
#
# Params:  0: 
#
# Returns: XML tag scalar
sub _make_vitalSigns {
	my ( $self, $xpaths, $xpathobj ) = @_; 
  my @xml;
  my $section = 'VITALSIGNS';
  my $path = $xpaths->{'vitalsigns'};  
  my @parent;
   push @parent, '1.3.6.1.4.1.19376.1.5.3.1.3.25';  
   push @parent, '2.16.840.1.113883.10.20.1.16';
 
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
    	    my ($mm, $dd, $yy) = split('/',$dt);    	    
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
  if ($rowtotal < 0) {
    push @rows, [ 'No Known Vital Signs', '&#160;', '&#160;','&#160;', '&#160;','&#160;'];
  } else {  
    for ( $cnt = 0; $cnt <= $rowtotal; $cnt++ ) {
     push @rows, [ $DATETIME[$cnt], "bp-$cnt|".$BP[$cnt], "temp-$cnt|".$TEMP[$cnt], "pulse-$cnt|".$PULSE[$cnt], "resp-$cnt|".$RESP[$cnt], "o2sat-$cnt|".$O2SAT[$cnt]];     
    }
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

# Method:  _write_chart_view
#
# Purpose: Write a chart view entry to the patient's chart
#
# Params:  0: EMR object
#
# Returns: None
sub _write_chart_view {
  my ( $self, $EMR ) = @_;

  $EMR->write_lines(IBEX::EMR::Line->new({'sys_date' => IBEX::Time::timestamp(),
                                          'user'     => $self->{'user'},
                                          'nct'      => IBEX::EMR::NCT_CHART_VIEW,
                                          'section'  => IBEX::EMR::SECT_ADMIN,
                                          'part'     => 'CHART VIEW',
                                          'data'     => {'chart_writer' => uc(IBEX::EMR::Line::DataSegment::TYPE_TEXT()),
                                                         'value'        => 'XML View',
                                                        },
                                         }));

  return;
}

## _convert_drugcode()
##	- this method will convert the FDB drug code to rxnorm or custom
##
## parameters - 2
##	1. object
##	2. FDB RHICL code
##	
sub _convert_drugcode {
	my $self   = shift;
	my $code   = shift;

	## special if a client wants gcn sequence id sent back
	## this condition section is dependant on one option
	## drugsystemoutput having the fdb_gcnseq value
	##
	if ( $self->_get_opt_val('drugsystemoutput') =~ /fdb_gcnseq/i) {
		my $dbh = $self->{'db'};
		my $sql = "SELECT TOP 1 multum FROM multum_denorm WHERE drug = '$code'";

		my $gcn_value;
		eval {
			$gcn_value = $dbh->exec_sql($sql,'multum')->[0]->{'multum'};
		};

		if ($@) {
			print STDERR __PACKAGE__." - Failed custom convertion $code to GCN Sequence value $@\r\n";
			return '';
		}

		return {'code' => $gcn_value, 'description' => '' };
	}

	## Normal conversion from here 
	##
	my $result;
	my $rxn_object = $self->_get_rxnorm();
	
	eval {
		$result = $rxn_object->convert( {
				   'from'  => $self->_get_drugsystem_name(),
				   'to'    => 'rxnorm',
				   'code'  => $code}
		);
	};

	print STDERR __PACKAGE__." - $@\r\n" if ($@);

	return ( ref $result eq 'HASH' && ! $@ ? $result : '' );	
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

