#!/usr/bin/perl
use strict;

use Test::More tests => 91;
use Test::Exception;
use File::Temp qw/ tempfile /;
use File::Spec;

BEGIN {
	push @INC,"c:/ibex/root/";
	push @INC,"c:/ibex/link/PIE/";
}

use_ok('IBEX::Utils');
use_ok('TransferTool::Constants');
use_ok('TransferTool::Config::Interface');

use constant DEFAULT_ARGUMENTS => { 'name' => undef, };

use constant TEST_ARGUMENTS => { 'name' => 'Testing', };

my $interface;
lives_ok { $interface = TransferTool::Config::Interface->new() }
'Constructor - No Arguments';
isa_ok( $interface, 'TransferTool::Config::Interface' );

my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $interface->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

lives_ok {
  $interface = TransferTool::Config::Interface->new( 'name', 'test' );
}
'Constructor - Passing Arguments';
is( $interface->name(), 'test', "Verify value of name was correctly set" );
is_deeply(
  [],
  $interface->available_options(),
  'Verify available_options is empty'
);

my %arguments = %{ TEST_ARGUMENTS() };
lives_ok { $interface = TransferTool::Config::Interface->new(%arguments) }
'Constructor - Passing Arguments';
foreach my $key ( keys %arguments ) {
  is(
    $interface->$key(),
    $arguments{ $key },
    "Verifying value of $key was correctly set"
  );
}

lives_ok { $interface = TransferTool::Config::Interface->new( \%arguments ) }
'Constructor - Passing Arguments';
foreach my $key ( keys %arguments ) {
  is(
    $interface->$key(),
    $arguments{ $key },
    "Verifying value of $key was correctly set"
  );
}

my $result;
dies_ok { $result = $interface->queue('badoption') }
'Dies on invalid queue option name';
lives_ok { $result = $interface->_add_queue_option('option', 'value') }
'Populate queue hashref';
lives_ok {
  $result =
      $interface->queue( 'badoption', TransferTool::Constants::FALSE() );
}
'lives on invalid queue option name ($die_on_undefined = FALSE)';

# -- Check default values
is_deeply( [], $interface->errors(), 'Check errors returns an empty array.' );
lives_ok { $interface->_add_error() } 'Check add_error lazy initialization.';
dies_ok { $interface->option('badoption') }
'Check dies when options have not been parsed';

# -- ERROR Unable to parse inteface. Missing name.
lives_ok { $interface = TransferTool::Config::Interface->new() }
'Reset object - No Arguments';
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse( valid_interface() ); }
"Calling TransferTool::Config::Interface::parse without interface name";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
is_deeply( [ TransferTool::Config::Interface::ERROR_MISSING_NAME() ],
  $interface->errors(), 'Check error returned.' );

# -- Set interface name
my $interface_name = 'cancel_discharge';
lives_ok { $interface->name($interface_name); }
"Setting inteface name ($interface_name)";
is( $interface_name, $interface->name(),
  "Getting interface name($interface_name)" );

