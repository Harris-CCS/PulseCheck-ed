##  NAME
##  XML::XPath::Boolean - Boolean true/false values
##
##  DESCRIPTION
##  XML::XPath::Boolean objects implement simple boolean true/false objects.
##
##       XML::XPath::Boolean->True
##       Creates a new Boolean object with a true value.
##
##       XML::XPath::Boolean->False
##       Creates a new Boolean object with a false value.
##
##  cvperlmods_boolean.t Test program
##       Written by: Brad Harum
##
##----------------------------------##
##
## Tests the following modules:
##
##	use XML::XPath::Boolean;
##
##
##
##


use Test::Simple tests => 3;
use XML::XPath::Boolean;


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
## XML::XPath::Boolean exists test ##
ok(-e "$pre\\lib\\xml\\xpath\\boolean.pm","Boolean.pm in path=$titlepath\\lib\\xml\\xpath\\boolean");

## XML::XPath::Boolean->True Test
ok(XML::XPath::Boolean->True,'XML::XPath::Boolean->True()');
## XML::XPath::Boolean->False Test
ok(! XML::XPath::Boolean->False,'XML::XPath::Boolean->False()');
