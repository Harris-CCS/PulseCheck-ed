use strict;

use Test::More tests => 35;
use Data::Dumper;
use TestMethods;

our $ROOT = get_root();

require "${ROOT}link\\RulesEngine\\RULE\\LOGGING.pm";

my $fp;
my @info;
my ( $year, $month, $day ) = (localtime())[5,4,3];
my $DATE = sprintf '%d%02d%02d', $year+1900, $month+1, $day;
my $FILE = "${ROOT}temp\\${DATE}rul.txt";
my $STDOUT = "${ROOT}temp\\${DATE}stdout.txt";

unlink $FILE, $STDOUT;

{
	open STDOUT, ">$STDOUT";
	my $log = new RULE::LOGGING ( { 'debug' => 0, 'log_root' => $ROOT.'temp', 'log_suffix' => 'rul' } );
	ok ( $log, 'object created' );
	ok ( -e $FILE, 'log file created' );
	$log->print ( 'print' );
	$log->debug ( 'debug' );
	$log->debug2 ( 'debug1' );
	close STDOUT;
}
open $fp, $FILE;
@info = map { s/^[[].+[]] //; chomp; $_; } <$fp>;
close $fp;
is ( $info[0], 'print', "'print' output exists" ); 
is ( $info[1], undef, "'debug' output does not exist" ); 
is ( $info[2], undef, "'debug2' output does not exist" );
open $fp, $STDOUT;
@info = <$fp>;
close $fp;
ok ( ! @info, 'No STDOUT output generated' );
ok ( unlink ( $FILE ), "log file deleted '$FILE'" );
unlink ( $STDOUT );

{
	open STDOUT, ">$STDOUT";
	my $log = new RULE::LOGGING ( { 'log_root' => $ROOT.'temp', 'debug' => 1 } );
	ok ( $log, 'object created' );
	ok ( -e $FILE, 'log file created' );
	$log->print ( 'print' );
	$log->debug ( 'debug' );
	$log->debug2 ( 'debug2' );
	close STDOUT;	
}
open $fp, $FILE;
my @info = map { s/^[[].+[]] //; chomp; $_; } <$fp>;
close $fp;
is ( $info[0], 'print', "'print' output exists" ); 
is ( $info[1], 'Debug1 : debug', "'debug' output exists" ); 
is ( $info[2], undef,   "'debug2' output does not exist" ); 
open $fp, $STDOUT;
@info = <$fp>;
close $fp;
is ( scalar @info, 0, 'STDOUT output generated' );
unlink $FILE, $STDOUT;
ok ( ! -e $FILE, 'log file deleted' );


{
	open STDOUT, ">$STDOUT";
	my $log = new RULE::LOGGING ( { 'log_root' => $ROOT.'temp', 'debug' => 2, 'trace' => 1 } );
	ok ( $log, 'object created' );
	ok ( -e $FILE, 'log file created' );
	$log->print ( 'print' );
	$log->debug ( 'debug' );
	$log->debug2 ( 'debug2' );
	close STDOUT;
}
open $fp, $FILE;
my @info = map { s/^[[].+[]] //; chomp; $_; } <$fp>;
close $fp;
is ( $info[0], 'print',  "'print' output exists" ); 
is ( $info[1], 'Debug1 : debug',  "'debug' output exists" ); 
is ( $info[2], 'Debug2 : debug2', "'debug2' output does not exist" ); 
is ( $info[3], undef,    "output ends properly" ); 
open $fp, $STDOUT;
@info = <$fp>;
close $fp;
is ( scalar @info, 3, 'STDOUT output generated' );
unlink $FILE, $STDOUT;
ok ( ! -e $FILE, 'log file deleted' );


{
	my $log = new RULE::LOGGING ( { 'log_root' => $ROOT.'temp' } );
	ok ( $log, 'object created' );
	ok ( -e $FILE, 'log file created' );
	$log->debug1 ( 'autoload' );
}
open $fp, $FILE;
my @info = map { s/^[[].+[]] //; chomp; $_; } <$fp>;
close $fp;
is ( $info[0], '', "'autoload' spacer line exists" ); 
is ( $info[1], ' -- use AUTOLOAD in RULE::LOGGING - RULE::LOGGING::debug1 -- ', "AUTOLOAD info output exists" ); 
is ( $info[2], ' -- autoload',   "'autoload' output does not exist" ); 
unlink $FILE;
ok ( ! -e $FILE, 'log file deleted' );


{
	open STDOUT, ">$STDOUT";
	my $log1 = new RULE::LOGGING ( { 'log_root' => $ROOT.'temp' } );
	my $log2 = new RULE::LOGGING ( { 'log_id' => $log1->{'log_id'}, 'config_set' => 'config_set' } );
	ok ( $log1, 'object created' );
	ok ( -e $FILE, 'log file created' );
	$log1->print ( 'log1' );
	$log2->print ( 'log2' );
	$log1->print ( 'log1 extra' );
	$log2->print ( 'log2 extra' );
	close STDOUT;
}
open $fp, $FILE;
my @info = map { s/^[[].+[]] //; chomp; $_; } <$fp>;
close $fp;
is ( $info[0], 'log1',  "'log1' output exists" ); 
is ( $info[1], 'config_set : log2',  "'log2' output exists" ); 
is ( $info[2], 'log1 extra', "'log1 extra' output exists" ); 
is ( $info[3], 'config_set : log2 extra', "'log2 extra' output exists" ); 
unlink $FILE;
ok ( ! -e $FILE, 'log file deleted' );
