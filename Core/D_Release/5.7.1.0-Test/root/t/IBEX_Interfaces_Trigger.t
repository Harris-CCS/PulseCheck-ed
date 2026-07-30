#!/usr/bin/perl 
use strict;
use Test::More tests => 260;
use File::Temp qw(tempfile);
use Test::Exception;
use IO::Scalar;

BEGIN {
  use_ok('IBEX::Utils');
  use_ok('IBEX::DB');
  use_ok('IBEX::Interfaces::Trigger');
  use_ok('IBEX::Org');
  use_ok('TestMethods');
}

my @remove_files;

# --------------- PREREQUISITES  --------------- #
my $patient;
my $user;

my $org;
lives_ok { $patient = get_test_patient() } 'Get test patient';
my $site = $patient->get_field('site');
lives_ok { $user = get_test_user($site) } 'Get test user';
lives_ok { $org = IBEX::Org->new($site) } 'Get IBEX::Org for patient';
my %original_org_values;
foreach
    my $key ( keys %{ IBEX::Interfaces::Trigger::SUPPORTED_INTERFACES() } )
{

  if ( defined IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()->{ $key } ) {
    my $field = IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()->{ $key };
    $original_org_values{ $key } = $org->get_field($field);
  }
  elsif (
    defined IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()->{ $key } )
  {
    my $field = IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()->{ $key };
    $original_org_values{ $key } = $org->get_field($field);
  }

}

my %original_format_values;
foreach my $key ( keys %{ IBEX::Interfaces::Trigger::TRIGGER_FORMATS() } ) {
  my $field = IBEX::Interfaces::Trigger::TRIGGER_FORMATS()->{ $key };
  $original_format_values{ $field } = $org->get_org_option($field);
}
set_formats_to_text();

# ---------- CHECK REQUIRED ARGUMENTS ---------- #
#    [ 'ibex', 'interface', 'userid', 'org' ];

my $arguments = {};
my $error;
lives_ok { $error = IBEX::Interfaces::Trigger::create() }
'Call IBEX::Interfaces::Trigger::create with no arguments';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(), 'create',
    'ibex'
  ),
  'Check error'
);

$arguments->{ ibex } = $patient->ibex();
lives_ok { $error = IBEX::Interfaces::Trigger::create($arguments) }
'Call IBEX::Interfaces::Trigger::create with incomplete arguments (only ibex)';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(), 'create',
    'interface'
  ),
  'Check error'
);

$arguments->{ interface } = 'unknown';
lives_ok { $error = IBEX::Interfaces::Trigger::create($arguments) }
'Call IBEX::Interfaces::Trigger::create with incomplete arguments (only ibex, interface)';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(), 'create',
    'userid'
  ),
  'Check error'
);

$arguments->{ userid } = $user;
lives_ok { $error = IBEX::Interfaces::Trigger::create($arguments) }
'Call IBEX::Interfaces::Trigger::create with incomplete arguments (only ibex, interface, userid)';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(), 'create', 'org'
  ),
  'Check error'
);

$arguments->{ org } = $org;
lives_ok { $error = IBEX::Interfaces::Trigger::create($arguments) }
'Call IBEX::Interfaces::Trigger::create with invalid interface.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_INTERFACE_NOT_SUPPORTED(),
    'unknown'
  ),
  'Check error'
);

$arguments->{ org } = $org;
lives_ok { $error = IBEX::Interfaces::Trigger::create($arguments) }
'Call IBEX::Interfaces::Trigger::create with invalid interface.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_INTERFACE_NOT_SUPPORTED(),
    'unknown'
  ),
  'Check error'
);

my $text_arguments = {};
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_text($text_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_text with invalid interface.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_text', 'ibex'
  ),
  'Check error'
);

$text_arguments = { ibex => '12345678901234' };
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_text($text_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_text with invalid interface.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_text', 'interface'
  ),
  'Check error'
);

$text_arguments = { ibex => '12345678901234', interface => 'hie' };
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_text($text_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_text with invalid interface.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_text', 'site'
  ),
  'Check error'
);

my $xml_arguments = {};
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_xml($xml_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_xml with invalid arguments.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_xml', 'ibex'
  ),
  'Check error'
);

$xml_arguments->{ ibex } = '12345678901234';
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_xml($xml_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_xml with invalid arguments.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_xml', 'interface'
  ),
  'Check error'
);

