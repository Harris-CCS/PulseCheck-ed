############################################################################
## CLASS DataModel::ClinicalDocument
############################################################################
package DataModel::ClinicalDocument;

use strict;

use Encode;
use Win32;

use XML::Simple;
use DBI;
use PackageConfiguration;
use Entity::Visit;
use Entity::CodedValue;
use Entity::Device;

use DataModel;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************
our @ISA = ('DataModel');
our $AUTOLOAD;

##**************************************************************************
## CONSTANTS
##**************************************************************************
use constant {
    NCT_ADDENDUM             => 225,
    NCT_ADMISSION_REQUEST    => 223,
    NCT_ALLERGY              => 19,
    NCT_ATTENDING            => 212,
    NCT_CALL_BACK            => 211,
    NCT_CHART_FAX            => 8,    
    NCT_CHART_PRINT          => 7,
    NCT_CHART_VIEW           => 5,
    NCT_DIG_SIG              => 6,
    NCT_DISPOSITION          => 16,
    NCT_EKG_INTERPRETATION   => 201,
    NCT_FLOWSHEET_VS         => 10,
    NCT_FLOWSHEET            => 11,
    NCT_FORM                 => 20,
    NCT_IMAGING              => 21,
    NCT_INACTIVE             => -1,
    NCT_INSTRUCTION          => 17,
    NCT_KNOWN_ALLERGY        => 209,
    NCT_LAB_INTERPRETATION   => 203,
    NCT_MED_ADMIN            => 217,
    NCT_MED_REC              => 218,
    NCT_MED_SVC              => 210,
    NCT_MEDICATIONS          => 216,
    NCT_ORDERS               => 205,
    NCT_PAST_MEDICAL_HISTORY => 3,
    NCT_PATIENT_DATA_CHANGE  => 9,
    NCT_PHYSICAL_EXAM        => 4,
    NCT_PHYSICIAN_ADDENDUM   => 226,
    NCT_PRESCRIPTION         => 15,
    NCT_RAD_INTERPRETATION   => 204,
    NCT_ROS                  => 2,
    NCT_RX                   => 15,
    NCT_TRIAGE               => 1,
};

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $visit) = @_;
    my $configuration = new PackageConfiguration(
                    'package' => 'clinical_document'
                );
    my $self = bless({ 'configuration' => $configuration } => $class);
    
    my $sql_username = $configuration->get('sql_username');
    my $sql_password = $configuration->get('sql_password');
    $self->{'dbi'} = DBI->connect_cached("dbi:ODBC:ibex", $sql_username, $sql_password) ||
        die __PACKAGE__."::init: failed to connect to database";
    $self->set('visit', $visit);
    $self->_set_patient_and_visit();
    $self->_set_header();
    $self->_set_content();
    
    return $self;
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD get_header
##--------------------------------------------------------------------------
sub get_header {
    my ($self) = @_;
    return $self->get('header');
}

##--------------------------------------------------------------------------
## METHOD get_patient
##--------------------------------------------------------------------------
sub get_patient {
    my ($self) = @_;
    return $self->get('visit')->get('patient');    
}

##--------------------------------------------------------------------------
## METHOD get_visit
##--------------------------------------------------------------------------
sub get_visit {
    my ($self) = @_;
    return $self->get('visit');
}

##**************************************************************************
## PRIVATE METHODS
##**************************************************************************
sub _set_header {
    my ($self) = @_;
    
    my $visit = $self->get('visit');
    my $ibex = $visit->get('id');
    my $org = $visit->get('organization');
    my $site = $org->get('id')->get('code');
    my $org_name = $org->get_name();
    my @now = localtime(time);
    
    my $author_id = { 'code' => Win32::NodeName(), 'code_system' => $site};
    my $author = new Entity::Device ({
            'id'            => $author_id,
            'manufacturer'  => 'Picis Inc.',
            'software'      => 'PulseCheck ED 5.1',
        });
    $self->set('header', {
        'id'        => new Entity::CodedValue({'code' => $ibex, 'code_system' => $site}),
        'code'      => new Entity::CodedValue({
                        code => "00000-0",
                        code_system => "2.16.840.1.113883.6.1"}),
        'confidentiality' => new Entity::CodedValue({
                        'code' => 'N',
                        'code_system' => '2.16.840.1.113883.5.25',
                    }),
        'author'    => $author,
        'title'     => '',
        'time'      => sprintf("%d%02d%02d%02d%02d%02d",
                        $now[5] + 1900, $now[4] + 1, $now[3], $now[2], $now[1], $now[0]),
    });    
}

