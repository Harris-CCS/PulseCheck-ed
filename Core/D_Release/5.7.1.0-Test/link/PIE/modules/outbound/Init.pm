package Init;

use strict;
use POE;
use corelib;
use TPED::DB;
use libcore02;
use base qw(PIE::OUTBOUND);
use File::Path;

## New object per session
## but only constructed once unless
## undef'd, then reconstruct
##
sub new {
	my $class  = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my $paths  = $heap->{paths};
	my $self   = {};
	bless($self,$class);

	unless(ref $self) {
		print STDERR "[".corelib::errortime()."] Error constructor failed outbound init $alias $!\r\n";
		return undef;
	}

	return $self;
}

## Init.pm is the first layer of execution 
## in the outbound layer hierarchy.  This module is for
## functions that are executed once and their results are
## stored off the heap for further layer processing
##
sub process_init {
	my $self = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));

	## Set globals off objects both 
	## for local and libcore02
	##
	$self->{'db'}          = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{'path'}        = $heap->{'path'};
	$self->{'code'}        = $heap->{'code'};
	$self->{'root'}        = $heap->{'paths'}->{'root'};
	$self->{'trace'}       = $heap->{'msgtrace'};
	$self->{'logger'}      = $heap->{'logger'};
	$self->{'options'}     = $heap->{'options'};
	$self->{'msh_site'}    = $heap->{'msh_site'};		
	$self->{'message_id'}  = $heap->{'message_id'};	
	$self->{'__PACKAGE__'} = $heap->{package};

	$heap->{'systime'}        = $self->{systime} = corelib::timestamp();
	$heap->{'sysdate'}        = $self->{sysdate} = substr( $self->{systime}, 0, 8 );
	$heap->{data}->{temp}     = {}; ## used for key/values passed through layers
	$heap->{ibex5lobjects}    = {}; ## used for caching xml objects based on site 
	$self->{data}->{logdate}  = $self->{'sysdate'};
	$heap->{standard_process} = 0;
	$heap->{data}->{temp}->{currentibex} = '';
	 
	$self->process_options($heap); ## libcore02

	if ($self->{trace}->{trace_on}) {
  		$self->{trace}->{add}->('OUTBOUND INIT begin - for '.uc($self->{code}));
		$self->{trace}->{dump_opts_fields}->();
  		$self->{trace}->{write}->((caller(0))[1..3]);   		
	}

	my @heap_keys = qw(siteconfall data);

	## Special identifier for lynx billing MSH 10
	##
	if (exists $heap->{'options'}->{'lynx'} ) {
		$heap->{'lynxcontrolid'}->{'counter'} = 1;
	}

	## Build Special hash for drug db codes
	## and hash for outbound provideandregister
	##
	if ($self->{'code'} =~ /hie/i) {
		$heap->{'noderepmap'} = {};
		for my $opt (keys %{$heap->{'options'}}) {
			if ($opt =~ /drugdbid$/i) {
				my $key = $opt;
				$key =~ s/drugdbid//i;
				$heap->{'drugdbids'}->{$heap->{'options'}->{$opt}->{'val'}} = $key;
			}
		}

		## Build noderep hash
		##
		for my $rule (@{$heap->{'noderep rules'}->{$heap->{'path'}}->{'noderep'}}) {
			$heap->{'noderepmap'}->{$rule->{'classscheme'}->{'val'}} = $rule;
		}
	}

	## function calls that are global for all code types
	##	
	if ($self->{code} =~ /(snd|bil|txt|med)/i) {
		## define code sharing for all sites
		## 
		## builds a hash of row colums->site equal to hash row ref
		## $self->{'data'}->{$item}->{$row->{'site'}}
		## not filtered by a patient 
		##
		my $list;
		if ($self->{code} =~ /med/i) {
			$list = ['frmcs']; ## formulary code share
		} else {
			$list = ['svccs', 'exitcs' ]; ## service code, exit code share
		  }
		unless($self->{code} =~ /snd/i) {
			push(@{$list},'imgtlcs','prtset');
		}

		$self->get_codesharing($list); ## libcore02
	
  		## get the doctor information  -- not read in realtime !!!
		## builds a hash of doctor information
		## built from a query of drs and org
		## not filtered by a patient 
		## $self->{'data'}->{'doctors'}
		##
		$self->get_doctorinfo(); ## libcore02
	}

	if (lc($self->{code}) eq 'bil' || lc($self->{code}) eq 'txt') {		
		## Get the delay option	only if daylog 
		## set may be more than one delay (2-4-10)
		## not filtered by a patient 
		##
		## creats an array $self->{'data'}->{'delaymins'}
		##
		$self->{data}->{delaymins} = $self->get_delaytimes(); ## libcore02

		$self->{'data'}->{'logdate'} = substr( corelib::subtract_minutes($self->{'data'}->{'delaymins'}->[0]), 0, 8 ) || $self->{'logdate'};
		$self->{'data'}->{'logtime'} = substr( corelib::subtract_minutes($self->{'data'}->{'delaymins'}->[0]), 8 ) || $self->{'logtime'};

		## find which image types can be sent
		## define the image codes and descriptions
		##
		if ($heap->{'options'}->{'sndimg'}->{'val'} eq 'Y') {

			## builds array on $self->{'data'}->{'imgs'} equal to array ref
			## from imageinfo option
			## not filtered by a patient 
			##
			$self->get_image_data($heap); ## libcore02
		
			## builds a hash based off of 'BILSITES' hash which is
			## from libcore02 set_siteconf_all 
			## creates this hash in libcore02 
			##  -- $self->{'data'}->{'imgttl'}->{$site.$name} = $row->{'id'};
			## not filtered by a patient 
			##
			$self->get_image_descriptions(); ## libcore02
		}

		if( $heap->{'options'}->{'intervaltype'}->{'val'} eq 'Real Time' ) {
			# define the number of lines that can be sent in an obx
			# turn off copy if the running in realtime for charts
			##
			$self->set_textoptions(); ## libcore02
		}
  
		## Get alternate disposition codes
		## builds a hash based on a query
		## not filtered by a patient 
		##
		if ($heap->{'options'}->{'usealtdispocode'}->{'val'} eq 'Y'){
			$self->get_altdispocodes(); ## libcore02
		}
	}	

	if ( $self->{trace}->{trace_on} ) {
		$self->{trace}->{add}->('OUTBOUND INIT done - for '.uc($self->{'code'}));
		$self->{trace}->{write}->((caller(0))[1..3]);   		
	}
	

	## main hashes created at this level
	## reassign hash key/vals to heap and
	## clear object
	##
	## data:        HASH
	## msh_site:    n --> 'n = site number'
	## siteconfall: HASH siteinfo for all sites site# is key
	##
	for my $key (@heap_keys) {
		if (exists $self->{$key}) {
			$heap->{$key} = $self->{$key};
			delete $self->{$key};
		} else {
			$heap->{$key} = {};
		  }
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	$kernel->post($alias,'build queue');

	return;
}

1;
