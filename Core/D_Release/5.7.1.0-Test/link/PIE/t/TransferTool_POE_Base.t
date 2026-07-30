#!/usr/bin/perl
use strict;

use Test::More tests => 56;
use Test::Output;
use File::Temp qw/ tempdir /;
use Test::Exception;

use lib '..\..\..\root';

use_ok('TransferTool::Logger');
use_ok('TransferTool::POE::Base');

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'cmdqueue'          => undef,
  'db'                => undef,
  'instance'          => undef,
  'local_root'        => undef,
  'logger'            => undef,
  'root'              => undef,
  'trigger_directory' => undef,
};

# Test Arguments
use constant TEST_ARGUMENTS => {
  'cmdqueue'          => tempdir(),
  'db'                => undef,
  'instance'          => 255,
  'local_root'        => tempdir(),
  'logger'            => undef,
  'root'              => tempdir(),
  'trigger_directory' => tempdir(),
};

# Constructor - No Arguments
my $base;
lives_ok { $base = TransferTool::POE::Base->new() }
'Constructor - No Arguments';
isa_ok( $base, 'TransferTool::POE::Base' );

foreach my $key ( keys %{ DEFAULT_ARGUMENTS() } ) {
  is(
    $base->$key(),
    DEFAULT_ARGUMENTS()->{ $key },
    "Verifying default '$key' value"
  );
}

# Constructor - Arguments hashref
my $arguments = create_test_arguments();
lives_ok { $base = TransferTool::POE::Base->new($arguments) }
'Constructor - Arguments hashref';
isa_ok( $base, 'TransferTool::POE::Base' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $base->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# Constructor - Arguments array
my %arguments_hash = %{ $arguments };
lives_ok { $base = TransferTool::POE::Base->new(%arguments_hash) }
'Constructor - Arguments array';
isa_ok( $base, 'TransferTool::POE::Base' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $base->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# Constructor - Arguments hash
my @arguments_array;
while ( my ( $key, $value ) = each %arguments_hash ) {
  push @arguments_array, $key;
  push @arguments_array, $value;
}
lives_ok { $base = TransferTool::POE::Base->new(%arguments_hash) }
'Constructor - Arguments array';
isa_ok( $base, 'TransferTool::POE::Base' );
foreach my $key ( keys %{ $arguments } ) {
  is(
    $base->$key(),
    $arguments->{ $key },
    "Verifying '$key' was set correctly."
  );
}

# Verify setter check
dies_ok { $base->db($base) } 'Verify db() only accepts IBEX:::DB';
dies_ok { $base->logger($base) }
'Verify logger() only accepts TransferTool::Logger';
dies_ok { $base->instance('one') } 'Verify instance() only accepts integers';

# -- Verify default directories values
lives_ok {
  $base = TransferTool::POE::Base->new(
    'local_root' => TEST_ARGUMENTS()->{ 'local_root' }, 'root' => TEST_ARGUMENTS()->{ 'root' } );
}
'Constructor - local_root only';

is(
  $base->cmdqueue(),
  sprintf( '%s\link\pie\cmdqueue', TEST_ARGUMENTS()->{ 'root' } ),
  'Checking cmdqueue ({root}\link\pie\cmdquque)'
);
is( $base->trigger_directory(),
  undef, 'Checking trigger_directory is undef (missing instance)' );
lives_ok { $base->instance( TEST_ARGUMENTS()->{ 'instance' } ) }
'Setting instance';

is(
  $base->trigger_directory(),
  sprintf(
    '%s\link\pie\link\triggers\%03d_xml',
    TEST_ARGUMENTS()->{ 'local_root' },
    TEST_ARGUMENTS()->{ 'instance' },
  ),
  'Checking trigger_directory ({local root}\link\pie\link\triggers\999_xml)'
);

# Verify alias
$base->{ _alias } = 'testalias';
is( $base->alias, 'testalias', 'Checking alias' );

# Verify logging
lives_ok { $base = TransferTool::POE::Base->new($arguments) }
'Constructor - Arguments hashref';
$base->{ _alias } = 'testalias';
my $debug = 'The quick brown fox jumps over the lazy dog';
stdout_like { $base->debug($debug) } qr/\[DEBUG\] testalias - $debug$/, 'Testing debug message';
stdout_like { $base->log($debug) } qr/\[LOG\] testalias - $debug$/, 'Testing log message';
my $error = 'Something bad happened!';
stdout_like { $base->error('123456789', $error) } qr/\[ERROR\] testalias - $error \(MESSAGE ID: 123456789\)$/, 'Testing error message';
stdout_like { $base->error('123456789', { message => $error, code => 'PM_11' } ) } qr/\[ERROR\] testalias - $error \(MESSAGE ID: 123456789\)$/, 'Testing error message';
my $info = 'Something good happened!';
stdout_like { $base->info('123456789', $info) } qr/\[INFO\] testalias - $info \(MESSAGE ID: 123456789\)$/, 'Testing error message';
stdout_like { $base->info('123456789', { message => $info, code => 'PM_11' }) } qr/\[INFO\] testalias - $info \(MESSAGE ID: 123456789\)$/, 'Testing error message';
sub create_test_arguments {

  # -- Verify pass arguemnts to constructor as hashref
  my %arguments = %{ TEST_ARGUMENTS() };
  lives_ok { $arguments{ db } = IBEX::DB->create() }
  'Creating IBEX::DB object';
  lives_ok {
    $arguments{ logger } =
        TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
  }
  'Creating TransferTool::Logger object';

  return \%arguments;
}
