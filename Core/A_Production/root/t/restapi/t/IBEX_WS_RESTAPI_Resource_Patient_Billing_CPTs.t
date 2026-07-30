#!/usr/bin/perl
#
# program based on IBEX_WS_RESTAPI_Resource_Patient_Services.t created by
# Conor Browne
#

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

# 2 (cpts)
my $fake_cpts = [

          {
            'sysdate' => '20130925102544',
            'bed' => '',
            'extender' => 0,
            'lmrp' => 'N',
            'mins' => 0,
            'cr' => 'N',
            'rvu' => '3.67',
            'cpt' => '16025',
            'usrchg' => 0,
            'svctype' => 0,
            'amt' => '0.00',
            'apc' => '0013',
            'trxday' => '3',
            'name' => 'DRS&/DBRDMT PRTL-THKNS BURNS 1ST/SBSQ MEDIUM',
            'datechg' => '',
            'service' => 22,
            'riskgreen' => '',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2013-09-24 08:55:27.000',
            'nurse' => 951,
            'trxdate' => '201309240855',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => 656,
            'ward' => 'Waiting',
            'tid' => '',
            'face' => '',
            'thrudate' => '',
            'usr' => 995,
            'alienkey' => '16025',
            'ibex' => '20130924085527',
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => 0,
            'riskred' => '',
            'site' => '1',
            'doctor' => 867,
            'drextender' => 291
          },
          {
            'sysdate' => '20130926165808',
            'bed' => '2',
            'extender' => 0,
            'lmrp' => 'N',
            'mins' => 0,
            'cr' => 'N',
            'rvu' => '11.67',
            'cpt' => '21325',
            'usrchg' => 0,
            'svctype' => 10967,
            'amt' => '0.00',
            'apc' => '0254',
            'trxday' => '4',
            'name' => 'OPEN TREATMENT NASAL FRACTURE UNCOMPLICATED',
            'datechg' => '',
            'service' => 220,
            'riskgreen' => '',
            'type' => 'Q',
            'resident' => 0,
            'ibex_dt' => '2013-09-26 09:14:14.000',
            'nurse' => 960,
            'trxdate' => '201309260914',
            'dept' => 'ED',
            'status' => 'A',
            'losecs' => 223,
            'ward' => 'TRAUMA',
            'tid' => '',
            'face' => '',
            'thrudate' => '',
            'usr' => 995,
            'alienkey' => '21325',
            'ibex' => '20130926091414',
            'lvlpts' => '0',
            'dispense' => '',
            'qty' => '1',
            'losecslink' => 0,
            'riskred' => '',
            'site' => '1',
            'doctor' => 867,
            'drextender' => 0
          },
];

my $patient = get_test_patient();
my $ibex    = $patient->ibex();
my $site    = '1';
my $doctor  = get_test_user($site, 'D');
my $user    = get_test_user($site, 'N');

my @service_losecs;

foreach my $fake ( @{ $fake_cpts } ) {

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

# Number of services that should be returned for each query
my %cpts_returned = (
    'cpts' => 2
);

my @requests = ('cpts');

my $hash     = encode_base64("ensemble:suspect1");

plan tests => 3, need_module 'mod_perl';
{

    use_ok('IBEX::WS::RESTAPI::Resource::Patient::Billing::CPTs');

    foreach my $request_type ( @requests ){

        my $response = GET "/api/patient/$ibex/billing/$request_type",
        'Authorization' => "Basic $hash",
        'Accept'        => 'application/xml';

        ok t_cmp( $response->code, Apache2::Const::HTTP_OK, 'Response is (OK). Patient XML is returned' );
        ok( is_valid_xml( $response->content() ), 'Patient XML is well formed.' );

        my $xml = parse_xml($response->content() );
        #my $cpts = $xml->{'Billing'}->{'CPTs'}->{'CPT'};
        my $cpts = $xml->{'Billing'}->{'CPTs'};
        print Data::Dumper->Dump([$cpts],['*cpts']);
        
        my $cpt_count = scalar @{ $cpts->{'CPT'} };

        ok($cpt_count == $cpts_returned{$request_type} , 'Amount of cpts return is correct');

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

