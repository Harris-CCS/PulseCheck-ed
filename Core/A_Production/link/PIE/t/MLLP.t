# Automated tests for MLLP.pm
# The following Test are performed:
#  -- Constructor 
#  -- Getter/Setter's for properties
#  -- Parsing messages.  The message string contains three valid MLLP messages and two invalid messages.
#     Each order permutation is tried to verify the regular expression will only match the three valid messages
#  -- Tracing
#  -- Maximum message size

use strict;
use Test::More 'no_plan';
use Test::Exception;
use File::Temp qw/ tempfile tempdir /;
use File::Path qw(mkpath);
use Digest::MD5 qw(md5_hex);

use lib '../modules';
use MLLP;

use constant {
  'SUCCESS'   => 1,
  'FAILURE'   => 0,
  START_BLOCK => "\x0B",
  END_BLOCK   => "\x1C\x0d",
};

use_ok('File::Path');
use_ok('Time::HiRes');

my $default_arguments = MLLP::DEFAULT_ARGUMENTS();

my $mllp;
ok( $mllp = MLLP->new(), 'Creating MLLP object (defaults)' );
ok( check_arguments( $mllp, {} ), 'Checking default arguments' );
 
my $arguments_test = get_test_arguments();
my $arguments      = {};
foreach my $key ( sort_default_arguments() ) {
  $arguments->{ $key } = $arguments_test->{ $key };
  my $arguments_string = join( ',', sort keys %{ $arguments } );
  ok( $mllp = MLLP->new($arguments),
    "Creating MLLP object (Arguments: $arguments_string)" );
  ok( check_arguments( $mllp, $arguments ), 'Checking Arguments' );
}
 
my @properties = qw(include_blocks maximum_size trace_directory trace);
foreach my $property ( sort @properties ) {
  cmp_ok(
    $mllp->$property(), 'eq',
    $arguments->{ $property },
    "Verifying MLLP->$property() getter returns constructor value."
  );
}

my $setter_values = get_test_arguments();
foreach my $property ( sort @properties ) {
  lives_ok { $mllp->$property( $setter_values->{ $property } ) }
  "Updating value using setter MLLP->$property()";
  cmp_ok(
    $mllp->$property(), 'eq',
    $setter_values->{ $property },
    "Verifying MLLP->$property() getter returns updated value."
  );
}

$mllp->trace(0);
$mllp->maximum_size( MLLP::DEFAULT_ARGUMENTS()->{ 'maximum_size' } );
my $valid_messages   = valid_messages();
my $invalid_messages = invalid_messages();
my @messages         = @{ $invalid_messages };
push @messages, map { $valid_messages->{ $_ } } keys %{ $valid_messages };

my $counter       = 1;
my $perm          = new Permutor(@messages);
my $known_matches = keys %{ $valid_messages };
while ( my @set = $perm->next ) {

  foreach my $i ( 0 .. ( @set - 1 ) ) {
    if ( $set[$i] =~ /BAD MESSAGE2/
      && $set[ $i + 1 ] =~ /BAD MESSAGE1/ )
    {
      $set[$i] =~ s/\x0B/\x1C\x0d/ms;
      last;
    }
  }

  $mllp->get_one_start( \@set );
  my $b = $mllp->{ buffer };
  my @matches;
  while (1) {
    my $line = $mllp->get_one();
    last unless @$line;
    push @matches, $line->[0];
  }

  cmp_ok( @matches, '==', $known_matches,
    'Verifying number of matches is equal to number of known messages.' );
  if ( @matches != $known_matches ) {
    print "hey now\n";
  }

  my $valid = 1;
  my %md5_matches = map { md5_hex($_) => 1 } @matches;
  foreach my $key ( keys %md5_matches ) {
    $valid = 0 if !exists $valid_messages->{ $key };
  }
  ok( $valid,
    'Comparing MD5 hash of known messages to those of messages found.' );

  $mllp->{ buffer } = MLLP::DEFAULT_ARGUMENTS()->{ 'buffer' };
  $counter++;

}

$mllp->trace(1);
$mllp->get_one_start( \@messages );
my @matches;
while (1) {
  my $line = $mllp->get_one();
  last unless @$line;
  push @matches, $line->[0];
}

my $directory;
lives_ok { opendir( $directory, $mllp->trace_directory() ) or die $! }
"Searching trace directory: " . $mllp->trace_directory();
my $number_of_trace_files = 0;
while ( defined( my $file = readdir($directory) ) ) {
  next if $file =~ /^\.\.?/;
  next if !-f sprintf( '%s\%s', $mllp->trace_directory(), $file );
  next if $file =~ /invalid-message\.txt$/;
  $number_of_trace_files++;
}
closedir($directory);
cmp_ok(
  $number_of_trace_files, '==',
  keys %{ $valid_messages },
  'Verifying number of matches is equal to number of known messages.'
);

$mllp->maximum_size(0);
dies_ok { $mllp->get_one_start( \@messages ) }
"Verifying MLLP dies if message is greater than maximum size.";