$xml_arguments->{ interface} = 'ecd';
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_xml($xml_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_xml with invalid arguments.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_xml', 'source'
  ),
  'Check error'
);

$xml_arguments->{ source } = 'bad_source';
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_xml($xml_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_xml with invalid arguments.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_MISSING_ARGUMENT(),
    'write_trigger_xml', 'userid'
  ),
  'Check error'
);

$xml_arguments->{ userid } = $user;
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_xml($xml_arguments);
}
'Call IBEX::Interfaces::Trigger::write_trigger_xml with invalid interface.';
is(
  $error,
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_INVALID_SOURCE(), 'bad_source',
  ),
  'Check error'
);


# ---- TEST get_trigger_directory ---- #
# Verifies directories are correctly populated

foreach my $interface (
  keys %{ IBEX::Interfaces::Trigger::SUPPORTED_INTERFACES() } )
{
  next if IBEX::Interfaces::Trigger::DB_ONLY_TRIGGERS()->{ $interface };
  my $expected = File::Spec->canonpath(
    join( $IBEX::DIR, IBEX::Utils::get_root(), 'link', $interface ) );
  my $result;
  lives_ok {
    $result = IBEX::Interfaces::Trigger::get_trigger_directory($interface);
  }
  "Calling IBEX::Interface::Trigger::get_trigger_directory with ecd interface.";
  is( $result, $expected,
    "Verifying result from get_trigger_directory ($expected)" );
}

# Test the subdirectories
my $expected = File::Spec->canonpath(
  join( $IBEX::DIR,
    IBEX::Utils::get_root(), 'link', 'ecd', 'one', 'two', 'three' )
);
my $result;
lives_ok {
  $result =
      IBEX::Interfaces::Trigger::get_trigger_directory( 'ecd', 'one', 'two',
    'three' );
}
"Calling IBEX::Interface::Trigger::get_trigger_directory with ecd interface.";
is( $result, $expected,
  "Verifying result from get_trigger_directory ($expected)" );

# -- END TEST get_trigger_directory -- #

# ---- TEST check_directory ---- #
# Test should verify check_directory verifies the directory exists.  If not create one.

# Create new directory path does not exist and verify it does not exist
my $temp = File::Temp->newdir();
my $temp_queue_directory =
    File::Spec->canonpath( $temp . $IBEX::DIR . "createme" );
is(
  undef,
  -d $temp_queue_directory,
  "Verify directory $temp_queue_directory does not exist."
);

# Call check_directory which should create the directory
lives_ok {
  $error = IBEX::Interfaces::Trigger::check_directory($temp_queue_directory);
}
"Calling IBEX::Interface::Trigger::check_directory with should create $temp_queue_directory.";
is( undef, $error, 'Checking for error message' );

# Verify directory was created
is(
  1,
  -d $temp_queue_directory,
  "Verify directory $temp_queue_directory does exist."
);
lives_ok {
  IBEX::Interfaces::Trigger::check_directory($temp_queue_directory);
}
"Calling IBEX::Interface::Trigger::check_directory with should verify $temp_queue_directory exists.";

# Create a temporary file which should cause the check_directory to fail.
my $temporary_file = $temp_queue_directory . $IBEX::DIR . 'file.txt';
lives_ok { open( FH, ">", $temporary_file ) } 'Create temporary file.';
print FH "test";
close(FH);
lives_ok {
  $error = IBEX::Interfaces::Trigger::check_directory($temporary_file);
}
"Calling IBEX::Interface::Trigger::check_directory with bad directory name.";
is(
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_CANNOT_CREATE_DIRECTORY(),
    $temporary_file
  ),
  $error,
  'Checking for error message'
);

# -- END TEST check_directory -- #
is(
  undef,
  IBEX::Interfaces::Trigger::is_interface_enabled( $org, 'BAD' ),
  "Checking is_interface_enabled with bad interface name"
);
is(
  1,
  IBEX::Interfaces::Trigger::is_blank(''),
  "Checking is_blank with empty string"
);

# ---- TEST check_directory ---- #
my $fh;
undef $error;
lives_ok {
  $fh = IBEX::Interfaces::Trigger::get_filehandle( 'BAD FILENAME', '<',
    \$error );
}
'Calling get_filehandle with bad filename';
my $length =
    length( IBEX::Interfaces::Trigger::ERROR_UNABLE_TO_OPEN_TRIGGER() ) - 4;
