#!/usr/bin/perl

use strict;

END {
  cleanup();
}

use IBEX::DB;
use Data::Dumper;

use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED HTTP_INTERNAL_SERVER_ERROR HTTP_BAD_REQUEST);
use MIME::Base64;
use DBI;
use XML::Simple;

use TestMethods;

use constant TRX_FIELDS => [
  'sysdate',    'bed',      'extender', 'lmrp',
  'mins',       'cr',       'rvu',      'cpt',
  'usrchg',     'amt',      'svctype',  'apc',
  'trxday',     'name',     'datechg',  'service',
  'riskgreen',  'type',     'resident', 'ibex_dt',
  'nurse',      'trxdate',  'dept',     'status',
  'losecs',     'ward',     'tid',      'face',
  'thrudate',   'usr',      'alienkey', 'ibex',
  'lvlpts',     'dispense', 'qty',      'riskred',
  'losecslink', 'site',     'doctor',   'drextender'
];

my $dbh = IBEX::DB->create();

my $query = sprintf(
  "INSERT INTO trx (%s) VALUES (%s)",
  join( ",", @{ TRX_FIELDS() } ),
  join( ",", ("?") x @{ TRX_FIELDS() } )
);

# 2 x P (Physician), 2 X H (Facility)
my $fake_services = [

          {
            'sysdate' => '20080228150607',
            'bed' => '',
            'extender' => 0,
            'lmrp' => 'N',
            'mins' => 0,
            'cr' => 'N',
            'rvu' => '.00',
            'cpt' => '99281',
            'usrchg' => 0,
            'svctype' => 10967,
            'amt' => '75.85',
            'apc' => '',
            'trxday' => '4',
            'name' => ' LEVEL 1',
            'datechg' => '',
            'service' => 210,
            'riskgreen' => '',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2007-12-19 14:22:09.000',
            'nurse' => 951,
            'trxdate' => '200802281506',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => 757377777,
            'ward' => 'Waiting',
            'tid' => 'LAB',
            'face' => 'S',
            'thrudate' => '',
            'usr' => 995,
            'alienkey' => 'CDM00281',
            'ibex' => '20071219142209',
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => undef,
            'riskred' => '',
            'site' => '1',
            'doctor' => 867,
            'drextender' => 291
          },
          {
            'sysdate' => '20080228150716',
            'bed' => '2',
            'extender' => 0,
            'lmrp' => 'N',
            'mins' => 0,
            'cr' => 'N',
            'rvu' => '.00',
            'cpt' => '99281',
            'usrchg' => 0,
            'svctype' => 10967,
            'amt' => '75.85',
            'apc' => '',
            'trxday' => '4',
            'name' => ' LEVEL 1',
            'datechg' => '',
            'service' => 210,
            'riskgreen' => '',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2007-12-21 07:44:47.000',
            'nurse' => 960,
            'trxdate' => '200802281507',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => 613780677,
            'ward' => 'TRAUMA',
            'tid' => 'MIC',
            'face' => 'S',
            'thrudate' => '',
            'usr' => 995,
            'alienkey' => 'CDM00281',
            'ibex' => '20071221074447',
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => undef,
            'riskred' => '',
            'site' => '1',
            'doctor' => 867,
            'drextender' => 0
          },
          {
            'sysdate' => 20080228180809,
            'bed' => '',
            'extender' => 0,
            'lmrp' => undef,
            'mins' => 0,
            'cr' => 'N',
            'rvu' => undef,
            'cpt' => '99281',
            'usrchg' => 0,
            'svctype' => 0,
            'amt' => '.00',
            'apc' => '',
            'trxday' => '5',
            'name' => 'Abdomen,2 Views-Cork',
            'datechg' => '',
            'service' => 210,
            'riskgreen' => '',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2000-04-14 17:50:19.000',
            'nurse' => 27,
            'trxdate' => '200005191800',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => 598899977,
            'ward' => 'X-Ray',
            'tid' => 'RAD',
            'face' => 'S',
            'thrudate' => '',
            'usr' => 1,
            'alienkey' => '0570251',
            'ibex' => '20000414175019',
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => undef,
            'riskred' => '',
            'site' => '1',
            'doctor' => 1,
            'drextender' => undef
          },
          {
            'sysdate' => 20000228190901,
            'bed' => '',
            'extender' => 0,
            'lmrp' => undef,
            'mins' => 0,
            'cr' => 'N',
            'rvu' => undef,
            'cpt' => '99281',
            'usrchg' => 0,
            'svctype' => 0,
            'amt' => '.00',
            'apc' => '',
            'trxday' => '5',
            'name' => 'Amylase',
            'datechg' => '',
            'service' => 210,
            'riskgreen' => '',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2000-04-14 17:50:19.000',
            'nurse' => 27,
            'trxdate' => '200005191800',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => 785777799,
            'ward' => 'X-Ray',
            'tid' => 'RAD',
            'face' => 'S',
            'thrudate' => '',
            'usr' => 1,
            'alienkey' => 'AMYLASE',
            'ibex' => '20000414175019',
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => undef,
            'riskred' => '',
            'site' => '1',
            'doctor' => 1,
            'drextender' => undef
          },
];

