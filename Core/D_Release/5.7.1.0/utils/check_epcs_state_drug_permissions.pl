use strict;

use Data::Dumper;
use DBI;
use HTTP::Cookies;
use JSON;
use LWP::UserAgent;
use XML::Simple;

my $db_name;
my %drug_db_info = (
  'fdb' => {
  },
  'medispan' => {
  },
  'vantagerx' => {
  }
);

for ( @ARGV ) {
  if ( exists $drug_db_info{ lc $_ } ) {
    if ( $db_name ) {
      print "Command: $0\n - Vendor is already specified as '$db_name'\n";
      exit;
    }
    $db_name = lc $_;
  }
}
unless ($db_name) {
  print "Command: $0\n - Requires a Vendor name ( ", join ( ', ', map { "'$_'" } keys %drug_db_info ), " )\n";
  exit;
}

my $Application            = 'ED PulseCheck';
my $Version                = '5.7.1875';
my $Station                = 'PulseCheck';
my $RcopiaPracticeName     = 'op9898';
my $VendorName             = 'ovendor';
my $VendorPassword         = 'accountop9898';
my $RcopiaPracticeUsername = 'op9898';

my $db = DBI->connect('dbi:ODBC:ibex') ;

my $dr_first_url;
my $sth = $db->prepare("SELECT erx_url FROM ibex..org WHERE site=1");
$sth->{ChopBlanks} = 1;
if ( $sth->execute() ) {
  while ( my $res = $sth->fetchrow_hashref() ) {
    $dr_first_url = $res->{'erx_url'};
  }
  $sth->finish();
}

my %cached_ndc;
my @base_ndc_list;

my $sth = $db->prepare("SELECT ndc FROM ibex..${db_name}_rcopia_mapping");
$sth->{ChopBlanks} = 1;
$sth->{LongReadLen} = 65536;

my $insert_sth = $db->prepare("INSERT INTO ibex..${db_name}_rcopia_mapping (ndc,rcopia) VALUES (?,?)");

if ( $sth->execute() ) {
  while ( my $res = $sth->fetchrow_hashref() ) {
    $cached_ndc{$res->{'ndc'}} = 1;
  }
  $sth->finish();
}

my %base_ndc_ndcs;
my %base_ndc_dnid;
if ( $db_name eq 'fdb' || $db_name eq 'vantagerx' ) {
  my $insert_sth = $db->prepare("INSERT INTO ibex..${db_name}_rcopia_mapping (ndc,rcopia) VALUES (?,?)");

  $sth = $db->prepare("SELECT DISTINCT base_ndc FROM ibex..${db_name}_ndc_info WHERE days_obsolete=0");
  $sth->{ChopBlanks} = 1;
  $sth->{LongReadLen} = 65536;
  if ( $sth->execute() ) {
    while ( my $res = $sth->fetchrow_hashref() ) {
      next if $cached_ndc{$res->{'base_ndc'}};
      push @base_ndc_list, $res->{'base_ndc'};
    }
    $sth->finish();
  }
} else {
  for my $first_char ( 'a' .. 'z', '0' .. '9' ) {
    print "gather info for drugs starting with '$first_char'\n";
    my $response = _invoke_api(
      '/mas/Services/MedicationService.svc/GetPrescriptionDDIDs',
      {
        'searchTerm' => $first_char,
      },
      'POST'
    );
    my $count = 0;
    print " DDIDs found = ", scalar @{$response}, "\n";
    for my $drug( @{$response} ) {
      my $dnid = $drug->{'ID'};
      next if $cached_ndc{$dnid};
      $count++;
      my $base_ndc = @{ $drug->{'NDC'} }[0];
      $base_ndc =~ s/\-//g;
      push @base_ndc_list, $base_ndc;
      $base_ndc_ndcs{$base_ndc} = $drug->{'NDC'};
      $base_ndc_dnid{$base_ndc} = $dnid;
    }
    print " DDIDs to check = $count\n";
  }
}