is(
  substr(
    IBEX::Interfaces::Trigger::ERROR_UNABLE_TO_OPEN_TRIGGER(),
    0, $length
  ),
  substr( $error, 0, $length ),
  'Checking for error message'
);

# ---- END TEST check_directory ---- #

# ------- TEST parse_trigger_xml ------ #
undef $error;
my $trigger;
lives_ok {
  $trigger =
      IBEX::Interfaces::Trigger::parse_trigger_xml( valid_xml_file_fh(),
    \$error );
}
'Calling BEX::Interface::Trigger::read_trigger with valid XML.';
is( undef, $error, 'Checking for error message' );
is_deeply( $trigger, valid_xml_file_dump(), 'Verify trigger structure.' );

undef $error;
lives_ok {
  $trigger =
      IBEX::Interfaces::Trigger::parse_trigger_xml( bad_xml_file_fh(),
    \$error );
}
'Calling BEX::Interface::Trigger::read_trigger with bad XML.';
$length = length( IBEX::Interfaces::Trigger::ERROR_INVALID_XML() ) - 4;
is(
  substr( IBEX::Interfaces::Trigger::ERROR_INVALID_XML(), 0, $length ),
  substr( $error,                                         0, $length ),
  'Checking for error message'
);

# ----- END TEST parse_trigger_xml ---- #

# ----- TEST append_to_trigger ---- #
my $test_entry = {
  'Timestamp' => '2002-05-30T09:30:10-06:00',
  'Action'    => 'ActionValue',
  'UserID'    => 'UserID',
};
lives_ok {
  $trigger =
      IBEX::Interfaces::Trigger::append_to_trigger(
    bad_trigger_missing_data(),
    $test_entry, \$error );
}
"Calling IBEX::Interface::Trigger::_append_to_trigger with invalid trigger (missing //Data).";
is( undef, $trigger, 'Checking trigger is undefined..' );
is(
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_INVALID_TRIGGER_MISSING_ELEMENT(),
    '//Data'
  ),
  $error,
  'Checking for error message'
);

lives_ok {
  $trigger =
      IBEX::Interfaces::Trigger::append_to_trigger(
    bad_trigger_missing_data_interface_trigger(),
    $test_entry, \$error );
}
"Calling IBEX::Interface::Trigger::_append_to_trigger with invalid trigger (missing //Data/InterfaceTrigger).";
is( undef, $trigger, 'Checking trigger is undefined.' );
is(
  sprintf(
    IBEX::Interfaces::Trigger::ERROR_INVALID_TRIGGER_MISSING_ELEMENT(),
    '//Data/InterfaceTrigger'
  ),
  $error,
  'Checking for error message'
);

# Test verify new entries are added to existing trigger hashref values.
undef $error;
lives_ok {
  $trigger =
      IBEX::Interfaces::Trigger::append_to_trigger( existing_trigger(),
    $test_entry, \$error );
}
"Calling IBEX::Interface::Trigger::_append_to_trigger with an valid trigger.";
is( undef, $error, 'Checking error is undefined.' );
is_deeply( append_to_trigger_response(),
  $trigger, 'Checking trigger value returned.' );

# ----- TEST append_to_trigger ---- #

# ---------- TEST CREATION OF NEW TRIGGER FILE ---------- #
# Verify no trigger files are created because the interfaces should be disabled.
lives_ok { disable_interfaces() } 'Setting all org options to No';
lives_ok { set_formats_to_text() } 'Setting all formats to Text';
lives_ok { $org = IBEX::Org->new($site) } 'Update IBEX::Org for patient';
foreach my $interface ( keys %{ IBEX::Interfaces::Trigger::SUPPORTED_INTERFACES() } ) {

  undef $error;
  lives_ok {
    $error = IBEX::Interfaces::Trigger::create(
      interface => $interface,
      ibex      => $patient->ibex(),
      userid    => $user,
      source    => '38',
      org       => $org
    );
  }
  "Call IBEX::Interface::Trigger::create for interface $interface which is disabled.";
  ok( !$error, 'Checking error is undefined.' );
  my $text = get_text_filename( $interface, $patient->ibex(), $site );
  my $xml = get_xml_filename( $interface, $patient->ibex(), $site );
  ok( !-e $text, "Verify text trigger file was NOT created ($text)" );
  ok( !-e $xml,  "Verify XML trigger file was NOT created ($xml)" );

}