sub _set_patient_and_visit {
    my ($self) = @_;
    
    my $visit = $self->get('visit'); 
    my $ibex = $visit->get('id')->get('code') ||
        die __PACKAGE__."::_set_visit: ibex number is not defined";
    my $site_id = $visit->get('organization')->get('id') ||
        die __PACKAGE__."::_set_visit: site number is not defined";
    my $site = $site_id->get('code');
    
    my @cols = qw(unit person withdraw medrec site fname lname mname suffix
                 gender dob doctor race ethnicity complaint primarynurse
                 triagenurse chargenurse exitcode phone);
    my $pat_hst_cols = join(",", @cols).',phone AS p_phone,zip AS p_zip';
    my $sql = "SELECT p.".join(",p.", @cols).
                       ",addr1,addr2,city,state,zip,county,h_phone,w_phone,p_phone,p_zip,o.name AS org_name FROM
                      ((SELECT ".$pat_hst_cols." FROM pat WHERE ibex='$ibex' AND site='$site'
                        UNION ALL SELECT ".$pat_hst_cols." FROM hst WHERE ibex='$ibex' AND site='$site') AS p
                            LEFT JOIN adr AS a ON p.medrec=a.medrec AND p.site=a.site
                            LEFT JOIN org AS o ON p.site=o.site)";
    my $ref = $self->_query_row($sql);
    defined($ref->{'medrec'})
        || die __PACKAGE__."::_set_visit: patient not found";
    
    my $patient = $visit->get("patient");

    $patient->set('id', {'code' => $ref->{'medrec'}, 'code_system' => 'local'});
    $patient->set('gender', {'code' => $ref->{'gender'}, 'code_system' => 'local'});
    $patient->set('race', {'code' => $ref->{'race'}, 'code_system' => 'local'});
    $patient->set('ethnicity', {'code' => $ref->{'ethnicity'}, 'code_system' => 'local'});
    $patient->set('date_of_birth', $ref->{'dob'});    
    $patient->set('home_phone', $ref->{'h_phone'} || $ref->{'p_phone'});
    $patient->set('work_phone', $ref->{'w_phone'});
    
    my $patient_name = $patient->get_name();
    $patient_name->set('first', $ref->{'fname'});
    $patient_name->set('middle', $ref->{'mname'});
    $patient_name->set('last', $ref->{'lname'});
    $patient_name->set('suffix', $ref->{'suffix'});
    
    my $patient_address = $patient->get('address');
    foreach my $addr ('addr1', 'addr2') {
        if($ref->{$addr}) {
            $patient_address->add('street_address', $ref->{$addr});
        }
    }
    $patient_address->set('city', $ref->{'city'});
    $patient_address->set('state', $ref->{'state'});
    $patient_address->set('zip', $ref->{'zip'} || $ref->{'p_zip'});
    $patient_address->set('country', $ref->{'country'});
    
    $self->get_visit()->get_organization()->set_name($ref->{'org_name'});
}

sub _set_content {
    my ($self) = @_;
    
    require IBEX::DB;
    require IBEX::EMR::XML;

    my $ibex = $self->get_visit()->get_id();    
    my ($xml, $emr, $db);
    $db = IBEX::DB->allocate($self->{'dbi'});
    $emr = new IBEX::EMR::XML( 1, 1, $db, {'sdk' => 0, 'patient_list' => [$ibex]});
    eval {
        delete $ENV{REQUEST_METHOD};
        open ORIG, ">&", \*STDOUT;
        close STDOUT;
        open STDOUT, ">", \$xml
            || die __PACKAGE__."::_set_emr_xml $!";
        binmode STDOUT;
        $emr->output();
        close STDOUT;
        open STDOUT, ">&", \*ORIG;
    };
    my $xs = new XML::Simple( KeepRoot => 0, ForceArray => 1, KeyAttr => 0, SuppressEmpty => 1 );
    $self->_set_providers ($xs->XMLin($self->_encode($xml)));
}