my @put;
my $put_string = generate_random_string(25);
push @put, $put_string;
is_deeply( \@put, $mllp->put( \@put ), 'Verifying MLLP->put()' );

sub check_arguments {
  my ( $mllp, $arguments ) = @_;

  my $result = SUCCESS();
  foreach my $key ( keys %{ $default_arguments } ) {
    if ( exists $arguments->{ $key } ) {
      if ( $arguments->{ $key } ne $mllp->{ $key } ) {
        print sprintf "MISMATCH ARGUMENT %s: %s ne %s\n", $key,
            MLLP::DEFAULT_ARGUMENTS()->{ $key }, $mllp->{ $key };
        $result = FAILURE();
      }
    }
    elsif ( MLLP::DEFAULT_ARGUMENTS()->{ $key } ne $mllp->{ $key } ) {
      $result = FAILURE();
    }
  }
  return $result;
}

sub generate_random_string {
  my $length_of_randomstring = shift;

  my @chars = ( 'a' .. 'z', 'A' .. 'Z', '0' .. '9', '_' );
  my $random_string;
  foreach ( 1 .. $length_of_randomstring ) {

    $random_string .= $chars[ rand @chars ];
  }
  return $random_string;
}

sub sort_default_arguments {
  return sort {
    if    ( $a eq 'trace' ) { return 1; }
    elsif ( $b eq 'trace' ) { return -1; }
    else                    { return $a cmp $b; }
      }
      keys %{ $default_arguments };
}

sub get_test_arguments {

  my $arguments = {};
  foreach my $key ( keys %{ $default_arguments } ) {
    if ( $key eq 'trace_directory' ) {
      $arguments->{ $key } = tempdir();
      mkpath $arguments->{ $key }
          || die "Unable to create directory: $arguments->{ $key }";
    }
    elsif ( $key eq 'include_blocks' ) {
      $arguments->{ $key } = !MLLP::DEFAULT_ARGUMENTS()->{ $key };
    }
    else {
      $arguments->{ $key } = generate_random_string(25);
    }
  }

  return $arguments;
}

sub valid_messages {

  my %messages;

  my $valid_message1 = <<ADT_04;
MSH|^~\&|TDS||ADT||200601251544||ADT^A04|HUBIF0253    |D|2.3|QOHADM|
EVN|A04|200601251544|||
PID|||3012255^0300005635^00001||RITTER^FAMILY^PHYSICIAN||19501005|M|||150 ST LUKES CENTER^^POTTSTOWN^PA^18089||215-555-1212|||||0624021230
NK1||""^""^""|||
PV1||I|ETC4^401-ED||||^""^""^""|1304^HOCKFIELD^HAL^SCOTT|||||||AT||||00001||||||||||||||||||ETC4, ..|||||||200601251542
AL1|||^
DG1|1|||ABNORMAL LABS
DG1|6|||ABNORMAL LABS
GT1||0624021230|RITTER^FAMILY^PHYSICIAN||150 ST LUKES CENTER^^POTTSTOWN^PA^18089|(215)555-1212|||||01|||||SELF EMPLOYED|^^^^|(215)||4|||||||||||||||||||||||||||||
IN1|1|C004||AETNA INDEMNIT|125 SOUTH MAIN STREET^SUITE 206^JACKSON HOLE^WY^49090||(215)120-5450^212|20505|||||||""|RITTER^FAMILY^PHYSICIAN|01|19501005||||||||||||||||||WAG55006|
IN1|2|CIGN||CIGNA HMO|8990 SOUTHERN BOULEVARD^^CHARLOTTE^NC^50878||(215)050-8084^1504|2056054|||||||""|RITTER^NURSE^""|02|19500501||||||||||||||||||JAGK399|
ACC|
Z01||^""^""^""|SELF EMPLOYED|ABNORMAL LABS|BJR|||||200601251534|||200601251530||^""^""^""|C004~CIGN||^^^^^^^^^
ADT_04
  $valid_message1 = format_message($valid_message1);
  $messages{ md5_hex($valid_message1) } = $valid_message1;

  my $valid_message2 = <<ORU_R01;
MSH|^~\&|PWLAB|MAIN|IBEX|F70|200701180020|RESULTR01OUT|ORU^R01|0701876153|P|2.2|||AL|NE|
PID|1||108187||WOODHOUSE^SHONTELL^D||196804100000|F||||||||||808238578|378801356||||||||
ORC|RE|00002^001|0170703186^LA01|R0701719422^LA01|CM||1^^^200701172345^^S||200701172316|IF||001694^MCLEAN^STEVEN|SM||200701180020||ERN^^SF||
OBR|1|00002^001|0170703186|3009^Complete Blood Count^LA01^3009^^LA01|S||200701172345|||001694||||200701172358|^|||00002||||||BLOOD|F|^|1^^^200701172345^^S||||^^I9|||||
OBX|001|NM|WBC^White Blood Cell Count^LA01|001|12.1|K/mcL|3.3-11.5|H|||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|002|NM|RBC^Red Blood Cell Count^LA01|002|4.3|M/mcL|3.4-5.2||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|003|NM|HGB^Hemoglobin^LA01|003|12.1|g/dl|10.9-15.6||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|004|NM|HCT^Hematocrit^LA01|004|37.4|%|31.0-47.0||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|005|NM|MCV^MCV^LA01|005|87.7|fl|80.0-100.0||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|006|NM|RDW^RDW^LA01|006|14.5|%|11.5-14.0|H|||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|007|NM|PLT COUNT^Platelet Count^LA01|007|370|K/mcL|150-450||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|008|NM|LYMPH ABS^Lymph Absolute^LA01|008|1.7|K/mcL|1.5-3.5||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|009|NM|GRAN ABS^Gran Absolute^LA01|009|9.8|K/mcL|1.5-6.6|H|||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|010|NM|MONO ABS^Mono Absolute^LA01|010|0.0|K/mcL|.1-.9|L|||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|011|NM|EOS ABS^Eosinophil Absolute^LA01|011|0.5|K/mcL|.0-.6||||F||N|200701180020|SM^Saint Mary's|KCROOK
OBX|012|NM|BASO ABS^Baso Absolute^LA01|012|0.0|K/mcL|.0-.1||||F||N|200701180020|SM^Saint Mary's|KCROOK
ORU_R01
  $valid_message2 = format_message($valid_message2);
  $messages{ md5_hex($valid_message2) } = $valid_message2;

  my $blank_messages = format_message('');
  $messages{ md5_hex($blank_messages) } = $blank_messages;

  return \%messages;

}

