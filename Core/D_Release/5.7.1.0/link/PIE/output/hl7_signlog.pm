## return the signature error to an HL7 file
##
##
package hl7_signlog;

use strict;
use TPED::DB;
use outbound::PrintFormat;
use base qw(PrintFormat);

sub new {
	my $class = shift;
	my $heap  = shift;
	my $self = {};
	bless($self, $class);

	(ref $self && $self->_init($heap)) ? $self : undef;
}

sub _init {
	my $self = shift;
	my $heap = shift;

	$self->{'db'} = (defined $heap->{dbh} ? $heap->{'dbh'} : TPED::DB->new());

	## Assign hash refs to object
	##
	for my $key (qw(data msgtrace options mshsite siteconf queuelist)) {
		$self->{$key} = $heap->{$key};
	}

	return 1;
}

sub print_message {
	my $self = shift;
	my $heap = shift;
	my $now  = localtime();
	my $print_object = PrintFormat->new($heap);

	unless(ref($print_object)) {
		print STDERR "[$now] Error hl7_signlog.pm object failed printformat\r\n";
		return;
	}

	$self->{'trace'} = $heap->{'msgtrace'};	
	my $outfile = $heap->{'data'}->{'temp'}->{'outfile'}. 'MSG.HL7';

	$self->{trace}->{add}->("Build signature record") if ($self->{trace}->{trace_on});
	
	## make sure rule segment exists
	##
	my $buf       = $print_object->process_sign_log($heap);
	my $headerbuf = $print_object->build_header($heap,'chg');
	my $buffer    = $headerbuf.$buf;

	$print_object->send_log($heap,$buffer,$outfile);
 
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("send the signature record - $buf");  
		$self->{trace}->{write}->((caller(0))[1..3]);	
	}
}

1;

