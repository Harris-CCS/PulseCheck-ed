## This is a common library module used by all 
## PIE core modules
##

package PIE::LIBLYNX;

use strict;
use corelib;
use IBEX::DB;
use TPED::DB;

use constant { 'CHARTCGI' => 'ibex70.mpex'};

sub new {
	my $class = shift;
	my $heap  = shift;
	my $path  = $heap->{paths};
	my $self  = {};

	bless($self,$class);
	$self->{'db'} = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());

	eval {
		require "$path->{ 'local_root' }\\root\\lib02.ibx";
	};

	if ($@) {
		my $now = localtime();
		print STDERR "[$now] Error failed to require lib02.ibx $@\r\n";
		$self = undef;
	}

	if (ref($self) && ! $@) {
		$self->{trace} = $heap->{msgtrace} || {'trace_on' => 0};
	}

	return $self;
}

## need to pass in two arguments
## type and siteconf both of which
## are referenced by the object
##
sub mail_status {
	my $self        = shift;
	my $results     = [];
	$self->{ibexdb} = IBEX::DB->allocate();	

	my %dbfields = (
		'AD' => 'doctor',
		'ED' => 'drextender',
		'RD' => 'resident',
		'PN' => 'primarynurse',
		'EN' => 'extender'
	);

	my %typenames = ('F' => 'Facility','P' => 'Profee');
	my $sql = "SELECT idx.name,idx.misc,idx.misc2 FROM dbo.idx WHERE idx.id='$self->{status}' AND idx.site=$self->{msh_site} AND idx.type='LB'";

	$self->{trace}->{add}->($sql) if ($self->{trace}->{trace_on});

	eval {$results = $self->{'db'}->exec_sql($sql);};
	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	my $statusdescription = $results->[0]->{'name'};

	my $userlist;
	## self->type needs to be argument
	## is currently set by caller
	##
	if($self->{type} eq 'P'){
		$userlist = $results->[0]->{'misc'};
	}
	if($self->{type} eq 'F'){
		$userlist = $results->[0]->{'misc2'};
	}
	$self->{trace}->{add}->($userlist) if ($self->{trace}->{trace_on});
	if($userlist le ' ' || $userlist =~ /NO/){
		$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on} );
		return;	
	}	
	foreach my $cd (sort keys %dbfields){
		my $dbnm = $dbfields{$cd};
		$userlist =~ s/:$cd:/:$dbnm:/g; 
	}
	 	
	$userlist =~ s/:/\,/g;

	$sql = "SELECT medrec" .
			$userlist .
			" lname, fname, mname, acctnum " .
			"FROM dbo.pat " .
			"WHERE acctnum = '$self->{pid_acctnum}' " .
			"AND site = $self->{msh_site}";

	eval {$results = $self->{'db'}->exec_sql($sql);};
	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}
	
	if ( $results->[0]->{'medrec'} eq '' ) {
		$sql =~ s/FROM dbo.pat /FROM dbo.hst /g;
		eval {$results = $self->{'db'}->exec_sql($sql);};
		if ($@) {
			print STDERR (caller())[3]." - $@\r\n";
		}
	}

	my $user       = '0';
	my $site       = $self->{msh_site};
	my $mailroot   = $self->{siteconf}->{'mailroot'};
	my $smtpserver = $self->{siteconf}->{'smtpserver'};
	my $smtpport   = $self->{siteconf}->{'smtpport'};

	my $mail_object = IBEX::MAIL::INTERNAL->new({db  => $self->{ibexdb},
						   site  => $site,
						mailroot => $mailroot}
	);

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->(
			"VAR USER: $user",
			"VAR SITE: $self->{msh_site}",
			"VAR MAILROOT: $mailroot",
			"VAR SMTPPORT: $smtpport",
			"VAR SMTPSERVER: $smtpserver",
			"VAR PATLNAME: $results->[0]->{'lname'}");
	};

	if ( $results->[0]->{'lname'} ne '' ) {
		my $subject = 'E/CODE STATUS '.$typenames{$self->{type}}.': '.$statusdescription;
		my $rtext = 
			'Comments: '.$self->{comment}."\n" .
			' You can view chart ' .
			'<a href='.CHARTCGI."?f=d&p=".$self->{ibex}.'>here</a>';

		$self->{trace}->{add}->("VAR RTEXT: $rtext") if ($self->{trace}->{trace_on});

		my %message = (
		   	    recipient  => '',
	       		returnreceipt  => 'n',
	        	      subject  => $subject,
	        	      message  => $rtext,
			    othersite  => '',
	        	       sender  => $user
		);

		foreach my $recip ( split(/\,/, $userlist) ) {
			next if ($recip le ' ' || $results->[0]->{$recip} <= 0);
			$message{recipient} = $results->[0]->{$recip};
			 
			my $results = $mail_object->sendmsg(%message);

			if (! $results ) {
				$recip =~ s/primarynurse/nurse/g if ($recip =~ /^primarynurse/);
				$self->{logger}->add_info($self->message_id,'PE_86', uc($recip).'_'.$mail_object->geterrors());
				$self->{trace}->{add}->('PIE_ERROR_PULSEMAIL_FAILED: '.uc($recip).'_'.$mail_object->geterrors()) if ($self->{trace}->{trace_on});
			}
		}
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on} );
}

1;
