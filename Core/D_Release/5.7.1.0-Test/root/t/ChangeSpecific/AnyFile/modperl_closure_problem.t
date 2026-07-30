#Because script running under ModPerl Apache::Registry get wrapped in a named sub,
#this causes all named sub routines within the script to become closures IF they
#access variables outside their scope, even my'd variables. Chapter 6 of Practical mod_perl
#explains the problem.
#This test tries to detect when this is going to happen by looking for scripts that have the strict pragma
#turned on, assuming those are meant to run under mod_perl, wrapping the script in a subroutine, making the closure
#warning fatal, then seeing if the script will compile.
#
#This test also allows the specifying of one or more scripts to check. This will help the programmer to avoid the situation
#prior to checking in the program
#
#The closure problem is NOT detectable by the programmer unless the script is wrapped in a sub routine and warnings are turned on.
#
#There are numerous solutions and workarounds to the problem. These are too off topic to discuss here.
#
#Example of problem:
#outer();
#outer();
#sub outer{
# use strict;
# use warnings FATAL => 'closure';
# my $outer_variable=100;
# inner();
# sub inner{
#   $outer_variable++;
#   print "printing outer: ",$outer_variable,"\n";
# }
#}

# Some variables in files can be ignored.  List them here.
# Keys are all lowercase and should include file name and extension.
# Values are list of scalars
my %valid = (
	'rules.pm' => ['%links'],
	'admin.pm' => ['%operation_perms', '%admin_perms', '%reports_perms'],
	'default_language.pm' => ['$hint_bits', '$perl_has_hint_hash'],
);

use Test::More 'no_plan';
use_ok('Config');
use_ok('File::Basename');
use_ok('TestMethods');
$err_file = 'modperl_closure.err';

foreach my $drive ('A' .. 'Z') {
  my $path = $drive . ':/Apache2/bin';
  if (-d $path) {
    $ENV{'PATH'} .= ';' . $path;
    last;
  }
}

$OUT_FILE = get_root_root() . "t\\modperl_closure_check";

if(@ARGV){
  @CGIs =  @ARGV;
} else {
  @CGIs = get_file_list( get_root() );
}
@CGIs = grep{ /\.(pm|mpex)$/ } @CGIs; #only check .mpex's

my $file_match = '(' . join('|', map { quotemeta $_ } keys(%valid)) . ') line \d+';
my $file_regex = qr/$file_match/i;
foreach my $acgi (@CGIs){
	next unless -e $acgi;
  ok(open(CODE_FILE,$acgi),"opened $acgi");
  while(<CODE_FILE>){
    # We will assume any CGI program that has use strict is supposed to be optionally executing under modperl
    if( !/\#/ && /use strict/) {
      push(@MODPERL_CODES,$acgi);
      last;
    }
  }
  close(CODE_FILE);
}

foreach my $acgi (@MODPERL_CODES){
	next unless -e $acgi;
  ok(open(CF,$acgi),"opened $acgi");
  local $/ = undef;
  my $code = <CF>;
  close(CF);
  ok($code,"there is code in $acgi");

  my $file = $OUT_FILE . basename($acgi);

  next if $file =~ /\s/;

  ok(open(OUTCF,'>' . $file),"write tmp file for $acgi to $file");
  print OUTCF "use warnings FATAL=>'closure';\n sub closure_check_handler {\n",$code,"}\n";   #wrap script in sub, turn on fatal warnings for closure check
  close(OUTCF);
  unlink($err_file);
  system($Config{'perlpath'} . " -cWI" . get_root_root() . " $file 2>$err_file");
  my $e;
  open($e, $err_file);
  local $/ = undef;
  my @lines = grep ($_ =~ /will not stay shared/,split(/\n/,<$e>));
  foreach (@lines) {
    if (/$file_regex/) {
      my $file_matched = lc($1);
      my @skip_variables = @{$valid{$file_matched}};
      foreach my $var (@skip_variables) {
        $_ = undef if (/\Q$var/);
      }
    }
  }
  @lines = grep { defined } @lines;
  if(!is(@lines, 0,"$acgi passed modperl closure check")) {
    diag($acgi . vss_last_modified($acgi, 1) . ' failed modperl closure check');
    diag(join("\n", @lines));
  }
  close($e);
  unlink($file);
}
unlink($err_file);
