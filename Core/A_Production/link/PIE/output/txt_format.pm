package txt_format;

use strict;
use POE;
use corelib;
use TPED::DB;
use outbound::PrintFormat;
use base qw(PrintFormat);

sub new {
	my $class = shift;
	my $heap  = shift;
	my $self = {};
	bless($self,$class);

	(ref $self && $self->_init($heap)) ? $self : undef;
}

sub _init {
	my $self = shift;
	my $heap = shift;

	$self->{'db'} = (defined $heap->{dbh} ? $heap->{'dbh'} : TPED::DB->new());

	## Initialize object
	##
	for my $key qw(data msgtrace logger options mshsite siteconf queuelist) {
		$self->{$key} = $heap->{$key};
	}
	
	return 1;
}

sub process_message {
	my $self = shift;
	my $heap = shift;
	my $ibex = shift;
	my $now  = localtime();

	my %results;
	my $outfile = $heap->{queuelist}->{queue}.$IBEX::DIR.$ibex;
	my $patdata = $heap->{'data'}->{'temp'}->{'results'}->{$ibex};

	## hl7_signlog
	##
	if ( $self->{'options'}->{'requireanysig'}->{'val'} eq 'Y' && 
	     $self->{'options'}->{'outfmt'}->{'val'} ne 'text') {
		eval{
			require "$heap->{'paths'}->{'output'}\\hl7_signlog.pm";
		};

		if ($@) {
			print STDERR "[$now] Error require failed for hl7_signlog.pm\r\n";
			$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
			return 0;
		}

		my $signlog_handle = hl7_signlog->new($heap);
		$signlog_handle->print_message($heap);
		$heap->{logger}->add_info($self->{message_id},'PE_65');
	}

	if (exists $heap->{'data'}->{'temp'}->{'patdocs'} &&
	    $heap->{'data'}->{'temp'}->{'patdocs'}) {
		$self->print_patdocs($heap);		    	
	}

	if($self->{options}->{'charts'}->{'val'} eq 'Y'){ 
		$results{'chart'} = $self->process_chart($heap);			
	}
	
	## getimages will create a ps file from scanned images 
	##
	if ($self->{options}->{'sndimg'}->{'val'} eq 'Y'){ 
		if ($self->{options}->{'imageformat'}->{'val'} eq 'PDF' || 
		    $self->{options}->{'imageformat'}->{'val'} eq 'PS' || 
		    $self->{options}->{'imageformat'}->{'val'} eq 'JPG' ) {
			$self->process_images($heap->{paths}->{root}); 
		}	
	}

	$self->{'data'}->{'temp'}->{'uniqueibex'}->{$ibex} = $results{$self->{options}->{'unqueuetype'}->{'val'}};

	if ($self->{trace}->{trace_on}) {	
		$self->{trace}->{add}->("SEND IBEX NUMBER: $ibex");
	}
		
	if ($self->{options}->{'protocol'}->{'val'} ne 'SOCKET' &&
	    $self->{options}->{'sentlog'}->{'val'} eq 'Y') {
		$self->build_logs('SENTLOG.txt');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("build sentlog");
		}
	}
    
	my %other_data = (
		'message_type'    => $self->{'data'}->{'fields'}->{'message'}->{'type'},
		'message_event'   => $self->{'data'}->{'fields'}->{'message'}->{'event'},
	);

	$heap->{logger}->update_hl7($heap->{message_id}, $heap->{'path'}, \%other_data );
	     	     	    
	## need to unlink always -- need to send file to sourcequeue first.
	## unqueue the patient if interface runs in real time #######
	##
	if (-e $outfile) {
		corelib::remove_file($outfile); 
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	return (-e $outfile ? 0 : 1);
}

1;
