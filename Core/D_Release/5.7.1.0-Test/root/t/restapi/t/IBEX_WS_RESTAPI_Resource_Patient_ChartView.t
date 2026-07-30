#!/usr/bin/perl
use strict;

use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const
    qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED HTTP_BAD_REQUEST);
use MIME::Base64;
use DBI;
use XML::Simple;
use File::Path qw(make_path );
use File::Spec;

use TestMethods;

my @tempfiles;
END {
  cleanup();
}


plan tests => 25 , need_module 'mod_perl';

my $hash = encode_base64("ensemble:suspect1");

my $patient  = get_test_patient();
create_nct_file($patient);
my $ibex     = $patient->ibex();
my $response = POST "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash";
ok t_cmp(
  $response->code,
  Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
  'Response is HTTP_METHOD_NOT_ALLOWED(415). "POST" method is not allowed.'
);

$response = PUT "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash";
ok t_cmp(
  $response->code,
  Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
  'Response is HTTP_METHOD_NOT_ALLOWED(415). "PUT" method is not allowed.'
);

$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash";
ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
  'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). No "Accept" header is present'
);

$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/json';
ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
  'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). Patient xml does not support "application/json"'
);

$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/xml';
ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
  'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). Patient xml does not support "application/xml"'
);

# --- INVALID CHART VIEW ----
$response = GET "/api/patient/$ibex/chartview/6",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::HTTP_BAD_REQUEST,
  'Response is NOT_FOUND (400). Invalid chart view' );

# --- VALID PATIENT CHART VIEW 1 ----
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #1 is returned' );
ok (is_postscript($response->content()), "Response is a postscript file");

# --- VALID PATIENT CHART VIEW IMAGE TIFF ----
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'image/tiff';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #1 image/tiff is returned' );
my $tiff_file = is_image_tiff($response);
ok (-e $tiff_file, "Response is a image tiff file $tiff_file, please verify file manually");

# --- VALID PATIENT CHART VIEW PDF ----
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/pdf';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #1 appliction/pdf is returned' );
my $pdf_file = is_pdf_file($response);
ok (-e $pdf_file, "Response is a pdf file $pdf_file, please verify file manually");

# --- VALID PATIENT CHART VIEW PCL ----
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/pcl';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #1 appliction/pcl is returned' );
my $pcl_file = is_pcl_file($response);
ok (-e $pcl_file, "Response is a pcl file $pcl_file, please verify file manually");

# --- VALID PATIENT CHART VIEW PCL ----
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'ascii/text';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #1 appliction/pcl is returned' );
my $ascii_file = is_ascii_file($response);
ok (-e $ascii_file, "Response is a pcl file $ascii_file, please verify file manually");

$response = GET "/api/patient/$ibex/chartview/2",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #2 is returned' );
ok (is_postscript($response->content()), "Response is a postscript file");

$response = GET "/api/patient/$ibex/chartview/3",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #3 is returned' );
ok (is_postscript($response->content()), "Response is a postscript file");

$response = GET "/api/patient/$ibex/chartview/4",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Patient chart view #4 is returned' );
ok (is_postscript($response->content()), "Response is a postscript file");

# --- VALID ARCHIVED PATIENT ----
my $archived_patient = get_test_patient(1);
create_nct_file($archived_patient);
$ibex     = $archived_patient->ibex();
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
  'Response is (OK). Archived Patient chart view is returned' );
ok (is_postscript($response->content()), "Response is a postscript file");
    
# --- MAKE PATIENT INACTIVE ----
inactive_patient($archived_patient);
$response = GET "/api/patient/$ibex/chartview/1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/postscript';
ok t_cmp( $response->code, Apache2::Const::NOT_FOUND,
  'Response is NOT_FOUND (404). Patient is inactive' );


sub inactive_patient {
  my $patient = shift;

  my $dbh = DBI->connect('dbi:ODBC:IBEX')
      || die "Unable to connect to IBEX database: $DBI::errstr";

  $dbh->do(
    'UPDATE hst set site = ? where ibex = ?',
    {}, "-" . $patient->get_field('site'),
    $patient->ibex()
  ) || die "cannot execute query: " . $dbh->errstr;
}

sub create_nct_file {
  my $patient = shift;

  my $directory = sprintf(
    '%s\inc\%s\nct\%s\%s',
    get_root(),
    $patient->get_field('site'),
    substr( $patient->ibex(), 0, 4 ),
    substr( $patient->ibex(), 4, 2 ),
  );
  $directory = File::Spec->canonpath($directory);
  make_path  $directory;
  my $filename = sprintf ('%s\%s.txt', $directory, $patient->ibex() );
  push @tempfiles, $filename;
  
  open( OUT,">", $filename ) || die "Cannot open filename";
  while (<DATA>) {
    print OUT $_;
  }
  close (OUT);

}