# process the base_ndc entries;
my $group;
while (@base_ndc_list > 0) {
  # process the base_ndc_entries;
  my @check_base_ndcs;
  my @bad_base_ndcs;
  for ( 1 .. 50 ) {
    my $ndc = shift @base_ndc_list;
    last unless $ndc;
    push @check_base_ndcs, $ndc;
  }
  $group++;
  print "group $group\n";
  my $response_data = get_permision_info ( \@check_base_ndcs );

  for my $drug_detail ( @{ $response_data->{'Response'}->{'StateEpcsDrugPermissionsList'}->{'StateEpcsDrugPermission'} } ) {
    if ( $drug_detail->{'Drug'}->{'RcopiaID'} ) {
      my $ndc = $drug_detail->{'Drug'}->{'NDCID'};
      $ndc = $base_ndc_dnid{$ndc} unless  $db_name eq 'fdb' || $db_name eq 'vantagerx';
      $insert_sth->execute( $ndc, $drug_detail->{'Drug'}->{'RcopiaID'} );
    }
    else {
      push @bad_base_ndcs, $drug_detail->{'Drug'}->{'NDCID'};
    }
  }

  # find the rcopia for an alternate ndc
  for my $bad_base_ndc ( @bad_base_ndcs ) {
    my @alt_ndc_list = get_alt_ndcs($bad_base_ndc);

    my $match_found;
    while (@alt_ndc_list > 0) {
      my @check_alt_ndcs;
      for ( 1 .. 50 ) {
        my $ndc = shift @alt_ndc_list;
        last unless $ndc;
        push @check_alt_ndcs, $ndc;
      }
      my $response_data = get_permision_info ( \@check_alt_ndcs );

      for my $drug_detail ( @{ $response_data->{'Response'}->{'StateEpcsDrugPermissionsList'}->{'StateEpcsDrugPermission'} } ) {
        if ( $drug_detail->{'Drug'}->{'RcopiaID'} ) {
          $match_found = 1;
          my $ndc = $bad_base_ndc;
          $ndc = $base_ndc_dnid{$bad_base_ndc} unless  $db_name eq 'fdb' || $db_name eq 'vantagerx';
          $insert_sth->execute( $ndc, $drug_detail->{'Drug'}->{'RcopiaID'} );
          last;
        }
      }
      last if $match_found;
    }
    # unless ( $match_found ) {
    #   $insert_sth->execute( $bad_base_ndc, '' );
    # }
  }
}

sub get_alt_ndcs {
  my $bad_base_ndc = shift;
  my @alt_ndc_list;
  if ( $db_name eq 'fdb' || $db_name eq 'vantagerx' ) {
    $sth = $db->prepare("SELECT ndc FROM ibex..${db_name}_ndc_info WHERE base_ndc = ? AND days_obsolete=0 AND NOT ndc = base_ndc");
    $sth->{ChopBlanks} = 1;
    $sth->{LongReadLen} = 65536;
    if ( $sth->execute($bad_base_ndc) ) {
      while ( my $res = $sth->fetchrow_hashref() ) {
        next if $cached_ndc{$res->{'base_ndc'}};
        push @alt_ndc_list, $res->{'base_ndc'};
      }
      $sth->finish();
    }
  } else {
    # these are mapped when gathering the NDCs
    for my $alt_ndc ( @{ $base_ndc_ndcs{$bad_base_ndc} } ) {
      $alt_ndc =~ s/\-//g;
      next if $alt_ndc eq $bad_base_ndc;
      push @alt_ndc_list, $alt_ndc;
    }
    
  }
  return @alt_ndc_list;
}

sub _invoke_api {
  my ( $api_selector, $api_data, $api_type ) = @_;

  my $url = 'http://localhost' . $api_selector;
  my $ua = LWP::UserAgent->new;

  my $req = HTTP::Request->new($api_type => $url);
  $req->header('content-type' => 'application/json');
  $req->content(encode_json($api_data));
  my $response = $ua->request($req);

  if ($response->is_success) {
    return decode_json($response->decoded_content);
  }

  require Data::Dumper;
  die "Medispan IIS ERROR: " . $response->status_line() . "\n" . Data::Dumper::Dumper($response);
}

sub get_permision_info {
  my $ndcs = shift;

  my @ndc_info;
  for ( @{$ndcs} ) {
    push @ndc_info, { 'NDCID' => [ $_ ] };
  }

  my $request = {
    'version' => '2.15',
    'Caller' => [ {
      'Application'        => [ $Application ],
      'Version',           => [ $Version ],
      'Station'            => [ $Station ],
      'RcopiaPracticeName' => [ $RcopiaPracticeName ],
      'VendorName'         => [ $VendorName ],
      'VendorPassword'     => [ $VendorPassword ],
    } ],
    'RcopiaPracticeUsername' => [ $RcopiaPracticeUsername ],
    'Request' => [ {
      'Command'   => [ 'check_epcs_state_drug_permissions' ],
      'DrugList' => [ {
         'Drug' => \@ndc_info,
      } ],
      'Pharmacy' => [ {
        'PharmacyState' => [ 'IL' ],
      } ],
      'ProviderState' => [ {
        'State' => [ 'IL' ],
      } ],

    } ]
  };

  my $xml = XMLout( $request, 'RootName' => 'RCExtRequest' );
  $xml =~ s/&quot;/\"/g;
  $xml =~ s/&apos;/\'/g;

  my $ua = LWP::UserAgent->new();
  my $response = $ua->post( $dr_first_url, {'xml' => $xml});
  my $response_string = $response->content;
  my $response_xml_part = (split /xml=/, $response_string, 2)[1] || $response_string;
  my $response_data = eval { XMLin($response_xml_part, 'suppressempty' => '', 'ForceArray' => [ 'StateEpcsDrugPermission' ] ) };
}