foreach my $interface ( keys %{ IBEX::Interfaces::Trigger::SUPPORTED_INTERFACES() } ) {
  lives_ok { enable_interface($interface) }
  "Enabling $interface interface ...";
  lives_ok { $org = IBEX::Org->new($site) } 'Update IBEX::Org for patient';
  undef $error;
  my $arguments = {
    interface => $interface,
    ibex      => $patient->ibex(),
    userid    => $user,
    source    => '38',
    org       => $org
  };
  $arguments->{ site } = $site if $interface eq 'hie';

  lives_ok {
    $error = IBEX::Interfaces::Trigger::create($arguments);
  }
  "Call IBEX::Interface::Trigger::create for interface $interface which is disabled.";
  is( undef, $error, 'Checking error is undefined.' );
  next if IBEX::Interfaces::Trigger::DB_ONLY_TRIGGERS()->{ $interface };
  my $text = get_text_filename( $interface, $patient->ibex(), $site );
  my $xml = get_xml_filename( $interface, $patient->ibex(), $site );
  is( 1, -e $text, "Verify text trigger file ($text) was created." );
  if (defined IBEX::Interfaces::Trigger::TRIGGER_FORMATS()->{ $interface } ) {
    is( undef, -e $xml, "Verify XML trigger file ($xml) was not created." );
  }
  lives_ok { unlink $text } "Removing text trigger file ($text)";
}

foreach my $interface ( keys %{ IBEX::Interfaces::Trigger::TRIGGER_FORMATS() } ) {

  next if exists IBEX::Interfaces::Trigger::TRIGGER_DB_INTERFACES()->{$interface};

  lives_ok { set_format( $interface, 'X' ) }
  "Setting $interface interface format to XML ...";
  lives_ok { $org = IBEX::Org->new($site) } 'Update IBEX::Org for patient';

  undef $error;
  my $arguments = {
    interface => $interface,
    ibex      => $patient->ibex(),
    userid    => $user,
    source    => '38',
    org       => $org
  };

  lives_ok {
    $error = IBEX::Interfaces::Trigger::create($arguments);
  }
  "Call IBEX::Interface::Trigger::create for interface $interface which is disabled.";
  ok( !$error, 'Checking error is undefined.' );
  my $text = get_text_filename( $interface, $patient->ibex(), $site );
  my $xml = get_xml_filename( $interface, $patient->ibex(), $site );
  ok( !-e $text, "Verify text trigger file was NOT created ($text)" );
  ok( -e $xml,  "Verify XML trigger file was created ($xml)" );
  lives_ok { unlink $xml } "Removing XML trigger file ($xml)";
}

foreach my $interface ( keys %{ IBEX::Interfaces::Trigger::TRIGGER_DB_INTERFACES() } ) {

  lives_ok { set_format( $interface, 'D' ) }
  "Setting $interface interface format to DB ...";
  lives_ok { $org = IBEX::Org->new($site) } 'Update IBEX::Org for patient';
  undef $error;
  my $arguments = {
    interface => $interface,
    ibex      => $patient->ibex(),
    userid    => $user,
    source    => '38',
    org       => $org
  };

  lives_ok {
    $error = IBEX::Interfaces::Trigger::create($arguments);
  }
  "Call IBEX::Interface::Trigger::create for interface $interface which is disabled.";
  ok( !$error, 'Checking error is undefined.' );
  my $text = get_text_filename( $interface, $patient->ibex(), $site );
  my $xml = get_xml_filename( $interface, $patient->ibex(), $site );
  ok( !-e $text, "Verify text trigger file was NOT created ($text)" );
  ok( !-e $xml,  "Verify XML trigger file was NOT created ($xml)" );
  lives_ok { unlink $xml } "Removing XML trigger file ($xml)";
}