sub cleanup {
  foreach my $file (@tempfiles) {
    if (-e $file) {
      unlink $file;
    }
  }
}

sub is_postscript {
  my $data = shift;
  return $data =~ /\%\!PS\-Adobe\-\d\.\d/ ? 1 : 0;
}

sub is_image_tiff {
  my $response = shift;
  my $tiff_file = create_tiff_file( $response->content, 'tiff' );

  return ( defined $tiff_file ? $tiff_file : 0 );
}

sub is_pdf_file {
  my $response = shift;
  my $pdf_file = create_pdf_file( $response->content, 'pdf' );

  return ( defined $pdf_file ? $pdf_file : 0 );
}

sub is_pcl_file {
  my $response = shift;
  my $pcl_file = create_file( $response->content, 'pcl' );

  return ( defined $pcl_file ? $pcl_file : 0 );
}

sub is_ascii_file {
  my $response = shift;
  my $ascii_file = create_file( $response->content, 'txt' );

  return ( defined $ascii_file ? $ascii_file : 0 );
}

sub create_file {
  my $content = shift;
  my $type = shift;

  my $directory = sprintf(
    '%s\restapi\automated_tests\t\logs', get_root() );

  $directory = File::Spec->canonpath($directory);
  make_path  $directory unless -d $directory;

  # cleanup previous files $type(s)
  opendir( DIR, "$directory") || die "Cannot open $directory";
  for my $file ( grep{/^.*\.$type$/i}readdir(DIR) ) {
    unlink( sprintf( '%s\%s', $directory, $file ) );
  }
  closedir DIR;

  my $filename = sprintf ('%s\%s.%s', $directory, $patient->ibex(), $type );
  
  open( OUT,">", $filename ) || die "Cannot open $filename";
  print OUT $content;
  close OUT;

  return ( -e $filename ? $filename : undef );
}

sub create_pdf_file {
  my $content = shift;
  my $type = shift;

  my $directory = sprintf(
    '%s\restapi\automated_tests\t\logs', get_root() );

  $directory = File::Spec->canonpath($directory);
  make_path  $directory unless -d $directory;

  # cleanup previous pdf files
  opendir( DIR, "$directory") || die "Cannot open $directory";
  for my $file ( grep{/^.*\.pdf$/i}readdir(DIR) ) {
    unlink( sprintf( '%s\%s', $directory, $file ) );
  }
  closedir DIR;

  my $pdf_filename = sprintf ('%s\%s.%s', $directory, $patient->ibex(), $type );
  
  open( OUT,">", $pdf_filename ) || die "Cannot open $pdf_filename";
  binmode(OUT);
  print OUT $content;
  close OUT;

  return ( -e $pdf_filename ? $pdf_filename : undef );
}

sub create_tiff_file {
  my $content = shift;
  my $type = shift;

  my $directory = sprintf(
    '%s\restapi\automated_tests\t\logs', get_root() );

  $directory = File::Spec->canonpath($directory);
  make_path  $directory unless -d $directory;

  # cleanup previous image files
  opendir( DIR, "$directory") || die "Cannot open $directory";
  for my $file ( grep{/^.*\.tiff$/i}readdir(DIR) ) {
    unlink( sprintf( '%s\%s', $directory, $file ) );
  }
  closedir DIR;

  my $image_filename = sprintf ('%s\%s.%s', $directory, $patient->ibex(), $type );
  
  open( OUT,">", $image_filename ) || die "Cannot open $image_filename";
  binmode(OUT);
  print OUT $content;
  close OUT;

  return ( -e $image_filename ? $image_filename : undef );
}

__DATA__
20131003145432:3610:::::::::::|1|TRIAGE|PATIENT|^sNAME:=Test, Nct&^sTIME OF GREET:=&^sTIME OF CALL IN:=
20131003145432:3610:::::::::::|1|TRIAGE|ADMISSION|^cTRANSPORT:^TRIAGEHEADER5=Ambulatory&^cDEPT:^TRIAGEHEADER10=Emergency&^cBED:^TRIAGEHEADER11=WAITING
20131003145432:3610:::I::::::::|1|TRIAGE|PATIENT|^cIBEX NUMBER:=20131003145433
20131003145432:3610:::::::::::|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20131003145433:3610:::::::::::|238|EVENTS|TRANSFER|^c=Triage to Emergency Waiting Room