sub invalid_messages {

  my @messages;

  my $invalid_message1 = <<INVALID_MFN_M02;
MSH|^~\&|MIS|CVMC|BAD MESSAGE1|PULSECHECK|200610200716||MFN^M02|4381|P|2.3|4381
MFI|SM||UPD|200610200716
MFE|MDL|||MCCLO^McCarthy,Lori
STF|MCCLO||MCCARTHY^LORI^|ANE|||I|||802-371-4434^802-371-4100^802-479-3848^|CVH P O BOX 547^^BARRE^VT^05641
INVALID_MFN_M02
  $invalid_message1 =~ s/\n/\x0d/gm;
  push @messages, $invalid_message1 . END_BLOCK();

  my $invalid_message2 = <<INVALID_ORU_R01;
MSH|^~\&|CareFusion|BAD MESSAGE2|HIS|Mount Sinai Hospital|20090422152849||ORU^R01|1887897|P|2.5|||||||||
PID|||6305828||LIPTON^JULIUS^|||M||||||||||45074976|6305828||||||||||||||||||||
PV1||I|RCU^9112^A||||04143|||||||||||||||||||||||||||||||||||||||||||||||
OBR|||1488336|VITALS|||20090821114042|||aingra01|||||||||||||||||||||||||||||||||||||
OBX|||V-RESP||24|RR|||||F|||200904221528420000|||||
INVALID_ORU_R01
  $invalid_message2 =~ s/\n/\x0d/gm;
  push @messages, START_BLOCK() . $invalid_message2;

  return \@messages;

}

sub format_message {
  my $message = shift;

  $message =~ s/\n/\x0d/gm;
  return START_BLOCK() . $message . END_BLOCK();
}

package Permutor;

use strict;
use vars qw($VERSION @ISA @EXPORT @EXPORT_OK);

require Exporter;

@ISA     = qw(Exporter);
@EXPORT  = qw();
$VERSION = '0.022';

sub new {
  my $class = shift;
  my $items = [@_];
  bless [ $items, [ 0 .. $#$items ] ], $class;
}

sub reset {
  my $self  = shift;
  my $items = $self->[0];
  $self->[1] = [ 0 .. $#$items ];
  1;    # No useful return value
}

sub peek {
  my $self  = shift;
  my $items = $self->[0];
  my $rv    = $self->[1];
  @$items[@$rv];
}

sub next {
  my $self  = shift;
  my $items = $self->[0];
  my $rv    = $self->[1];    # return value array
  return unless @$rv;
  my @next = @$rv;

  # The last N items in @next (for 1 <= N <= @next) are each
  # smaller than the one before. Move those into @tail.
  my @tail = pop @next;
  while ( @next and $next[-1] > $tail[-1] ) {
    push @tail, pop @next;
  }

  # Then there's one more. Right?
  if ( defined( my $extra = pop @next ) ) {

    # The extra one exchanges with the next larger one in @tail
    my ($place) = grep $extra < $tail[$_], 0 .. $#tail;
    ( $extra, $tail[$place] ) = ( $tail[$place], $extra );

    # And the next order is what you get by assembling the three
    $self->[1] = [ @next, $extra, @tail ];
  }
  else {

    # Guess that's all....
    $self->[1] = [];
  }
  return @$items[@$rv];
}