my $patient = get_test_patient();
my $ibex    = $patient->ibex();
my $site    = '1';
my $doctor  = get_test_user($site, 'D');
my $user    = get_test_user($site, 'N');

my @service_losecs;

foreach my $fake ( @{ $fake_services } ) {

    my @values;
  
    foreach my $field ( @{ TRX_FIELDS() } ) {
        if ( $field eq 'ibex' ) {
            push @values, $patient->ibex();
        }
        elsif ( $field eq 'doctor' ) {
            push @values, $doctor;
        }
        elsif ( $field eq 'usr' ) {
            push @values, $user;
        }
        elsif ( $field eq 'losecs' ){
            push @values, $fake->{ $field };
            push @service_losecs, $fake->{ $field };
        }
        else {
            push @values, $fake->{ $field };
        }
    }
    unless ( $dbh->execute( $query, @values ) ) {
        my $insert_values = "'" . join( "','", @values ) . "'";
        $query =~s/(\?,)*\?/$insert_values/; 
        print "$query\n";
        die "something went wrong";
    }
}

my $diag_losecs = 1000001;

foreach my $losecs (@service_losecs){
   
    create_diagnosis_losecs($diag_losecs,$losecs,$ibex);
    $diag_losecs++;
}

# Number of services that should be return for each query
my %services_returned = (
    'services' => 4,
    'services?billto=facility' => 2,
    'services?billto=physician' => 2,
);

my %billto_hash = (
    'services' => " 'P','H','' ",
    'services?billto=facility' => " 'H','' ",
    'services?billto=physician' => " 'P' ",
);

my @requests = ('services', 'services?billto=facility', 'services?billto=physician'); 

my $hash     = encode_base64("ensemble:suspect1");

