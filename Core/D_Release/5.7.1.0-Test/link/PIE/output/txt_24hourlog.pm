## return the signature error to an HL7 file

package TXT_24HOURLOG;

use strict;
use corelib;
use Outbound::PrintFormat;
use base qw(corelib PrintFormat);

sub new {
	my $class = shift;
	my $self  = {};
	bless($self, $class);

	ref $self ? $self : undef;
}

sub print_message {
	my $self    = shift;
	my $heap    = shift;
	my $patdata = shift;

	my ($buf,$outfile);
	my $systime = corelib::timestamp_no_secs();
	
	$buf = "DOS = $patdata->{'ibex'} MRN = $patdata->{'medrec'} ACCTNUM = $patdata->{'acctnum'} NAME = $patdata->{'lname'},$patdata->{'fname'} SSN = $patdata->{'ssn'}";
		
	$outfile  = $heap->{'options'}->{'sitefile'}->{'val'};
	$outfile  =~ s/\$+SITEID\$+/$heap->{'data'}->{'bilsites'}->{$patdata->{'site'}}/g;
	$outfile  =~ s/\$+LOGDATE\$+/$heap->{'data'}->{'logdate'}/g;	
	$outfile  =~ s/\$+LOGTIME\$+/$heap->{'data'}->{'logtime'}/g;		
	$outfile  =~ s/\$+SYSTIME\$+/$systime/g;
	$outfile .= '24HRLOG.txt';

	my $print_object = PrintFormat->new($heap);

	unless(ref $print_object) {
		print STDERR "[".corelib::errortime()."] Error constructor failed printformat\r\n";
		return;
	}

	my $results = $print_object->send_log($heap,$buf,$outfile);
	  
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("send the 24 hour log record - $buf") ; 	  
		$self->{trace}->{write}->((caller(0))[1..3]);				  
	}
}

1;
