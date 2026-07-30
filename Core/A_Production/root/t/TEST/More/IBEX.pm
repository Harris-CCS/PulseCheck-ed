#This package extends the Test::More package and provides methods for testing the PulseCheck application
#Contrary to Test::More, this package is object oriented because of the numerous setup data (login and password)
#that is needed to accurately test PulseCheck.
#
#This module should be able to be a drop-in replacement for Test::More and Test::Simple
#
#A bit of current working directory swapping occurs in generate_baseline_cgi() in order to execute
#the cgi program accurately. It should set it back to normal though once complete.

package Test::More::IBEX;
use constant MY_TEMP => '_test_more_IBEX.tmp';
use constant PC_USER => 1;
use Test::More;
use Win32::ODBC;
use base ('Test::More');

use Cwd ('chdir','realpath','getcwd');

#store current working directory for later switch back
my $pwd = getcwd();
push(@INC, '..');		#need to reference $ROOT/root

my $Test = Test::More->builder;
our $DEBUG=0;
1;
#constructor - because be we have to store instance data
#TODO: not yet implemented ->
#0: alternate user id to use (optional). Pass a negative number if you don't want to login
#
# Example:
# my $CGI_TESTING = Test::More::IBEX->new();
# my $CGI_TESTING = Test::More::IBEX->new(132);
# my $CGI_TESTING = Test::More::IBEX->new(132); #not log into PulseCheck
sub new{
	my $class = shift;
	my $user = int(shift) || PC_USER;
	if($_[0]){ $DEBUG = 1; }
	require 'lib40.pm';
	$SIG{__DIE__} = undef;		#lib40 has an unconditional die handler... we don't want to use it

	$Test::More::IBEX::DB = IBEX::DB::opendb();		#package global because lib40 needs it that way
	if(! $DB){ die(Win32::ODBC::Error()); }

	my %self = {};
	if($user > 0){
		my ($cookie,$junk) = IBEX::AUTH::setcookie('u',$user,'Y');
		if(! $cookie){ $Test->fail('Can not substantiate PulseCheck authentication. Cookie is blank.'); }
		%self = ('cookie'=>$cookie);
		$ENV{'HTTP_COOKIE'} = $cookie;
	}
	bless(\%self,$class);
}


# Example:
#
# $CGI_TESTING->cgi_ok( $CGI_TESTING->generate_baseline_cgi('ibex00.ibx'), 'ibex00.ibx' );
#
#test the output of a CGI program to what is expected as compared to the output of generate_baseline_cgi()
#0: expected output ( as returned from the generate_baseline_cgi() )
#1: cgi program
#2: cgi program query string
#3: optional test description
sub cgi_ok{
	my ($self,$expected,$program,$query_string, $test_description) = @_;
	my $got = $self->generate_baseline_cgi($program,$query_string);
	my @expected = _make_samples( $expected );
	my @got = _make_samples( $got );
	my @diag;
	foreach my $aexpect (@expected){
		if(! grep{ $aexpect eq $_ } @got){
			push(@diag, 'Expected sample not found: ' . $aexpect); 
		}
	}
	foreach my $agot (@got){
		if(! grep{ $agot eq $_  } @expected){ push(@diag,'Extra samples found: ' . $agot); }
	}
	my $desc = $test_description || "cgi_ok $program" . ($query_string ? '?' : '' ) . $query_string;
	my $ok = $Test->ok(! @diag , $desc);
	if(! $ok){ $Test->diag( join(';',@diag) ); }
	$ok;
}

#Executes a CGI program and collects sample data to be used both when creating baseline data and when comparing
#current sample data to a previously stored baseline
#It pulls a few tricks to execute the cgi program from the command line
#it only handles GET requests for now.
#
#The CGI program must use HTML::Template for it's GUI output
#0: cgi program
#1: cgi program query string
sub generate_baseline_cgi{
	_are_we_in_right_location();		#switch to $ROOT/root in order to execute CGI
	my $self = shift;

	$self->{'cgi_output'} = '';

	my ($program,$query_string) = @_;

	my $program_code;
	{
		my $prog_fh;
		open($prog_fh,$program) or die($program. ' ' .$!);
		local $/ = undef;
		$program_code = <$prog_fh>;
		close($prog_fh);
	}

	my $cookie = $self->{'cookie'};
	$program_code = 'use lib "./t"; use Test::HTML::Dumper_formatter; close(STDIN); $ENV{"REQUEST_METHOD"}="GET"; $ENV{"QUERY_STRING"} = "'.$query_string.'"; $ENV{HTTP_COOKIE}="'.$cookie.'"; ' . $program_code . "\n";

	my $temp_file = $self->{'temp_file'} = '_' . time() . MY_TEMP;
	unlink($temp_file);

	my $tmp_cgi_fh;
	open($tmp_cgi_fh, '>' . $temp_file) or die('Can not open temporary cgi ' . $temp_file . ' for writing');
	print $tmp_cgi_fh $program_code;
	close($tmp_cgi_fh);

	open($tmp_cgi_fh, 'perl -I ' . $pwd . ' ' . $temp_file . ' |') or die('can not execute temporary cgi ' . $temp_file);
	my $output = <$tmp_cgi_fh>;
	$self->{'cgi_output'} = $output;
	close($tmp_cgi_fh);


	unlink($temp_file);

	if(! $output){
		die("exec of $program failed: $@ " . ($DEBUG ? $output : ''));
	} else {
		if($DEBUG){ print STDERR $output; }
		_switch_back_to_original_location();
	}
}

#the output from the CGI execution is stored
#this method can help in troubleshooting
sub get_cgi_output{
	$self->{'cgi_output'};
}

#array of sample data
sub _make_samples{
	split /\n/, $_[0];
}


#ibex tests are executed from $ROOT/root/t but the CGI programs are in $ROOT/root and expect to be executed from there.
#We need to chdir to $ROOT/root and then reset after we are done.
sub _get_pwd{
	$pwd;
}

sub _are_we_in_right_location{
	if(! chdir('..')){ return(0); }
	my $real = realpath(getcwd());
	($real =~ /ibex\/root$/ ? 1 : die("we are not executing in the proper directory"));
}
sub _switch_back_to_original_location{
	if( ! chdir(Test::More::IBEX::_get_pwd())  ){
		warn('Test::More::IBEX could not switch back to pwd');
	}
}

sub DESTROY {
	my $self = shift;
	if($Test::More::IBEX::DB){lib40_logout();}
	if(! $Test::More::IBEX::DEBUG){ unlink($self->{'temp_file'}); }
	_switch_back_to_original_location();
}