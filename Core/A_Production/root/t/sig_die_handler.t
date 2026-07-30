# Tests $SIG{__DIE__} handler installed in IBEX::die_handler is functioning
# appropriately under CGI and modperl

use Test::More tests => 13;
use lib('..');
use_ok('IBEX::DB');
use_ok('IBEX::die_handler');

use constant {
  fatal_log => 'fatal.log',
  temp_modperl_program => 'sig_die_handler_modperl_program.mpex',
  temp_fatal_log => '../fatal.log.sig_die_handler_test_replace',
};

unlink(fatal_log);

sub read_file {
	my $search = shift;
	my $file = shift || fatal_log;
	my $f;
	ok(open($f, $file),"open fatal.log that should be there looking for: $search");
	local $/ = undef;
	my $data = <$f>;
	close($f);
	unlink($file);
	my $ret = $data =~ /$search/;
	if(! $data =~ /$search/){
		diag("Error not found in following fatal.log: $data");
	}
	$ret;
}

eval{ die('block eval');};
ok(! -e fatal_log, "die() in block eval is OK");
unlink(fatal_log);

eval('die("string eval");');
ok(! -e fatal_log, "die() in string eval is OK");
unlink(fatal_log);

eval{	routine(); sub routine{	die('sub block eval');}};
ok(! -e fatal_log, "die() in sub block eval is OK");
unlink(fatal_log);

$ENV{'MOD_PERL'} = 1;

eval{ die('block eval');};
ok(! -e fatal_log, "MOD_PERL die() in block eval is OK");
unlink(fatal_log);

eval('die("string eval");');
ok(! -e fatal_log, "MOD_PERL die() in string eval is OK");
unlink(fatal_log);

eval{	routine(); sub routine{	die('sub block eval');}};
ok(! -e fatal_log, "MOD_PERL die() in sub block eval is OK");
unlink(fatal_log);

my $fatal_file = '../fatal.log';
ok(! -e temp_fatal_log, temp_fatal_log . " doesn't already exist");
rename($fatal_file, temp_fatal_log);		#get the real fatal.log out of the way
open my $temp_modperl_web, '>../' . temp_modperl_program;

print $temp_modperl_web "use IBEX::AUTH;\nIBEX::AUTH::_reset_globals();\ndie('sub block eval under ModPerl');";
close($temp_modperl_web);
use LWP::UserAgent;
my $web = LWP::UserAgent->new();
$web->timeout(15);
my $resp = $web->get('http://localhost/' . temp_modperl_program);
if(! ok($resp->is_success, "launching temp web program succeed")){
	diag("Bad response from server: " . $resp->content() . ' ' . $resp->as_string());
}
unlink('../' . temp_modperl_program);
ok(-e $fatal_file, "MOD_PERL die() in sub under ModPerl routine should trigger die()");
ok(read_file('sub block eval under ModPerl','../fatal.log'),"fatal.log contains proper error");
rename(temp_fatal_log, $fatal_file);	#restore the real fatal.log
