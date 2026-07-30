####################################################################
#                                                                  #
#                            lib25.t                               #
#                                                                  #
#   This program uses the Test::More module to test the            #
#   functionality of lib25, which is used for proxy reporting.     #
#                                                                  #
#   Program flow:                                                  #
#     1. Test lib25's hex encoding subroutine                      #
#     2. Get local IP address                                      #
#     3. Attempt to connect to non-existent DB                     #
#     4. Connect to ibex DB                                        #
#     5. Attempt to connect to bad IP address                      #
#     6. Test proxy reporting                                      #
#                                                                  #
#   R. Rarey  07/31/2007                                           #
#                                                                  #
####################################################################


use strict;
use Test::More 'no_plan';
use TestMethods;
use_ok('IBEX::DB');
require_ok('lib25.ibx');

my $SITE = 255;

# Hex encoding tests and expected results
my @tests = (['abcdefg',          '61626364656667'],
             ['a b c d ',         '6120622063206420'],
             ['a!b',              '612162'],
             ['a~`$^#^&*() -_+=', '617e60245e235e262a2829202d5f2b3d'],
             ['A&B=C&D||FG',      '4126423d4326447c7c4647'],
             ['\/\??<>.[]}{=_',   '5c2f5c3f3f3c3e2e5b5d7d7b3d5f'],
             ["\n\n\tA\nUI",      '0a0a09410a5549'],
             ['$&KAB*$AO-=_',     '24264b41422a24414f2d3d5f'],
             ['A   B  $&*;\'""\|','4120202042202024262a3b2722225c7c'],
             ['<>?,./',           '3c3e3f2c2e2f']
            );

foreach my $test (@tests) {
  is(hex_encode($test->[0]), $test->[1], "Expected and actual hex_encode results match");
}

our $PROXYERROR;
$ENV{'HTTP_REFERER'} = "http://localhost/t";

chomp(my $out = `ipconfig`);
$out =~ /IP(?:v4)? Address(?:\. )+: (.+)$/m;
my $IP = $1;
$IP =~ s/[^\w.]//g;
$IP = '192.168.224.7' if ($IP eq '192.168.224.9' || $IP eq '192.168.224.76');

altrepdb('databasethatodesnotexist');
ok($PROXYERROR eq 'Failed to connect to DSN databasethatodesnotexist. Running locally.',
   "Failed to connect to non-existant database");

altrepdb('ibex');
ok($PROXYERROR eq "<!-- altrepdb -->\n", "Connected to ibex database");

my $outd;
lib25_http('.','GET','ibex3g.ibx?',undef,\$outd);
ok($PROXYERROR =~ /Connect fail to:.+<BR>$/, "Could not connect to bad IP address");

my $DB = IBEX::DB->create();
my $num = $DB->select_row("SELECT TOP 1 num FROM drs WHERE site=$SITE AND status='A' AND num NOT IN (SELECT usr FROM ath)")->{'num'};
unless($num) {
  $num = $DB->select_row("SELECT TOP 1 num FROM drs WHERE site=$SITE AND status='A'")->{'num'};
  unless($num) {
    diag("Could not find a login user.  Quitting");
    exit;
  }
}
$ENV{'HTTP_COOKIE'} = IBEX::AUTH::setcookie('u',$num,'Y');
my $in = 'foo';
lib25_http($IP,'GET','ibex3g.ibx?m=a&proxy=1',\$in,\$outd,'Cookie: '.$ENV{'HTTP_COOKIE'}."\n");
if ($outd =~ /ibex00/m) {
  diag("Proxy reporting failed due to cookie issues");
  diag("IP: $IP");
  diag("Cookie: $ENV{'HTTP_COOKIE'}");
} else {
  unless(like($outd, qr/Proxy Bookmark/m, "Proxy connection and reporting appears to work properly")) {
    diag("IP: $IP");
    diag("Cookie: $ENV{'HTTP_COOKIE'}");
  }
}

my $athkey = (IBEX::AUTH::cookietype())[1];
$DB->execute("DELETE FROM ath WHERE usr='$num' AND athkey='$athkey'");