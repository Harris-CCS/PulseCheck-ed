#!perl

use strict; 
use warnings;
use Test::More tests => 5;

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
can_ok($self,'get_image_data');

$self->{'options'}->{'imageinfo'}->{'val'} = 'INSC:DL';
$self->{trace}->{trace_on} = 0;

my @images = ('INSC','DL');  
my %validimgs = (
                   'INSC' => 'Y',
                   'DL'   => 'Y'
                 );
                 
# process the module
$self->get_image_data();

# Check the results
my $imgs = \@images;
my $results =	\@{$self->{'data'}->{'imgs'}};  

my $validimages = \%validimgs;
my $validresults = \%{$self->{'data'}->{'validimg'}};

is_deeply($results,$imgs,'verify returned imgs');
is_deeply($validresults,$validimages,'verify returned valid images');
