#!/usr/bin/perl
use strict;

use Test::More tests => 21;
use Test::Exception;
use File::Temp qw/ tempfile /;

use lib '..\..\..\root';

use_ok('IBEX::DB');
use_ok('TransferTool::Logger');

use constant DEFAULT_ARGUMENTS => {
  'db'       => undef,
};

use constant TEST_ARGUMENTS => {
  'db'       => undef,
};

my $logger;
lives_ok { $logger = TransferTool::Logger->new() }
'Constructor - No Arguments';
isa_ok( $logger, 'TransferTool::Logger' );

my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $logger->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

dies_ok{ $logger->db( TransferTool::Logger->new() ) } 'Verifting TransferTool::Logger::db rejects invalid objects';
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{db} = IBEX::DB->create('touchpoint');
foreach my $key ( keys %arguments ) {
  lives_ok { $logger->$key( $arguments{ $key } ) }
  "Verifying TransferTool::Logger::$key setter";
  is(
    $logger->$key(),
    $arguments{ $key },
    "Verifying TransferTool::Logger::$key getter"
  );
}

lives_ok { $logger = TransferTool::Logger->new(%arguments) }
'Constructor - Passing Arguments';
foreach my $key ( keys %arguments ) {
  is(
    $logger->$key(),
    $arguments{ $key },
    "Verifying value of $key was correctly set"
  );
}

my (undef, $filename) = tempfile(OPEN => 0);
$logger->redirect_output($filename);
is ( $logger->logfile(), $filename, "Verifying Logger->logfile() returns the correct filename");

my $message = 'The_quick_brown_fox_jumps_over_the_lazy_dog';
lives_ok { $logger->info({ additional_info => $message, instance_id => 255 }) } 'Logging message to touchpoint db';
lives_ok { $logger->info({ additional_info => $message, instance_id => 255 }) } 'Logging message to touchpoint db';

my %message = %{ TransferTool::Logger::PIE_INFO_LOG_FIELDS() };
$message{ instance_id } = 255;
$message{ message_id } = '12345';
$message{ info_date_time } = '20130101120000';
$message{ message_code } = 'PE_111';
$message{ additional_info } = 'testing TransferTool::Logger';
lives_ok { $logger->info(\%message) } 'Logging message (hashref) to touchpoint db';

lives_ok { $logger->error(\%message) } 'Logging message (hashref) to touchpoint db';


lives_ok { $logger->log('The_quick_brown_fox_jumps_over_the_lazy_dog', 'STATUS', 'ALIAS', 'MESSAGEID') } 'Logging message (complete hashref) to logfile';
lives_ok { $logger->log('The_quick_brown_fox_jumps_over_the_lazy_dog', undef, 'ALIAS', 'MESSAGEID') } 'Logging message (hashref - missing status) to logfile';
lives_ok { $logger->log('The_quick_brown_fox_jumps_over_the_lazy_dog', 'STATUS', undef, 'MESSAGEID') } 'Logging message (hashref - missing alias) to logfile';
lives_ok { $logger->log('The_quick_brown_fox_jumps_over_the_lazy_dog', 'STATUS', 'ALIAS') } 'Logging message (hashref - missing message_id) to logfile';


my @time = localtime();
my $timestamp = POSIX::strftime('%c', @time);
is( $logger->timestamp('%c', @time), $timestamp, 'Testing Logger::timestamp()');

$logger->db(IBEX::DB->create());
$message = 'The_quick_brown_fox_jumps_over_the_lazy_dog';
dies_ok { $logger->info( { additional_info => $message, instance_id => 255 }) } 'Logging message should fail because of SQL error';






