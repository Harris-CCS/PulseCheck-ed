use Test::More tests => 35;
use Win32::Process;
use Config;

use constant TEMP_FILE => 'low_priority_test.pl';
use constant DATA_FILE => 'low_priority_test.out';

my $program = join('', <DATA>);
my $program_test_normal_launch = $program;
ok($program_test_normal_launch =~ s/use low_priority;//, "removed 'use low_priority;' ");
write_file($program_test_normal_launch, NORMAL_PRIORITY_CLASS);
write_file($program,IDLE_PRIORITY_CLASS);
my $program_test_low_launch = $program;
ok($program_test_low_launch =~ s/use low_priority;/no low_priority;/, "replace use low_prioirity with no low_priority");
write_file($program_test_low_launch, NORMAL_PRIORITY_CLASS, IDLE_PRIORITY_CLASS);

my $program_test_web_req = $program;
$program_test_web_req = "BEGIN{ \$ENV{REQUEST_METHOD}='GET'; \$SIG{__WARN__} = sub{ \$warn = \$_[0]; }; }\n" . $program_test_web_req;
my $warn_line = write_file($program_test_web_req, IDLE_PRIORITY_CLASS);
if(! ok($warn_line =~ /\Qlow_priority.pm: Dubious use of the low_priority module in a web request. You probably do not want to be doing this because your web request would not be executing at full speed./, "web request warning OK")){
	diag($warn_line);
}

my $program_test_mod_perl = $program;
ok($program_test_mod_perl =~ s/use low_priority;/eval\(\'use low_priority\'\);/, "replaced use low_priority; with eval('use low_priority')");
$program_test_mod_perl = "BEGIN{ \$ENV{MOD_PERL}=1; }\n" . $program_test_mod_perl;
write_file($program_test_mod_perl, NORMAL_PRIORITY_CLASS);

ok(unlink(TEMP_FILE), "cleaned up temp file");

sub write_file{
my($program,$expect,$start_mode) = @_;
my $data_file = DATA_FILE;
ok($program =~ s/DATA_FILE/$data_file/, "replaced output data file in exec code $expect");
ok(open(my $outfh, '>' . TEMP_FILE), "wrote low priority test $expect");
print $outfh $program;
close($outfh);
my $p;
ok(Win32::Process::Create($p,$Config{'perlpath'}, $Config{'perl'} . ' ' . TEMP_FILE, undef, defined $start_mode ? $start_mode : NORMAL_PRIORITY_CLASS,'.'), "created process $expect");
$p->Wait(INFINITE);
ok(open(my $data, DATA_FILE), "open temp data file $expect");
my $read_data = <$data>;
chomp($read_data);
my $second_line = <$data>;
chomp($second_line);
close($data);
is($read_data,$expect, "priority matches what expected $expect");
ok(unlink(DATA_FILE), "cleaned up temp data file $expect");
$second_line;
}

__DATA__
use Win32::Process;
use lib '..';
use low_priority;

do_file();

sub do_file{
my $P;
Win32::Process::Open($P,$$,undef);
open my $fh, '>DATA_FILE';
my $pclass;
$P->GetPriorityClass($pclass);
print $fh $pclass,"\n",$warn;
close($fh);
}