plan tests => 226, need_module 'mod_perl';
{

    use_ok('IBEX::WS::RESTAPI::Resource::Patient::Billing::Services');


    foreach my $request_type ( @requests ){

        my $response = GET "/api/patient/$ibex/billing/$request_type",
        'Authorization' => "Basic $hash",
        'Accept'        => 'application/xml';

        ok t_cmp( $response->code, Apache2::Const::HTTP_OK, 'Response is (OK). Patient XML is returned' );
        ok( is_valid_xml( $response->content() ), 'Patient XML is well formed.' );

        my $xml = parse_xml($response->content() );
        my $services = $xml->{'Billing'}->{'Services'};
        my $service_count = scalar @{ $services->{'Service'} };

        ok($service_count == $services_returned{$request_type} , 'Amount of services return is correct');

        my $i=0;

        # Number of test services
        my $num_svcs = 4;

        for (1..$num_svcs){

            my $svc = get_svc( $services, $fake_services->[$i]->{'losecs'} );

            unless($svc){
                $i++;
                next;
            }

            # Doctor
            my $doc_details = get_user_details($doctor);

            ok t_cmp( $svc->{'Doctor'}->{'ID'}, $doctor, 'Doctor ID is valid' );
            ok t_cmp( $svc->{'Doctor'}->{'HospitalID'}, $doc_details->{'hospid'}, 'Doctor Hospital ID is valid' );
            ok t_cmp( $svc->{'Doctor'}->{'FirstName'}, $doc_details->{'first'}, 'Doctor first name is valid' );
            ok t_cmp( $svc->{'Doctor'}->{'LastName'}, $doc_details->{'last'}, 'Doctor last name is valid' );

            # User
            my $user_details = get_user_details($user);

            ok t_cmp( $svc->{'User'}->{'ID'}, $user, 'User ID is valid' );
            ok t_cmp( $svc->{'User'}->{'HospitalID'}, $user_details->{'hospid'}, 'User Hospital ID is valid' );
            ok t_cmp( $svc->{'User'}->{'FirstName'}, $user_details->{'first'}, 'User first name is valid' );
            ok t_cmp( $svc->{'User'}->{'LastName'}, $user_details->{'last'}, 'User last name is valid' );

            #SVC
            my $svc_details = get_svc_details( $fake_services->[$i]->{'alienkey'}, $billto_hash{$request_type} );

            ok t_cmp( $svc->{'Amount'}, $svc_details->{'amt'}, 'Amount is valid' );
            ok t_cmp( $svc->{'BillTo'}, $svc_details->{'billto'}, 'BillTo is valid' );
            ok t_cmp( $svc->{'SendCharge'}->{'content'}, $svc_details->{'Send'}, 'Send Charge is valid' );
            ok t_cmp( $svc->{'SendCharge'}->{'OncePerVisit'}, $svc_details->{'OncePerVisit'}, 'Once Per Visit is valid' );

            # Diagnosis
            my $diagnosis_details = get_diagnosis_details( $fake_services->[$i]->{'losecs'},$ibex );

            ok t_cmp( $svc->{'Diagnosis'}->{'Code'}->{'OID'}, $diagnosis_details->{'diagnosis_oid'}, 'Diagnosis OID is valid' );
            ok t_cmp( $svc->{'Diagnosis'}->{'Name'}, $diagnosis_details->{'diagnosis_name'}, 'Diagnosis Name is valid' );
            ok t_cmp( $svc->{'Diagnosis'}->{'Code'}->{'content'}, $diagnosis_details->{'diagnosis_code'}, 'Diagnosis Code is valid' );

            # Other tests
            ok t_cmp( $svc->{'Code'}, $fake_services->[$i]->{'alienkey'}, 'Service Code is valid' );
            ok t_cmp( $svc->{'Name'}, $fake_services->[$i]->{'name'}, 'Name is valid' );
            ok t_cmp( $svc->{'CPT'}, $fake_services->[$i]->{'cpt'}, 'CPT is valid' );
            ok t_cmp( $svc->{'Department'}, $fake_services->[$i]->{'tid'}, 'Department is valid' );
            ok t_cmp( $svc->{'Interface'}, $fake_services->[$i]->{'face'}, 'Interface is valid' );
            ok t_cmp( $svc->{'Losecs'}, $fake_services->[$i]->{'losecs'}, 'Losecs is valid' );
            ok t_cmp( $svc->{'Status'}, $fake_services->[$i]->{'status'}, 'Status is valid' );
            ok t_cmp( $svc->{'Triage'}, $ibex, 'Triage (ibex) is valid' );
            ok t_cmp( $svc->{'Transaction'}, $fake_services->[$i]->{'trxdate'}, 'Transaction is valid' );
            ok t_cmp( $svc->{'System'}, $fake_services->[$i]->{'sysdate'}, 'System is valid' );
            ok t_cmp( $svc->{'Quantity'}, $fake_services->[$i]->{'qty'}, 'Quantity is valid' );
            ok t_cmp( $svc->{'Credit'}, $fake_services->[$i]->{'cr'}, 'Credit is valid' );

            $i++;

        }


        print STDERR "USING: IBEX => $ibex DOCTOR => $doctor USER => $user\n";

    }

}


sub parse_xml {

    my ($response) = @_;

    my $xml_parser = XML::Simple->new();

    my $is_valid = 1;
    my $xml;
    eval { $xml = $xml_parser->XMLin($response); };

    if ($@) {
        return;
    }

    return $xml;
}

sub is_valid_xml {

    my ($response) = @_;

    my $xml_parser = XML::Simple->new();

    my $is_valid = 1;
    eval { my $xml = $xml_parser->XMLin($response); };

    if ($@) {
        $is_valid = 0;
    }

    return $is_valid;
}

sub get_realm {

    my $header = shift;

    if ( $header =~ /Basic realm="([^\"].*?)"/ ) {
        return $1;
    }

    return;
}