foreach my $interface ( keys %{ IBEX::Interfaces::Trigger::TRIGGER_FORMATS() } ) {

  lives_ok { set_format( $interface, 'B' ) }
  "Setting $interface interface format to BOTH ...";
  lives_ok { $org = IBEX::Org->new($site) } 'Update IBEX::Org for patient';

  undef $error;
  my $arguments = {
    interface => $interface,
    ibex      => $patient->ibex(),
    userid    => $user,
    source    => '38',
    org       => $org
  };

  lives_ok {
    $error = IBEX::Interfaces::Trigger::create($arguments);
  }
  "Call IBEX::Interface::Trigger::create for interface $interface which is disabled.";
  ok( !$error, 'Checking error is undefined.' );
  if (!IBEX::Interfaces::Trigger::DB_ONLY_TRIGGERS()->{ $interface }) {
      my $text = get_text_filename( $interface, $patient->ibex(), $site );
      ok( -e $text, "Verify text trigger file was created ($text)" );
      lives_ok { unlink $text } "Removing trigger file ($text)";
  }

  
  if (!exists IBEX::Interfaces::Trigger::TRIGGER_DB_INTERFACES()->{$interface}) {
    my $xml = get_xml_filename( $interface, $patient->ibex(), $site );
    ok( -e $xml,  "Verify XML trigger file was created ($xml)" );
    lives_ok { unlink $xml } "Removing XML trigger file ($xml)";
  }

}

# -------- END TEST CREATION OF NEW TRIGGER FILE -------- #

# -------- TEST APPENDING TO EXISTING TRIGGER FILE ------#
my $interface = 'bil';
lives_ok { set_format( $interface, 'X' ) }
"Setting $interface interface format to XML ...";
lives_ok { $org = IBEX::Org->new($site) } 'Update IBEX::Org for patient';
my $filename;
lives_ok {
  $filename = create_trigger_file( $interface, $patient->ibex(), $site );
}
"Creating test trigger file";
is( 1, -e $filename, "Verify test XML trigger file was created ($filename)" );
$arguments = {
  interface => $interface,
  ibex      => $patient->ibex(),
  userid    => $user,
  source    => '38',
  org       => $org
};

lives_ok {
  $error = IBEX::Interfaces::Trigger::create($arguments);
}
"Call IBEX::Interface::Trigger::create for interface $interface which is disabled.";
is( undef, $error, 'Checking error is undefined.' );
my $hashref;
lives_ok { $hashref = parse_xml($filename) } 'Reading updated xml file.';
is(
  3,
  scalar @{ $hashref->{ Data }->{ InterfaceTrigger } },
  'Verifying the number of InterfaceTrigger has increased to 3'
);

# -------- TEST APPENDING TO EXISTING TRIGGER FILE ------#

$arguments = {
  append    => 1,
  interface => 'bil',
  ibex      => $patient->ibex(),
  text      => 'this stuff was added',
};
lives_ok {
  $filename = create_text_trigger_file( 'bil', $patient->ibex(), $site );
}
"Create test text trigger file";
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_text($arguments);
}
"Call IBEX::Interface::Trigger::write_trigger_text for with append.";
is( undef, $error, 'Checking error is undefined.' );
my @lines;
lives_ok {
  @lines = slurp_file_into_array($filename);
}
"Reading results from $filename";
is_deeply(
  \@lines,
  [ 'THIS FILE CONTAINS TEXT.', 'this stuff was added' ],
  "Verify text was appended."
);

delete $arguments->{ append };
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_text($arguments);
}
"Call IBEX::Interface::Trigger::write_trigger_text for with append.";
is( undef, $error, 'Checking error is undefined.' );
lives_ok {
  @lines = slurp_file_into_array($filename);
}
"Reading results from $filename";
is_deeply( \@lines, [ 'this stuff was added' ], "Verify text was appended." );

delete $arguments->{ text };
lives_ok {
  $error = IBEX::Interfaces::Trigger::write_trigger_text($arguments);
}
"Call IBEX::Interface::Trigger::write_trigger_text for with append.";
is( undef, $error, 'Checking error is undefined.' );
lives_ok {
  @lines = slurp_file_into_array($filename);
}
"Reading results from $filename";
is_deeply( \@lines, [ ], "Verify text was appended." );

#

# -------- TEST APPENDING TO EXISTING TRIGGER FILE ------#
sub disable_interfaces {

  # Reset original
  my $db = IBEX::DB->create();
  foreach my $interface (
    keys %{ IBEX::Interfaces::Trigger::SUPPORTED_INTERFACES() } )
  {
    if (
      defined IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()
      ->{ $interface } )
    {
      my $field =
          IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()->{ $interface };
      my $query = sprintf( 'UPDATE org set %s = ? where site = ?', $field );
      unless ( $db->execute( $query, 'N', $site ) ) {
        print STDERR $db->error();
      }
    }
    elsif (
      defined IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()
      ->{ $interface } )
    {
      my $option =
          IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()->{ $interface }
          + 1;
      my $query = sprintf(
        "update org set opts = stuff(opts, %s, 1, '%s') where site = ?",
        $option, 'N' );
      unless ( $db->execute( $query, $site ) ) {
        print STDERR $db->error();
      }
    }
  }

}

