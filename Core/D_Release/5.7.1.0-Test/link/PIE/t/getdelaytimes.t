#!perl

use strict; 
use warnings;
use Test::More tests => 35;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";			
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot;

require_ok('libcore02.pm');

my $self = PIE::OUTBOUND->new();
isa_ok($self,'PIE::OUTBOUND');

can_ok($self,'get_delaytimes');

$self->{trace}->{trace_on} = 0;
#  Need several tests:  (Valid values 0,1,2,...,29,30 or 2-4-10)
#    a) OPTION delaydays = 0 to 30
#    b) OPTION delaydays = 2-4-10

my @delay;
my $value;
for (0..30) {
  $self->{'options'}->{'delaydays'}->{'val'} = $_;
  @delay = ();
  $value = $_ * 1440;
  push (@delay,$value);
  my $delay =\@delay;
  $self->{data}->{delaymins} = $self->get_delaytimes();
  my $results = $self->{data}->{delaymins};
  is_deeply($results,$delay,"verify delaydays - $_ = $value");
}

$self->{'options'}->{'delaydays'}->{'val'} = '2-4-10';
my @delay4 = ('2880','5760','14400');  
my $delay4 = \@delay4;
$self->{data}->{delaymins} = $self->get_delaytimes();
my $result4 = $self->{data}->{delaymins};
is_deeply($result4,$delay4,'verify delaydays - 2-4-10');