# -- ERROR Unable to parse inteface. Missing name.
my $xpath_root = '//instance/outbound/paths/cancel_discharge';
my $hashref    = valid_interface();
delete $hashref->{ product };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with hashref missing product";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
my $xpath = sprintf( '%s/@product', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_PRODUCT(),
      $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing description.
$hashref = valid_interface();
delete $hashref->{ description };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with hashref missing description";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/@description', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_DESCRIPTION(),
      $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing code.
$hashref = valid_interface();
delete $hashref->{ code };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with hashref missing code";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/@code', $xpath_root );
is_deeply(
  [ sprintf( TransferTool::Config::Interface::ERROR_MISSING_CODE(), $xpath )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module.
$hashref = valid_interface();
delete $hashref->{ module };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with hashref missing module";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_MODULE(), $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module name.
$hashref = valid_interface();
delete $hashref->{ module }->{ name };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with module hashref missing name";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/@name', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_MODULE_NAME(),
      $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module name.
$hashref = valid_interface();
delete $hashref->{ module }->{ active };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with module hashref active name";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/@active', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_MODULE_ACTIVE(),
      $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module.
$hashref             = valid_interface();
$hashref->{ module } = 'string';
$result              = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with module that is not a hashref";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_MODULE(), $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module options.
$hashref = valid_interface();
delete $hashref->{ module }->{ options };
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with module options missing";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_MODULE_OPTIONS(),
      $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module options.
$hashref = valid_interface();
$hashref->{ module }->{ options } = 'string';
$result = TransferTool::Config::Interface::SUCCESS();
lives_ok { $result = $interface->parse($hashref); }
"Calling TransferTool::Config::Interface with module options that is not a hashref";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options', $xpath_root );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_MISSING_MODULE_OPTIONS(),
      $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing module option val
lives_ok {
  $result = $interface->parse( bad_interface_missing_option_val() );
}
"Calling TransferTool::Config::Interface with option that is missing val element";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options/%s', $xpath_root, 'no_val' );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_OPTION_NO_VAL(),
      'no_val', $xpath
    )
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse interface. Missing trigger module
lives_ok {
  $result = $interface->parse( bad_interface_trigger_missing_module() );
}
"Calling TransferTool::Config::Interface with option that is missing trigger module";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options/%s', $xpath_root, 'remove_from_er' );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_NO_MODULE(),
      $xpath,
    ),
    sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_OPTION(),
      'remove_from_er', $xpath,
    ),
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Missing trigger file_regex
lives_ok {
  $result = $interface->parse( bad_interface_trigger_missing_file_regex() );
}
"Calling TransferTool::Config::Interface with option that is missing trigger file_regex";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options/%s', $xpath_root, 'remove_from_er' );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_NO_FILE_REGEX(),
      $xpath,
    ),
    sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_OPTION(),
      'remove_from_er', $xpath,
    ),
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Bad trigger file_regex
lives_ok {
  $result = $interface->parse( bad_interface_trigger_bad_file_regex() );
}
"Calling TransferTool::Config::Interface with option that has a bad trigger file_regex";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options/%s', $xpath_root, 'remove_from_er' );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_REGULAR_EXPRESSION(
      ),
      '36_\d[14',
      $xpath,
    ),
    sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_OPTION(),
      'remove_from_er', $xpath,
    ),
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Bad trigger priority
lives_ok {
  $result = $interface->parse( bad_interface_trigger_invalid_priority() );
}
"Calling TransferTool::Config::Interface with option that has a bad trigger priority";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/options/%s', $xpath_root, 'remove_from_er' );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_PRIORITY(),
      'one', $xpath,
    ),
    sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_TRIGGER_OPTION(),
      'remove_from_er', $xpath,
    ),
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- Parse inteface with no queue settings
lives_ok {
  $result = $interface->parse( bad_interface_missing_queue() );
}
"Calling TransferTool::Config::Interface with missing queue options";
is($result,TransferTool::Config::Interface::SUCCESS());

# -- ERROR Unable to parse inteface. Missing queue settings
lives_ok {
  $result = $interface->parse( bad_interface_invalid_queue() );
}
"Calling TransferTool::Config::Interface with invalid queue options";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
$xpath = sprintf( '%s/module/queue', $xpath_root, 'remove_from_er' );
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_INVALID_QUEUE_OPTIONS(),
      $xpath,
    ),
  ],
  $interface->errors(),
  'Check error returned.'
);

# -- ERROR Unable to parse inteface. Invalid variable in queue options
lives_ok {
  $result = $interface->parse( bad_interface_queue_invalid_variable() );
}
"Calling TransferTool::Config::Interface with invalid variable in queue options";
is(
  $result,
  TransferTool::Config::Interface::FAILURE(),
  'Verifying call resulted in TransferTool::Config::Interface::FAILURE()'
);
is_deeply(
  [ sprintf(
      TransferTool::Config::Interface::ERROR_UNKNOWN_VARIABLE(),
      'BADVARIABLE',
    ),
  ],
  $interface->errors(),
  'Check error returned.'
);


