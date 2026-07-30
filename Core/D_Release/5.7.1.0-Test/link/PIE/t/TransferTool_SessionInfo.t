#!/usr/bin/perl -w
use strict;

use lib '..\..\..\root';

use Test::More tests => 97;
use Test::Exception;
use File::Temp qw/ tempdir /;
use Storable qw(lock_store lock_retrieve);

use_ok('TransferTool::SessionInfo');

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'active'             => 0,
  'active_client'      => 0,
  'active_description' => undef,
  'alias'              => undef,
  'client'             => 0,
  'code'               => undef,
  'description'        => undef,
  'directory'          => undef,
  'instance'           => undef,
  'module'             => undef,
  'processing'         => 0,
  'product'            => undef,
  'state'              => 0,
  'type'               => undef,
};

use constant TEST_ARGUMENTS => {
  'active'             => 1,
  'active_client'      => 1,
  'active_description' => 'active description',
  'alias'              => 'alias',
  'client'             => 1,
  'code'               => 'code',
  'description'        => 'description',
  'directory'          => tempdir(),
  'instance'           => 99,
  'module'             => 'module',
  'processing'         => 1,
  'product'            => 'product',
  'state'              => 1,
  'type'               => 'product',
};

my $session_info;
lives_ok { $session_info = TransferTool::SessionInfo->new() } 'Constructor - No Arguments';
isa_ok( $session_info, 'TransferTool::SessionInfo' );
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( sort keys %defaults ) {
  is(
    $session_info->$key(),
    $defaults{ $key },
    "Verifying default value of $key"
  );
}

lives_ok { $session_info = TransferTool::SessionInfo->new({ 'product' => 'test' }) } 'Constructor - Passing Arguments';
is($session_info->product(), 'test', 'Verify product was updated using the constructor');

dies_ok { $session_info->save() } 'Saving session dies because directory is not defined';
$session_info->directory('bad_path');
dies_ok { $session_info->save() } 'Saving session dies because directory is an invalid path';
dies_ok { $session_info->instance('BAD') } 'Verify instance fails when value is not numeric';

my %arguments = %{ TEST_ARGUMENTS() };
foreach my $key ( keys %arguments ) {
  lives_ok { $session_info->$key( $arguments{ $key } ) }
  "Verifying SessionInfo::$key setter";
  is(
    $session_info->$key(),
    $arguments{ $key },
    "Verifying SessionInfo::$key getter"
  );
}

my %values = %{ TEST_ARGUMENTS() };
lives_ok { $session_info = TransferTool::SessionInfo->new(%values) }
'Constructor - Passed hashref arguments';
isa_ok( $session_info, 'TransferTool::SessionInfo' );

foreach my $key ( sort keys %values ) {
  is(
    $session_info->$key(),
    $values{ $key },
    "Verifying value of $key was set during initialization."
  );
}

lives_ok { $session_info->save() } 'Saving session info to file ('  . $session_info->directory() . ')';

my %test_arguments = %{ TEST_ARGUMENTS() };
my %test_arguments2 = %{ TEST_ARGUMENTS() };
$test_arguments2{alias}  = 'alias2';

my $session_info2;
lives_ok { $session_info2 = TransferTool::SessionInfo->new( %test_arguments2 ) }
'Constructor - Passed hashref arguments - 2nd instance';
lives_ok { $session_info2->save() } 'Saving session info to file ('  . $session_info->directory() . ') - 2nd instance';

$test_arguments{'description'} = 'Updated description';
$session_info->description( $test_arguments{'description'} );
lives_ok { $session_info->save() } 'Saving session info to file ('  . $session_info->directory() . ')';

my $session_list = get_session_list(\%test_arguments);
foreach my $key ( sort keys %{ $session_list->{ alias } } ) {
 is(
    $session_list->{ alias }->{ $key },
    $test_arguments{ $key },
    "Verifying stored value $key matches 1st instance."
  );   
}

foreach my $key ( sort keys %{ $session_list->{ alias2 } } ) {
 is(
    $session_list->{ alias2 }->{ $key },
    $test_arguments2{ $key },
    "Verifying stored value $key matches 2nd instance."
  );   
}

sub get_session_list {
    my $data = shift;
    
    my $filename = sprintf( '%s\%d_session_info', $data->{directory}, $data->{ instance } );
    return lock_retrieve($filename);
}


