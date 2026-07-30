package BillStatus;

use strict;
use corelib;
use TPED::DB;

sub new {
	my $class = shift;
	my $heap  = shift;
	my $path  = $heap->{paths};
	my $self  = {};
	bless( $self, $class );

	$self->{msgtrace} = $heap->{msgtrace} || {};

	eval{
		require "$path->{modules}\\liblynx.pm";
	};

	if ($@) {
		my $now = localtime();
		print STDERR "[$now] Error require failed for liblynx.pm $@\r\n";
		$self = undef;
	}
	
	if (ref($self) && ! $@) {
		$self->{trace} = $heap->{msgtrace};
	}

	return $self;
}

sub update_billstatus {
	my $self   = shift;
	my $heap   = shift;
	my $status = shift;	
	my $ibex   = shift;
	my $site   = shift;
	my $billtocode   = shift;
	my $acctnum      = shift;
	$self->{'db'}    = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());

	my $results = [];	
	my $now = localtime();
	my (@typearr,$mail_link);
	eval{   
		$mail_link = PIE::LIBLYNX->new($heap);
 	};
	
	if ($@) {
		print STDERR "[$now] Error liblynx constructor failed $@\r\n";
	}

	## if no dbh defined all will fail
	##
	unless (defined $heap->{'dbh'} && ref($mail_link)) {
		print STDERR "[$now] Error outbound_billstatus \$heap->{dbh} or liblynx object not defined\r\n";
		return;
	}

	$mail_link->{'db'} = $heap->{'dbh'};

	## B = Both
	## P = Profee
	## F = Facility
	##
	if ($billtocode eq 'B') {
		@typearr = qw (P F);
	} else {
		push (@typearr,$billtocode);  
	  }
  
	foreach my $biltype (@typearr) {
		my $systime = corelib::timestamp();  	    		   

		eval {$results = $self->{'db'}->exec_sql(
			"SELECT * ".
			"FROM bilstatus ".
			"WHERE ibex = '$ibex' ".
			"AND site = '$site' ".
			"AND type = '$biltype'");
		};

		if ($@) {
			print STDERR (caller(0))[3]." - $@\r\n";
		}
 
		if ($results->[0]->{ibex} eq '') {
	  		eval { $results = $self->{'db'}->exec_sql(
  				"INSERT INTO bilstatus ".
  				"(ibex,site,status,type,comment,statusdate) ".
  				"VALUES ".
  				"('$ibex',$site,'$status','$biltype','','$systime')");   
			};
		} else {
			eval { $results = $self->{'db'}->exec_sql(
				"UPDATE bilstatus  ".
				"SET status = '$status',statusdate='$systime',comment=''".
				"WHERE ibex = '$ibex' ".
				"AND site = '$site' ".
				"AND type = '$biltype'");        			
			};
		  }

		if ($@) {
			print STDERR (caller(0))[3]." - $@\r\n";
		}

		## siteconfall is currently set
		## from hl7_charge only
		##
		next unless(ref($self->{siteconfall}));

		$mail_link->{'ibex'}        = $ibex;
		$mail_link->{'status'}      = $status;
		$mail_link->{'type'}        = $biltype;  
		$mail_link->{'siteconf'}    = $self->{'siteconfall'}->{$site};
		$mail_link->{'msh_site'}    = $site;
		$mail_link->{'pid_acctnum'} = $acctnum;

  		$mail_link->mail_status();
	}
}

1;