sub _set_providers {
    my ($self, $xml) = @_;
    
    my $visit = $self->get('visit');
    my $site = $visit->get('organization')->get('id')->get('code');
    
    ## doctor
    my (@doctors, @ids);
    foreach my $role ('doctor', 'resident', 'drextender') {
        my $doctor = $xml->{ibex_medical_chart}->[0]->{patient_info}->[0]->{$role};
        if (defined($doctor) && defined ($doctor->[0]->{user})) {
            my $id = $doctor->[0]->{user}->[0]->{num};
            push @ids, $id;
            push @doctors, {
                'role' => { 'code' => $role },
                'id' => { 'code' => $id }};
            printf "doctor %s %s\n", $role, $id;
        }                
    }
    if (@ids) {
        my %entity = {
            'doctor'     => 'attending_doctor',
            'resident'   => 'resident_doctor',
            'drextender' => 'extender_doctor',
        };
        my $sql = "SELECT first, last, addr1, addr2, addr3, city, state, zip, phone, fax, email,
                        role AS role_code,idx.name AS role_name
                        FROM drs, idx 
                        WHERE drs.role=idx.id AND drs.site=idx.site AND drs.site='$site'
                            AND (drs.num='".join("' OR drs.num='", @ids)."')";
        while (my $ref = $self->_query_rows($sql)) {
            foreach my $doctor (@doctors) {
                if ($doctor->{'id'}->{'code'} eq $ref->{'num'}) {
                    $doctor->{'role'}->{'display_name'} = $ref->{'role_name'};
                    $doctor->{'name'}->{'first'} = $ref->{'first'};
                    $doctor->{'name'}->{'last'} = $ref->{'last'};
                    $doctor->{'work_phone'} = $ref->{'phone'};
                    $doctor->{'fax'} = $ref->{'fax'};
                    $doctor->{'email'} = $ref->{'email'};
                    $doctor->{'address'}->{'city'} = $ref->{'city'};
                    $doctor->{'address'}->{'state'} = $ref->{'state'};
                    $doctor->{'address'}->{'zip'} = $ref->{'zip'};
                    foreach my $street ('addr1', 'addr2', 'addr3') {
                        if ($ref->{$street}) {
                            push @{$doctor->{'address'}->{'street_address'}},
                                $ref->{$street};
                        }
                    }
                }
                $visit->set($entity{$doctor->{'role'}->{'code'}}, $doctor);
            }
        }
    }
}

sub _set_allergies {
    my ($self) = @_;
}

sub _set_family_history {
    my ($self) = @_;
}

sub _set_medications {
    my ($self) = @_;
}

sub _set_orders {
    my ($self) = @_;
}

sub _set_physical_exams {
    my ($self) = @_;
}

sub _set_present_illness_history {
    my ($self) = @_;
}

sub _set_social_history {
    my ($self) = @_;
}

sub _set_vital_signs {
    my ($self) = @_;
}

sub _query_row {
    my ($self, $sql) = @_;
    
    my $row;
    my $sth = $self->{'dbi'}->prepare($sql);
    if($sth->execute()) {
        $row = $sth->fetchrow_hashref();
        foreach my $col (keys %$row) {
            $row->{$col} = $self->_encode($row->{$col});
        }
    }
    $sth->finish;
    return $row;    
}

sub _query_rows {
    my ($self, $sql) = @_;
    
    my @rows;
    my $sth = $self->{'dbi'}->prepare($sql);
    while($sth->execute()) {
        my $row = $sth->fetchrow_hashref();
        foreach my $col (keys %$row) {
            $row->{$col} = $self->_encode($row->{$col});
        }
        push @rows, $row;
    }
    $sth->finish;
    return \@rows;    
}

sub _encode {
    my ($self, $data) = @_;
    $data =~ s/\s+$//;
    return Encode::encode('UTF-8', Encode::decode('ISO-8859-1', $data));
}

1;