sub cleanup {
    my $db = IBEX::DB->allocate();
    $db->execute('delete from trx where ibex = ?', $ibex);
}

sub get_svc_details{

    my ( $alienkey, $billto ) = @_;

    my %svc_details;

    my $db = IBEX::DB->allocate();

    my $sql = "SELECT amt, pervisit, billto FROM svc WHERE code = ? AND billto IN ( $billto )";


    while ( my $data = $db->select_rows( $sql, $alienkey ) ) {

        $svc_details{'amt'} = $data->{'amt'};
        $svc_details{'pervisit'} = $data->{'pervisit'};
        $svc_details{'billto'} = $data->{'billto'};
        $svc_details{'Send'} = $svc_details{'pervisit'} eq 'Z' ? 'N' : 'Y';
        $svc_details{'OncePerVisit'} = $svc_details{'pervisit'} eq 'Y' ? 'Y' : 'N';
    }

    return \%svc_details;
}



sub get_user_details{

    my $num = shift;

    my %doc_details;

    my $db = IBEX::DB->allocate();

    my $sql = 'SELECT hospid,first,last FROM drs WHERE num = ?';

    while ( my $data = $db->select_rows( $sql, $num ) ) {

        $doc_details{'hospid'} = $data->{'hospid'};
        $doc_details{'first'} = $data->{'first'};
        $doc_details{'last'} = $data->{'last'};

    }

    return \%doc_details;
}


sub create_diagnosis_losecs{

    my ($losecs,$losecslink,$ibex) = @_;

    my $query = sprintf(
    "INSERT INTO trx (%s) VALUES (%s)",
    join( ",", @{ TRX_FIELDS() } ),
    join( ",", ("?") x @{ TRX_FIELDS() } )
    );

    my $fake_diagnosis = [

          {
            'sysdate' => '20080228150607',
            'bed' => '',
            'extender' => 0,
            'lmrp' => 'N',
            'mins' => 0,
            'cr' => 'N',
            'rvu' => '.00',
            'cpt' => '99281',
            'usrchg' => 0,
            'svctype' => 10967,
            'amt' => '75.85',
            'apc' => '',
            'trxday' => '4',
            'name' => 'Back spasm',
            'datechg' => '',
            'service' => 201,
            'riskgreen' => '35.18.7.24',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2007-12-19 14:22:09.000',
            'nurse' => 951,
            'trxdate' => '200802281506',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => $losecs,
            'ward' => 'Waiting',
            'tid' => 'LAB',
            'face' => 'S',
            'thrudate' => '',
            'usr' => 995,
            'alienkey' => '052.9',
            'ibex' => $ibex,
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => $losecslink,
            'riskred' => '',
            'site' => '1',
            'doctor' => 867,
            'drextender' => 291
          },
    ];

    my $db = IBEX::DB->allocate();


    foreach my $fake ( @{ $fake_diagnosis } ) {

        my @values;
        foreach my $field ( @{ TRX_FIELDS() } ) {
            push @values, $fake->{ $field };
        }

        unless ( $db->execute( $query, @values ) ) {
            my $insert_values = "'" . join( "','", @values ) . "'";
            $query =~s/(\?,)*\?/$insert_values/; 
            print "$query\n";
            die "something went wrong in create_diagnosis";
        }
    }

    return;

}


sub get_diagnosis_details{

  my ($losecslink,$ibex) = @_;

  my %diagnosis_details;

  my $db = IBEX::DB->allocate();

  my $sql = 'SELECT alienkey,name,riskgreen FROM trx WHERE ibex = ? 
      AND losecslink = ? AND site = ? AND type = ? AND status =
  ? AND service IN (?,?,?,?,?)';

    while ( my $data = $db->select_rows( $sql, $ibex, $losecslink, '1', 'Q',
            'A', 200, 201, 203, 300, 301  ) ) {

        $diagnosis_details{'diagnosis_code'} = $data->{'alienkey'};
        $diagnosis_details{'diagnosis_name'} = $data->{'name'};
        $diagnosis_details{'diagnosis_oid'} = $data->{'riskgreen'};
    }

    return \%diagnosis_details;
}


sub get_svc{

    my ( $services, $losecs ) = @_; 

    foreach my $svc (@{$services->{'Service'}}){

        if( $svc->{'Losecs'} eq $losecs ){

            return $svc;
        }
    }

    return 0;
}