# -- SUCCES parse inteface.
$result = TransferTool::Config::Interface::FAILURE();
lives_ok { $result = $interface->parse( valid_interface() ); }
"Calling TransferTool::Config::Interface::parse with valid hashref";
is(
  $result,
  TransferTool::Config::Interface::SUCCESS(),
  'Verifying call resulted in TransferTool::Config::Interface::SUCCESS()'
);
is_deeply( [], $interface->errors(), 'Check errors returned.' );
is( 'bil', $interface->code(), "Verifying code was populated correctly." );
is(
  'Outbound ADT - Cancel Discharge',
  $interface->description(),
  "Verifying description was populated correctly."
);
is( 'PulseCheck', $interface->product(),
  "Verifying product was populated correctly." );
is( 'TransferTool', $interface->module(),
  "Verifying module was populated correctly." );
is( TransferTool::Config::Interface::YES(),
  $interface->active(), "Verifying active was populated correctly." );
is(
  60,
  $interface->option('interval'),
  "Verifying option interval was populated correctly."
);
is_deeply( valid_triggers(), $interface->triggers(), 'Verify triggers' );
is_deeply(
  [ 'interval',          'no_option',
    'not_yes_no_option', 'remove_from_er',
    'triage',            'type_not_path'
  ],
  $interface->available_options(),
  'Verify available_options'
);
is(
  sprintf( '%s\link\tri', File::Spec->canonpath( IBEX::Utils::get_root() ) ),
  $interface->queue('directory'),
  "Verifying queue option 'directory' was populated correctly."
);

dies_ok { $result = $interface->option('badoption') }
'Dies on invalid option name';
lives_ok {
  $result =
      $interface->option( 'badoption', TransferTool::Constants::FALSE() );
}
'lives on invalid option name ($die_on_undefined = FALSE)';

is( $interface->_parse_option('not a hashref'),
  undef, "Verify _parse_option returns undef on invalid option" );
is(
  $interface->_parse_option(
    { 'label'  => 'Outbound ADT - Cancel Discharge',
      'select' => 'YES|NO'
    }
  ),
  undef,
  "Verify _parse_option returns undef when val is missing"
);

sub bad_interface_trigger_invalid_priority {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'      => 'directory',
        'directory' => {
          'val'   => 'C:\\ibex\\link\\tri\\',
          'type'  => 'path',
          'label' => 'Directory',
          'size'  => '40'
        },
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'priority'   => 'one',
          'type'       => 'trigger',
          'file_regex' => '38_R_\d{14}',
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module'     => 'TransferTool::Trigger::Generic',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub valid_interface {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'queue'   => { 'directory' => '$$ROOT$$\link\tri', },
      'options' => {
        'sort'     => 'directory',
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'       => 'trigger',
          'file_regex' => '38_R_\d{14}',
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module'     => 'TransferTool::Trigger::Generic',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub bad_interface_missing_queue {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'     => 'directory',
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'       => 'trigger',
          'file_regex' => '38_R_\d{14}',
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module'     => 'TransferTool::Trigger::Generic',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub bad_interface_invalid_queue {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'     => 'directory',
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'       => 'trigger',
          'file_regex' => '38_R_\d{14}',
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module'     => 'TransferTool::Trigger::Generic',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name'  => 'TransferTool',
      'queue' => [
        { 'directory' => '$$ROOT$$\\link\\tri' },
        { 'directory' => '$$ROOT$$\\link\\tri' }
      ],
    },
    'code' => 'bil'
  };
}