sub enable_interface {
  my $interface = shift;

  # Reset original
  my $db = IBEX::DB->create();

  if (
    defined IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()
    ->{ $interface } )
  {
    my $field =
        IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()->{ $interface };
    my $query = sprintf( 'UPDATE org set %s = ? where site = ?', $field );
    unless ( $db->execute( $query, 'Y', $site ) ) {
      print STDERR $db->error();
    }
  }
  elsif (
    defined IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()
    ->{ $interface } )
  {
    my $option =
        IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()->{ $interface }
        + 1;
    my $query = sprintf(
      "update org set opts = stuff(opts, %s, 1, '%s') where site = ?",
      $option, 'Y' );
    unless ( $db->execute( $query, $site ) ) {
      print STDERR $db->error();
    }
  }
}

sub set_org_options_to_yes {
  my $field = shift;

  # Reset original
  my $db = IBEX::DB->create();
  my $query = sprintf( 'UPDATE org set %s = ? where site = ?', $field );
  unless ( $db->execute( $query, 'Y', $site ) ) {
    die $db->error();
  }

}

sub set_formats_to_text {

  # Reset original
  my $db = IBEX::DB->create();
  foreach my $key ( keys %{ IBEX::Interfaces::Trigger::TRIGGER_FORMATS() } ) {
    my $field = IBEX::Interfaces::Trigger::TRIGGER_FORMATS()->{ $key } + 1;
    my $query = sprintf(
      "update org set opts = stuff(opts, %s, 1, '%s') where site = ?",
      $field, 'T' );
    unless ( $db->execute( $query, $site ) ) {
      die $db->error();
    }
  }

}

sub set_format {
  my ( $interface, $format ) = @_;

  my $db = IBEX::DB->create();
  my $field =
      IBEX::Interfaces::Trigger::TRIGGER_FORMATS()->{ $interface } + 1;
  my $query = sprintf(
    "update org set opts = stuff(opts, %s, 1, '%s') where site = ?",
    $field, $format );
  unless ( $db->execute( $query, $site ) ) {
    die $db->error();
  }
}

sub valid_xml_file_fh {
  my $fh = tempfile();
  print $fh qq{<Data>
  <InterfaceTrigger Action="REMOVE_FROM_ED" Timestamp="2002-05-30T09:30:10-06:00" UserID="1234" />
</Data>
};

  return $fh;
}

sub valid_xml_file_dump {
  return {
    'Data' => {
      'InterfaceTrigger' => [
        { 'Timestamp' => '2002-05-30T09:30:10-06:00',
          'Action'    => 'REMOVE_FROM_ED',
          'UserID'    => '1234'
        }
      ]
    }
  };
}

sub bad_xml_file_fh {
  my $fh = tempfile();
  print $fh qq{<Data>
  <InterfaceTrigger Action="REMOVE_FROM_ED" Timestamp="2002-05-30T09:30:10-06:00" UserID="1234" />
};

  return $fh;
}

sub bad_trigger_missing_data {
  return { 'MissingData' => {} };
}

sub bad_trigger_missing_data_interface_trigger {
  return { 'Data' => { 'MissingIntefaceTrigger' => {}, } };
}

sub append_to_trigger_response {
  return {
    'Data' => {
      'InterfaceTrigger' => [
        { 'Timestamp' => '2002-05-30T09:30:10-06:00',
          'Action'    => 'CHART_SIGNATURE',
          'UserID'    => '1'
        },
        { 'Timestamp' => '2002-05-30T09:30:10-06:00',
          'Action'    => 'MANUAL',
          'UserID'    => '1'
        },
        { 'Timestamp' => '2002-05-30T09:30:10-06:00',
          'Action'    => 'ActionValue',
          'UserID'    => 'UserID',
        },
      ]
    }
  };
}

sub existing_trigger {
  return {
    'Data' => {
      'InterfaceTrigger' => [
        { 'Timestamp' => '2002-05-30T09:30:10-06:00',
          'Action'    => 'CHART_SIGNATURE',
          'UserID'    => '1'
        },
        { 'Timestamp' => '2002-05-30T09:30:10-06:00',
          'Action'    => 'MANUAL',
          'UserID'    => '1'
        },
      ]
    }
  };
}

