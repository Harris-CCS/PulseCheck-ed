##
## Convert::ASN1 - ASN.1 Encode/Decode library -- CPAN
## AUTHOR
## Graham Barr <gbarr@pobox.com>, Report bugs via
## <bug-Convert-ASN1@rt.cpan.org>
##
## COPYRIGHT
##    Copyright (c) 2000-2002 Graham Barr <gbarr@pobox.com>. All rights
##    reserved. This program is free software; you can redistribute it and/or
##    modify it under the same terms as Perl itself.
##-------------------------------------------------------------## 
## cvperlmods_ASN1.t testing program
##	written by: Brad Harum
##
## Tests following modules:
##    
##  Convert::ASN1;
##  Convert::ASN1::DEBUG;
##  Convert::ASN1::IO;
##


use Test::Simple tests => 10;
use Convert::ASN1;

use Convert::ASN1::DEBUG;
use Convert::ASN1::IO;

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
## Convert::ASN1 exists test ##
ok(-e "$pre\\lib\\convert\\asn1.pm","ASN1.pm in path=$titlepath\\lib\\convert");
## Convert::ASN1::DEBUG exists test ##
ok(-e "$pre\\lib\\convert\\asn1\\debug.pm","DEBUG.pm in path=$titlepath\\lib\\convert\\asn1");
## Convert::ASN1::IO exists test ##
ok(-e "$pre\\lib\\convert\\asn1\\io.pm","IO.pm in path=$titlepath\\lib\\convert\\asn1");

## Convert::ASN1 Version test ##
ok($Convert::ASN1::VERSION == 0.26,'ASN1 VERSION 0.26');

## Convert::ASN1 ASN1->NEW() ##
ok($asn = Convert::ASN1->new,'ASN1 -> New()');

## Convert::ASN1 ASN1->prepare() ##
ok($asn->prepare(q<[APPLICATION 7] SEQUENCE {int INTEGER,str OCTET STRING}>),'ASN1 -> parse.pm');

## Convert::ASN1 ASN1->encode() encoded value='string' ##
ok($pdu = $asn->encode( int => 7, str => "string"),'ASN1 -> _encode.pm');
my $tmp = $pdu;
$tmp =~ s/string//ig;
ok($pdu ne 'string',"ASN1 -> encoded value $pdu");

$out = $asn->decode($pdu);

## Convert::ASN1 ASN1->decode() ##
ok($out->{int} == 7 && $out->{str} eq 'string','ASN1 -> _decode.pm');

## ASN1->decode() decoded value=string ##
ok($out->{str} eq 'string',"ASN1 -> decoded value $pdu decoded to-> $out->{str}");

