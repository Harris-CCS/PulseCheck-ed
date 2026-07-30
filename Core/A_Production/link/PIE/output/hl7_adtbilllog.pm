## return the signature error to an HL7 file

package hl7_adtbilllog;

use strict;
use CGI;
use corelib;
use TPED::DB;
use outbound::PrintFormat;
use base qw(PrintFormat);

sub new {
	my $class = shift;
	my $self  = {};
	bless($self, $class);

	(ref $self) ? $self : undef;
}

sub print_message {
	my $self = shift;
	my $heap = shift;
	$self->{data}    = $heap->{data};
	$self->{options} = $heap->{options};
	my $outfile;
	my $buf;

	my $now = localtime();
	my $systime = corelib::timestamp_no_secs();	
	$self->{trace}->{add}->("Build adtbilllog record") if ($self->{trace}->{trace_on});

 	foreach my $site (keys %{$self->{'data'}->{'bilsites'}}){
		foreach my $delaysec (@{$self->{'data'}->{'delaymins'}}) {
			my $logdate  = substr( IBEX::Time::subtract_minutes($delaysec), 0, 8 );		
			my $logstart = $logdate .'000000';
			my $logend   = $logdate .'999999';		
			my $outfile  = $self->{'options'}->{'sitefile'}->{'val'};
			$outfile =~ s/\$\$SITEID\$\$/$self->{'data'}->{'bilsites'}->{$site}/g;
			$outfile =~ s/\$\$LOGDATE\$\$/$logdate/g;
	    		$outfile  =~ s/\$\$LOGTIME\$\$/$heap->{'data'}->{'logtime'}/g;		
	    		$outfile  =~ s/\$\$SYSTIME\$\$/$systime/g;			
			$outfile .= 'ADT.HL7';
	
			my $results = [];

			eval {$results = $heap->{'dbh'}->exec_sql(
    				"SELECT raw_message ".
    				"FROM pie_hl7_log ".
    				"WHERE received_datetime > $logstart ".
    				"AND received_datetime < $logend ".
    				"AND site = $site ".
    				"AND message_event IN ('A04','A08')",'touchpoint');
			};
			print STDERR (caller(0))[3]." - $@\r\n" if ($@);

			my $print_obj = PrintFormat->new($heap);
			unless(ref($print_obj)) {
				print STDERR "[$now] Error hl7_adtbillog.pm constructor failed for printformat\r\n";
				return 0;
			}

			for my $row (@{$results}) {
				$buf = CGI::unescape($row->{'raw_message'});
				$print_obj->send_log($heap,$buf,$outfile); 
				$self->{trace}->{add}->("send the adtbill record - $buf") if ($self->{trace}->{trace_on});         
			}
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
	return 1;			  
}

1;