# Cleanup
END {

  # Reset original
  my $db = IBEX::DB->create();
  foreach my $interface ( keys %original_org_values ) {
    if (
      defined IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()
      ->{ $interface } )
    {
      my $field =
          IBEX::Interfaces::Trigger::INTERFACE_ORG_FIELDS()->{ $interface };
      my $query = sprintf( 'UPDATE org set %s = ? where site = ?', $field );
      unless (
        $db->execute( $query, $original_org_values{ $interface }, $site ) )
      {
        print STDERR $db->error();
      }
    }
    elsif (
      defined IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()
      ->{ $interface } )
    {
      my $option =
          IBEX::Interfaces::Trigger::INTERFACE_ORG_OPTIONS()->{ $interface }
          + 1;
      my $query = sprintf(
        "update org set opts = stuff(opts, %s, 1, '%s') where site = ?",
        $option, $original_org_values{ $interface } );

      unless (
        $db->execute( $query, $site ) )
      {
        print STDERR $db->error();
      }
    }
  }

  # Reset original
  # update org set opts = stuff(opts, 76, 1, 'N')
  foreach my $field ( keys %original_format_values ) {
    my $query = sprintf(
      "update org set opts = stuff(opts, %s, 1, '%s') where site = ?",
      $field + 1, $original_format_values{ $field } );
    unless ( $db->execute( $query, $site ) ) {
      print STDERR $db->error();
    }
  }
  
  # Cleanup files
  foreach my $file (@remove_files) {
    next unless -e $file && -t $file;
    unlink ($file);
  }
}

sub get_text_filename {
  my ( $interface, $ibex, $site ) = @_;

  # Get trigger directory
  my $directory =
      IBEX::Interfaces::Trigger::get_trigger_directory( $interface,
    $interface eq IBEX::Interfaces::Trigger::HIE() ? $site : () );

  # Write Trigger File
  my $filename =
      File::Spec->canonpath( join( $IBEX::DIR, $directory, $ibex ) );

  push @remove_files, $filename;
  return $filename;
}

sub get_xml_filename {
  my ( $interface, $ibex, $site ) = @_;

  # Get trigger directory
  my $directory = IBEX::Interfaces::Trigger::get_trigger_directory(
    $interface,
    $interface eq IBEX::Interfaces::Trigger::HIE()
    ? ( $site, 'xml' )
    : ('xml')
  );

  # Write Trigger File
  my $filename =
      File::Spec->canonpath( join( $IBEX::DIR, $directory, $ibex . ".xml" ) );

  push @remove_files, $filename;
  return $filename;
}

sub create_trigger_file {
  my ( $interface, $ibex, $site ) = @_;

  my $fh;
  my $filename = get_xml_filename( $interface, $ibex, $site );
  open( $fh, ">", $filename )
      || die "Cannot create trigger file $filename: $!";
  print $fh <<XML;
<Data>
  <InterfaceTrigger Action="REMOVE_FROM_ED" Timestamp="2002-05-30T09:30:10-06:00" UserID="1234" />
  <InterfaceTrigger Action="CHART_SIGNATURE" Timestamp="2002-05-30T09:30:10-06:00" UserID="1234" />
</Data>
XML
  close($fh);

  return $filename;
}

sub create_text_trigger_file {
  my ( $interface, $ibex, $site ) = @_;

  my $fh;
  my $filename = get_text_filename( $interface, $ibex, $site );
  open( $fh, ">", $filename )
      || die "Cannot create trigger file $filename: $!";
  print $fh "THIS FILE CONTAINS TEXT.\n";
  close($fh);

  return $filename;
}

sub parse_xml {
  my $filename = shift;

  my $parser = new XML::Simple(
    'KeyAttr'       => '',
    'KeepRoot'      => 1,
    'ForceArray'    => ['InterfaceTrigger'],
    'SuppressEmpty' => 1,
  );

  # Parse XML and return hashref
  my $trigger;
  eval { $trigger = $parser->XMLin($filename); };
  if ($@) {
    die $@;
  }

  return $trigger;

}

sub slurp_file_into_array {
  my $filename = shift;

  my @array;
  open( FH, "<", $filename ) || die "Cannot open file $filename: $!";
  while (<FH>) {
    chomp $_;
    push @array, $_;
  }
  close(FH);

  return @array;
}

__END__
