##  DESCRIPTION
##     Crypt::OpenSSL::DSA implements the DSA (Digital Signature Algorithm)
##     signature verification system.
## 
##     It is a thin XS wrapper to the DSA functions contained in the OpenSSL
##     crypto library, located at http://www.openssl.org
##  AUTHOR
##    T.J. Mather, <tjmather@maxmind.com> 
##
## Crypt::OpenSSL::DSA - Digital Signature Algorithm using OpenSSL CPAN
##----------------------------------##
##
##  cvperlmods_cryptOpensslDsa.t Test program 
##
##          Written by: Brad Harum
##
##
##
use Test::Simple tests => 3;
use Crypt::OpenSSL::DSA;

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
## Crypt::OpenSSL::DSA exists test ##
ok(-e "$pre\\lib\\crypt\\openssl\\dsa.pm","DSA.pm in path=$titlepath\\lib\\crypt\\openssl");

## Crypt::OpenSSL::DSA->generate parameters 
ok(Crypt::OpenSSL::DSA->generate_parameters( 512 ),'Crypt::OpenSSL::DSA->generate_parameters');

## Crypt::OpenSSL::DSA Version 
ok($Crypt::OpenSSL::DSA::VERSION == 0.14,'Crypt::OpenSSL::DSA Version = 0.14');
