##  DESCRIPTION
##    This module implements 3DES encryption in ECB mode. The code is based on
##    Eric Young's implementation of DES in pure perl. It's quite slow because
##    of the way Perl handles bit operations and is not recommended for use
##    with large texts.
##
##    AUTHOR
##     Vipul Ved Prakash, mail@vipul.net
##     Eric Young, eay@psych.psy.uq.oz.au
##
##     Patches:
##     Jonathan Mayer <jmayer@cobaltnet.com>
##------------------------------------------##
##  
##    cvperlmods_cryptTripleDES.t test 
##        Written by: Brad Harum
##
## message is 'message'
## encryption key is 'secret'
##
##
## This will encrypt message using Crypt::TripleDES and 
## then display the encrypted message.  It will then 
## de-crypt the message and display after de-cryption
##
##

use Test::Simple tests => 6;
use Crypt::TripleDES;
$des = new Crypt::TripleDES;

$plaintext = 'message';
$passphrase = 'secret';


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

ok(-e "$pre\\lib\\crypt\\tripledes.pm","TripleDES.pm in path=$titlepath\\lib\\crypt");
ok(new Crypt::TripleDES,'Crypt::TripleDes -> NEW()');
ok($des->encrypt3($plaintext,$passphrase),'Crypt::TripleDes -> Encrypt key=secret');
$cyphertext = $des->encrypt3( $plaintext, $passphrase );
ok($cyphertext !~ /message/i,"Crypt::TripleDes Encrypted Message = $cyphertext");
ok($des->decrypt3($cyphertext,$passphrase),'Crypt::TripleDes -> DEcrypt');
$plaintext = $des->decrypt3 ($cyphertext,$passphrase);
ok($plaintext =~ /message/i,"Crypt::TripleDes DE-crypted Message = $plaintext");
