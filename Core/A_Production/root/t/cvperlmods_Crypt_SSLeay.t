##
##
## DESCRIPTION
##     This perl module provides support for the https protocol under LWP, so
##     that a LWP::UserAgent can make https GET & HEAD & POST requests. Please
##     see perldoc LWP for more information on POST requests.
## 
##     The Crypt::SSLeay package contains Net::SSL, which is automatically
##     loaded by LWP::Protocol::https on https requests, and provides the
##     necessary SSL glue for that module to work via these deprecated modules:
## 
##        Crypt::SSLeay::CTX
##        Crypt::SSLeay::Conn
##        Crypt::SSLeay::X509
## 
##     Work on Crypt::SSLeay has been continued only to provide https support
##     for the LWP - libwww perl libraries. If you want access to the OpenSSL
##     API via perl, check out Sampo's Net::SSLeay.
## 
## 
## Crypt::SSLeay Module Test Program
##
##  Written by: Brad Harum
##
##
use Test::Simple tests => 7;
use Crypt::SSLeay::Conn;
use Crypt::SSLeay::X509;
use Crypt::SSLeay::CTX;
use Crypt::SSLeay::Err;
use Crypt::SSLeay::MainContext;
use Crypt::SSLeay;


## Crypt::SSLeay::Conn USE test only
## Crypt::SSLeay::X509 USE test only
## Crypt::SSLeay::CTX USE test only
## Crypt::SSLeay::Err USE test only
## Crypt::SSLeay::MainContext USE test only

$ENV{'path'} = $ENV{'path'} || $ENV{'PATH'};
my $pre = '';
my @paths = split(/\;/,$ENV{'path'});
foreach my $p (@paths) {
	if ($p =~ /^([a-z]\:\\perl)/i) {
		$pre = $p;
		die "cant find perl path" if (! -e "$pre\\perl.exe");
		$pre =~ s/bin/site/;
		$pre =~ s/\\/\\\\/g;
		$pre =~ s/\\\\$//;
		last;
	}
}

my $titlepath = $pre;
$titlepath =~ s/\\\\/\\/g;
## Crypt::SSLeay exists test ##
ok(-e "$pre\\lib\\crypt\\ssleay.pm","SSLeay.pm in path=$titlepath\\lib\\crypt");

## Crypt::SSLeay exists test ##
ok(-e "$pre\\lib\\crypt\\ssleay\\conn.pm","CONN.pm in path=$titlepath\\lib\\crypt");

## Crypt::SSLeay exists test ##
ok(-e "$pre\\lib\\crypt\\ssleay\\X509.pm","X509.pm in path=$titlepath\\lib\\crypt");

## Crypt::SSLeay exists test ##
ok(-e "$pre\\lib\\crypt\\ssleay\\ctx.pm","CTX.pm in path=$titlepath\\lib\\crypt");

## Crypt::SSLeay exists test ##
ok(-e "$pre\\lib\\crypt\\ssleay\\err.pm","err.pm in path=$titlepath\\lib\\crypt");

## Crypt::SSLeay exists test ##
ok(-e "$pre\\lib\\crypt\\ssleay\\MainContext.pm","MainContext.pm in path=$titlepath\\lib\\crypt");

## Crypt::SSLeay Version test
ok($Crypt::SSLeay::VERSION == 0.60,'Crypt::SSLeay $VERSION = 0.60');

