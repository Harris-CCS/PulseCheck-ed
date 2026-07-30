## return the chart in PDF format
##
package hl7_charge;

use strict;
use TPED::DB;
use outbound::PrintFormat;
use base 'PrintFormat';

sub new {
	my $class = shift;
	my $heap  = shift;
	my $self  = {};
	bless($self, $class);

	(ref $self && $self->_init($heap)) ? $self : undef;
}

sub _init {
	my $self = shift;
	my $heap = shift;

	$self->{'db'} = (defined $heap->{dbh} ? $heap->{'dbh'} : TPED::DB->new());

	for my $key (qw(data options mshsite siteconf queuelist)) {
		$self->{$key} = $heap->{$key};
	}

	return 1;
}

sub print_message {
	my $self    = shift;
	my $heap    = shift;

	if ($self->{trace}->{trace_on})	{
		$self->{'trace'} = $heap->{'msgtrace'};
	}

	my $patdata = $self->{'data'}->{'fields'}->{'patient'};
	my $outfile = $heap->{'data'}->{'temp'}->{'outfile'}.'_CODES.HL7';

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Build charges record");
	}

	my $op_obj = PrintFormat->new($heap);
	my $buf    = $op_obj->build_header($heap,'chg');

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Build icd segments");
	}

	if($self->{'options'}->{'icd'}->{'val'} eq 'Y'   || 
	   $self->{'options'}->{'icdlist'}->{'val'} eq 'Y') {
		$buf .= $op_obj->process_icdcodes($heap,$outfile);
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Build cpt segments");
	}

	if($self->{'options'}->{'cpt'}->{'val'} eq 'Y' ) {
		$buf .= $op_obj->process_cptcodes($heap,$outfile);
	} 

	if($self->{'options'}->{'sendsvc'}->{'val'} eq 'Y' ) {
		if ($self->{trace}->{trace_on})	{
			$self->{trace}->{add}->("Building svc segments option sendsvc set to Y");
		}

		$buf .= $op_obj->process_svccodes($heap,$outfile);
	}

	if( $self->{'options'}->{'gotins'}->{'val'} eq 'Y' &&
	    ref $self->{'data'}->{'chartaddons'}->{'inssegs'} eq "ARRAY" ) {	 
		if ($self->{trace}->{trace_on})	{
			$self->{trace}->{add}->("Build ins segments");
		}

    		## insurance segments are copied INS directory -- already formatted
		##
		foreach my $seg (@{$self->{'data'}->{'chartaddons'}->{'inssegs'}}){           				  	
			$buf .= $seg;  
		}
   	  	 				     		
		if ($self->{'options'}->{'sendeachft1'}->{'val'} eq 'Y' && 
		    scalar ( @{$self->{'data'}->{'chartaddons'}->{'inssegs'}} ) ) {
			$op_obj->send_record($heap,$buf,$outfile);
			$buf = $op_obj->build_header($heap,'chg');
		}
	}

	##  ecode billing needs to print the lynxpat information 
	##  all others billing need to print the height and weight values
	##
	if (exists $heap->{'options'}->{'lynx'}) { 
		if ($heap->{'siteconf'}->{'gotecode'} ne 'N') {
			$buf .= $op_obj->process_lynxpat($heap);
		}
	} elsif($self->{'options'}->{'sendhgtwgt'}->{'val'} eq 'Y') {	
		$buf .= $op_obj->process_height_weight($heap,'group');
	}
 	
	## build return file data for updating
	##
	my $ibex = $patdata->{'ibex'};

	## set siteconfall from bil sites
	##
	foreach my $key (keys %{$self->{'data'}->{'bilsites'}}) {
		$self->{'siteconfall'}->{$key} = $heap->{'siteconfall'}->{$key};
	}

	## Multiple logger updates
	##
	$self->{'data'}->{'files'}->{$outfile}->{$ibex}->{'message_id'}->{$heap->{message_id}} = '';

	$self->{'data'}->{'files'}->{$outfile}->{$ibex}->{'losecs'}   = $self->{'data'}->{'temp'}->{'lstay'};
	$self->{'data'}->{'files'}->{$outfile}->{$ibex}->{'site'}     = $patdata->{'site'}; 
	$self->{'data'}->{'files'}->{$outfile}->{$ibex}->{'siteconf'} = $op_obj->{'siteconfall'}->{$patdata->{'site'}};     
	$self->{'data'}->{'files'}->{$outfile}->{$ibex}->{'acctnum'}  = $patdata->{'acctnum'};  

	my ($sendmsg,@text);

	## Build from svc codes
	##
	if ($self->{'data'}->{'temp'}->{'discharges'} =~ /\S/ ) {
		push(@text, "$self->{'data'}->{'temp'}->{'counts'}->{$self->{'options'}->{'chargeflag'}->{'val'}} charges [$self->{'data'}->{'temp'}->{'discharges'}]");
	}
	
	## Build from svc codes
	##
	if ($self->{'data'}->{'temp'}->{'discredits'} =~ /\S/ ) {
		push(@text, "$self->{'data'}->{'temp'}->{'counts'}->{$self->{'options'}->{'creditflag'}->{'val'}} credits [$self->{'data'}->{'temp'}->{'discredits'}]");
	}
	
	## Build from cpt codes
	##
	if ($self->{'data'}->{'temp'}->{'discpts'} =~ /\S/ ) {
		push(@text, "$self->{'data'}->{'temp'}->{'counts'}->{$self->{'options'}->{'cptflag'}->{'val'}} CPT codes [$self->{'data'}->{'temp'}->{'discpts'}]");
	}

	## Build from diagnosis codes
	##
	if (scalar @{ $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } } ) {
		
		# Create array containing list of ICD codes 		
		my @codes; 
		foreach my $code ( @{ $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } } ) {
		  push @codes, $code->{ 'code' } ? $code->{ 'code' } : '[EMPTY CODE]';	
		}
		push (@text, sprintf " %d diagnosis codes [ %s ]", scalar @codes, join(',', @codes ) );
	}

	if ( $self->{'options'}->{'gotins'}->{'val'} eq 'Y' && 
	    ref $self->{'data'}->{'chartaddons'}->{'inssegs'} eq "ARRAY" && 
	    scalar( @{$self->{'data'}->{'chartaddons'}->{'inssegs'}} )) {
		push(@text, "insurance information");
	}

	if (scalar(@text)) {
		$sendmsg = join(', ', @text);
	}	
	
	if( $self->{'options'}->{'sendeachft1'}->{'val'} ne 'Y' ) {
		if ($buf =~ /\S/) {
			$op_obj->send_record($heap,$buf,$outfile);
		}
	}   				  	
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("hl7_charge.pm send the charges record - $buf");  
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return ('Y',$sendmsg);					  
}

1;

