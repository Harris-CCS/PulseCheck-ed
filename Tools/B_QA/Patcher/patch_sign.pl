###############################################################################
###                                                                         ###
###                     P A T C H _ S I G N . P L                           ###
###                                                                         ###
###  This script performs the signing of a cummulative unsigned patch file. ###
###  Example: perl patch_sign.pl -base64 -ver 1830f                         ###
###             where it is base64 encoded (if it includes war file)        ###
###             and the patch version is 1830f. This script is basically a  ###
###             subset of the patch6.0.ibx script. In the example above,    ###
###             the file ED_PulseCheck_cumulative_1830f.bin already exists  ###
###             and is the unsigned cummulative patch file (after a memory) ###
###             failure occurred.                                           ###
###                                                                         ###
###############################################################################

use strict;

use Crypt::OpenSSL::DSA;
use Digest::SHA1 qw(sha1 sha1_hex);
use Crypt::TripleDES;
use MIME::Base64;
use Getopt::Long;

use constant EMPTY_STRING    => '';
use constant PRE             => '*' x 22;
use constant SIGPRE          => PRE . 'SIGNATURE';
use constant SETTINGSDAT     => 'settings.dat';
use constant PULSECHECK_PREFIX  =>  'ED_PulseCheck_';
use constant KEY             => '15f73da35d30e15e82d957595593236b98bb9da9406e275a';

my $ROOT                        = 'C:/ibex/';       # Default ROOT is C:/ibex/
my $is_sign;
my $is_sign_noencrypt;
my $file_to_be_unencrypted;
my $is_base64;
my $ver;

my %opt = ();
GetOptions (
             \%opt,
             'root=s'           => \$ROOT,
             'sign',
             'sign_noencrypt',
             'unencrypt=s'      => \$file_to_be_unencrypted,
             'base64',
             'ver=s',           => \$ver,
           );

$is_sign            = 1         if $opt{'sign'};
$is_sign_noencrypt  = 1         if $opt{'sign_noencrypt'};
$is_base64          = '-base64' if $opt{'base64'};
$ROOT              .= '/'       if $opt{'root'};

my $OUTFILE = PULSECHECK_PREFIX . 'cumulative' . ($ver ? '_'.$ver : EMPTY_STRING) . '.bin';
sign_file($OUTFILE);

sub build_file_list_table_from_setting_section {
  my ($hash_ref, $array_ref) = @_;
  foreach ( @{ $array_ref } ) {
    if ( /\|/ && ! /patch_version/ ) {
      # Get filename and list of hashes
      my ($temp, @hashes) = split /\|/;
      my ($file, $file_patch_letter) = split /:/, $temp;
      $hash_ref->{ $file } = \@hashes;
    }
  }
}

sub extract_section_from_file {
  my $search = shift;
  my $file = shift;
  my $section_contents = EMPTY_STRING;
  my @file_contents;

  if ( $file ) {
    @file_contents = map { $_ . "\n"; } split /\n/, $file;
  }

  my $section_mark = PRE . $search . PRE . "\n";
  my $go = 0;
  foreach ( @file_contents ) {
    my $find = index($_, $section_mark);
    if ( $find > -1 ) {
      if ($go) {
        $section_contents .= substr($_,0,$find) if $_ ne $section_mark;
      }
      $go = ( $go ) ? 0 : 1;
      last unless $go;
      next if $go;
    }
    if ( $go ) {
      $section_contents .= $_;
    }
  }
  ( $section_contents ) ? $section_contents : undef;
}

sub hex_encode {
  my $ret;
  foreach (split //, $_[0]) {
    $ret .= sprintf '%02lx', ord;
    #if(length($hex) < 2){ $hex ='0'.$hex; }
    #$ret .= $hex;
  }
  $ret;
}

sub sign_file {
  my $file_to_be_signed = shift;
  logit("The to-be-signed file is: $file_to_be_signed\n");

  my $file_content = EMPTY_STRING;
  my $input_fh;
  my $content_start;
  # Read all content to $file_content while checking whether it is signed.
  open $input_fh, "<", $file_to_be_signed or die "Cannot open $file_to_be_signed : $!\n";
  while ( <$input_fh> ) {
    $file_content .= $_;
    if ( /^__DATA__/ ) {
      $content_start = 'TRUE';
    }
    if ( defined $content_start ) {
      if ( index($_, SIGPRE) == 0 ) {
        logit("$file_to_be_signed is already signed. Quitting.");
        exit 1;
      }
    }
  }
  close $input_fh;

  my $settings_section_ref = [ split /\n/, extract_section_from_file(SETTINGSDAT, $file_content) ];

  my %file_list;
  build_file_list_table_from_setting_section(\%file_list, $settings_section_ref);
  if ( scalar(keys %file_list) == 0 ) {
    logit("Settings.dat information incomplete (hashes or version missing)");
    exit 1;
  }

  # set to base64 if war file included to speed up encoding
  # need to handle cases where 'sign' and 'sign_noencrypt' arguments included - not covered otherwise
  $is_base64 = '-base64' if (!$is_base64 && ($is_sign || $is_sign_noencrypt) && grep { $_ =~ /pcng/ } keys %file_list); 

  # start signing the file
  my $key = $ROOT.'\\sign\\patch.prv';

  unless ( -e $key ) {
    logit("Private key error. $key missing. Exiting sign. $!");
    exit 1;
  }
  my $priv_key = Crypt::OpenSSL::DSA->read_priv_key($key);
  unless ( $priv_key ) {
    logit("Private key error. Failed to generate a private key. Exiting sign. $!");
    exit 1;
  }

  my $sig = hex_encode($priv_key->sign(sha1($file_content)));
  unless ($sig) {
    logit("Signature failed. Quitting. $!");
    exit 1;
  }
  # wrap the code with SIGPRE
  $file_content .= SIGPRE . $sig . SIGPRE;

  # If -base64 is specified on command line we use undef, otherwise we use Crypt::TripleDES.
  my $des = ( $is_base64 ) ? undef : new Crypt::TripleDES;

  # Overwrite $file with the new signed content. $file is the .bin file.
  my $file_content2 = $is_sign_noencrypt ? $file_content
                    : $is_base64         ? encode_base64($file_content)
                    :                      $des->encrypt3($file_content,KEY);

  open my $output_fh, '>', $file_to_be_signed;
  if ( $is_base64 ) {
    # Since base64 is ASCII, just print it.
    print $output_fh $file_content2;
  }
  else {
    my $offset = 0;
    my $len = length $file_content2;
    while ($len) {
      my $bytes_written = syswrite $output_fh, $file_content2, $len, $offset;
      unless (defined $bytes_written) {
        logit("Unable to write to $file_to_be_signed. Quitting.");
        exit 1;
      }
      $offset += $bytes_written;
      $len    -= $bytes_written;
    }
  }
  close $output_fh;

  logit("Service pack build complete.");
}

sub logit {
  my ($message, $message2) = @_;
  print $message,"\n";
  open my $log, '>>', "ibexpatch.log";
  my $product_version = substr($ver, 0, -1);
  print $log '[', scalar localtime, ($product_version) ? ' '.$product_version : '', " ($$)] ", $message,  "\n";
  print $log '[', scalar localtime, ($product_version) ? ' '.$product_version : '', " ($$)] ", $message2, "\n" if $message2;
  close $log;
}