sub bad_interface_queue_invalid_variable {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'     => 'directory',
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'       => 'trigger',
          'file_regex' => '38_R_\d{14}',
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module'     => 'TransferTool::Trigger::Generic',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name'  => 'TransferTool',
      'queue' => { 'directory' => '$$BADVARIABLE$$\\link\\tri' },
    },
    'code' => 'bil'
  };
}

sub bad_interface_trigger_missing_module {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'      => 'directory',
        'directory' => {
          'val'   => 'C:\\ibex\\link\\tri\\',
          'type'  => 'path',
          'label' => 'Directory',
          'size'  => '40'
        },
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'       => 'trigger',
          'file_regex' => '38_R_\d{14}',
          'priority'   => 1,
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub bad_interface_trigger_missing_file_regex {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'      => 'directory',
        'directory' => {
          'val'   => 'C:\\ibex\\link\\tri\\',
          'type'  => 'path',
          'label' => 'Directory',
          'size'  => '40'
        },
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'   => 'trigger',
          'val'    => 'REMOVE_FROM_ER',
          'label'  => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module' => 'TransferTool::Trigger::Generic',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub bad_interface_trigger_bad_file_regex {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'      => 'directory',
        'directory' => {
          'val'   => 'C:\\ibex\\link\\tri\\',
          'type'  => 'path',
          'label' => 'Directory',
          'size'  => '40'
        },
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'type_not_path' => {
          'type'   => 'not_path',
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
        'triage' => {
          'type'       => 'trigger',
          'file_regex' => '36_\d{14}',
          'priority'   => 1,
          'val'        => 'TRIAGE',
          'label'      => 'Triage Trigger Type - 36_{IBEX} ',
          'module'     => 'TransferTool::Trigger::Generic',
        },
        'remove_from_er' => {
          'type'       => 'trigger',
          'val'        => 'REMOVE_FROM_ER',
          'label'      => 'Remove From ER Trigger Type - 38_R_{IBEX}',
          'module'     => 'TransferTool::Trigger::Generic',
          'file_regex' => '36_\d[14',
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub bad_interface_missing_option_val {
  return {
    'product'     => 'PulseCheck',
    'description' => 'Outbound ADT - Cancel Discharge',
    'module'      => {
      'options' => {
        'sort'      => 'directory',
        'directory' => {
          'val'   => 'C:\\ibex\\link\\tri\\',
          'type'  => 'path',
          'label' => 'Directory',
          'size'  => '40'
        },
        'interval' => {
          'val' => '60',
          'label' =>
              'Number of seconds the directory is scanned for new files',
          'size' => '5'
        },
        'no_val' => {
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'YES|NO'
        },
        'not_yes_no_option' => {
          'val'    => 'NO',
          'label'  => 'Outbound ADT - Cancel Discharge',
          'select' => 'ONE|TWO'
        },
      },
      'active' => {
        'val'    => 'YES',
        'label'  => 'Outbound ADT - Cancel Discharge',
        'select' => 'YES|NO'
      },
      'name' => 'TransferTool'
    },
    'code' => 'bil'
  };
}

sub valid_triggers {
  return {
    'triage' => {
      'priority'       => '000001',
      'label'          => 'Triage Trigger Type - 36_{IBEX} ',
      'val'            => 'TRIAGE',
      'type'           => 'trigger',
      'file_regex'     => '36_\\d{14}',
      'module'         => 'TransferTool::Trigger::Generic',
      'compiled_regex' => qr/36_\d{14}/,
    },
    'remove_from_er' => {
      'priority'       => '009000',
      'label'          => 'Remove From ER Trigger Type - 38_R_{IBEX}',
      'val'            => 'REMOVE_FROM_ER',
      'type'           => 'trigger',
      'file_regex'     => '38_R_\\d{14}',
      'module'         => 'TransferTool::Trigger::Generic',
      'compiled_regex' => qr/38_R_\d{14}/,
    }
  };
}
