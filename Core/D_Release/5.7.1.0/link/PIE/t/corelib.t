## this module is a utility in type.  Its main purpose 
## was for small methods to be created that could be 
## used by all TPED classes.  the time functionality is
## mostly from the IBEX::Time class with a few addtions
##
use strict;
use POESIM;
use TPED::DB;
use File::Path;
use Test::More 'no_plan';
use Win32::File qw/GetAttributes SetAttributes/;

my $kernel = POESIM->new();
my $module = 'corelib';
my $dbh    = TPED::DB->new();

my $root = $dbh->exec_sql("select root from org where site = '1'")->[0]->{'root'};

use_ok($module) or exit;
my $obj = $module->new();
isa_ok($obj,$module);
isa_ok($dbh,'TPED::DB');

my @diff_minutes_tests = (
  [ '20050613121535', '20050613121435', 1       ],
  [ '20050613121535', '20050613111435', 61      ],
  [ '20050614121535', '20050613121535', 1440    ],
  [ '20050613121535', '20050613121535', 0       ],
  [ '20100613121535', '20050613121535', 2629440 ],
);
run_diff_tests(\@diff_minutes_tests, \&corelib::diff_minutes);

ok(corelib::_diff('M',20100613121535,20050613121535) == 2629440,"_diff() direct test");
ok(length($obj->timestamp()) == 14,"timestamp 14 digit datestring");
ok(length($obj->timestamp_no_secs()) == 12,"timestamp no seconds 12 digit datestring");
ok(corelib::subtract_minutes('10','20100701101000') =~ /000$/,"subtract 10 minutes");
ok(corelib::subtract_days('10','20100730101000')    =~ /0720/,"subtract 10 days");
ok(corelib::_add_time('M', '-'.10,20100701101000) =~ /000$/,"_add_time() subtract 10 minutes");
ok(length($obj->_time()) == 14,"_time() 14 digit datestring");

my $should_pass = corelib::timestamp_no_secs() =~ /0229\d{4}$/ ? 0 : 1;
my $YY = (localtime)[5]+1900;
my @is_sane_date_tests = (
  [corelib::timestamp_no_secs(), 1],
  [corelib::timestamp_no_secs()+3000000000, $should_pass],
  [corelib::timestamp_no_secs()+3100000000, 0],
  [$YY.'0000', 0],
  [$YY.'0001', 0],
  [$YY.'0100', 0],
  [$YY.'0101', 1],
  ['17990101', 0], # before 1800 is out of range
  ['18000101', 1], # in range starts in 1800
  [($YY+30).'0101', 1], # year is OK up 30 years in the future
  [($YY+31).'0101', 0], # Arbitrary out of range is at 31+ years in the future
);
run_generic_tests(\@is_sane_date_tests, \&corelib::is_sane_date, 'is_sane_date');

ok(corelib::is_leap_year(2000),"year 2000 is a leapyear");  
ok(! corelib::is_leap_year(2001),"year 2001 is NOT a leapyear");  

my @date = corelib::parse_time_info(20100101010101);
ok(scalar(@date) == 6,"parse_time_info() array returned");
ok($date[0] == 2010,"parse_time_info() year returned");
ok($date[1] == 01,"parse_time_info() month returned");
ok($date[2] == 01,"parse_time_info() day returned");
ok($date[3] == 01,"parse_time_info() hour returned");
ok($date[4] == 01,"parse_time_info() minute returned");
ok($date[5] == 01,"parse_time_info() second returned");
ok(corelib::hour_min_secs() =~ /\d{2}\:\d{2}\:\d{2}/,"hour_mins_secs() format dd:dd:dd");
ok(corelib::date2str(20100723010101) =~ /Fri Jul 23\, 2010 01\:01/,"date2str() format");

$obj->{'db'} = $dbh;
ok($obj->exec_sql("SELECT root FROM org WHERE site = '1'")->[0]->{'root'},"exec_sql() forwarding call");
ok(! $obj->exec_sql("SELECT root FROM org WHERE site = '1'",'abcdefg')->[0]->{'root'},"exec_sql() forwarding call successful failure bad DSN");

my $testpath = "c:/a/directory/\path";
my $testunc  = '\\ross-dev\\d$/\ibex/\hello';
ok(corelib::format_path($testpath) =~ /c\:\\\\a\\\\directory\\\\path/,"letter path formatted");
ok(corelib::format_path($testunc)  =~ /^\\\\ross-dev/,"unc path formatted");
ok(corelib::errortime(),"valid error time format");
ok(corelib::errortime() =~ /^.*\d{1,2}\s\d{1,2}\:\d{1,2}\:\d{1,2}\s\d{4}/,"errortime() format");

my $testfile = "$root\\corelibtest.txt";
open(FO,">$testfile");
print FO "Used for corelib.pm .t test\n";
close FO;
ok(-e "$testfile","test file created");
ok(SetAttributes("$testfile",2),"attributes set to read only");
ok(corelib::remove_attributes($testfile),"remove_attributes()");
corelib::remove_file($testfile);
ok(! -e "$testfile","remove_file() test file $testfile deleted");

my $td = "$root\\corelibtest";
ok(mkpath("$td"),"corelibtest directory created") unless (-d "$td");

for my $file (qw(testfile1 testfile2 testfile3)) {
	my $testfile = "$td\\$file.txt";
	open(FO,">$testfile");
	print FO "Used for corelib.pm .t test\n";
	close FO;
}

my @args;
$args[10] = $td;
corelib::remove_files(@args);
ok( ! -e "$td\\testfile1.txt" && ! -e "$td\\testfile2.txt" && ! -e "$td\\testfile3.txt","remove_files() from $td");
ok( rmdir("$td"),"Directory deleted $td $!");

can_ok($obj, 'new');
can_ok($obj, 'timestamp');
can_ok($obj, 'timestamp_no_secs');
can_ok($obj, 'subtract_minutes');
can_ok($obj, 'subtract_days');
can_ok($obj, '_add_time');
can_ok($obj, '_time');
can_ok($obj, 'is_sane_date');
can_ok($obj, 'diff_minutes');
can_ok($obj, '_diff');
can_ok($obj, 'is_leap_year');
can_ok($obj, 'parse_time_info');
can_ok($obj, 'remove_attributes');
can_ok($obj, 'remove_file');
can_ok($obj, 'hour_min_secs');
can_ok($obj, 'errortime');
can_ok($obj, 'format_path');
can_ok($obj, 'date2str');
can_ok($obj, 'remove_files');

sub run_diff_tests {
	my @ary      = @{$_[0]};
	my $func_ref = $_[1];

	for my $case (@ary) {
		my $ret = $func_ref->($case->[0],$case->[1]);
		is($ret, $case->[2], "Timestamp difference => $ret");
	}
}

sub run_generic_tests {
  my @ary = @{$_[0]};
  my $func_ref = $_[1];
  my $name = $_[2] || "function";
  for my $case (@ary) {
    my @ret = ($func_ref->($case->[0]));
    if (@ret > 1 && ref $case->[1] eq ref []) {
      my $i = 0;
      foreach(@ret) {
        is($_, $case->[1]->[$i], "Expected & actual $name return values match for result number " . ($i + 1));
        $i++;
      }
    } else {
      is($ret[0], $case->[1], "Expected & actual $name return values match");
    }
  }
}
