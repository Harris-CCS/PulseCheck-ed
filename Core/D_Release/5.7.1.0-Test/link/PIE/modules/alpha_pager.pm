package alpha_pager;

## Alpha pages are sent once if enabled
## Enabeling alpha page is to simply go to
## the options screen of the interface 
## that you want to set up and change the 
## "alphapageinterval" option from never
## to a minute selection, there is no tracing
## in this module it is triggered from a admin
## session
##
## NOTE: for testing this program will only work from
##	 the ibex-dev '.7' machine which is allowed smtp
##	 relay messaging.
##

use strict;
use TPED::DB;
use IBEX::DB;

sub new {
	my $class  = shift;
	my $path   = shift;
	my $self   = {};
	bless($self,$class);

	my $now = localtime();

	eval{
		require "$path->{ 'local_root' }\\root\\lib02.ibx";
	};

	if ($@) {
		print STDERR "[$now] Error require failed for lib02.ibx $@\r\n";
	}

	if (! ref($self) || $@) {
		$self = undef;
		print STDERR "[$now] Error alpha_pager constructor failed\r\n";
	}

	return $self;
}

sub process_message {
	my $self    = shift;
	my $heap    = shift;
	my $options = $heap->{options};
	my $now  = localtime();

	$self->{ibexdb}     = IBEX::DB->allocate();	

	my $results = [];
	## no email addresses configured ?
	##
	unless($heap->{options}->{alphapageaddress}->{val}) {
		print STDERR "[$now] Error alpha_page no email addresses setup for $heap->{path}\r\n";
		return 0;
	}
	
	$heap->{dbh} = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());

	my $site = 1;
	my $user = 0;

	my $results = [];
	my $type    = $heap->{session_type}; # inbound or outbound
	my $session = $heap->{path}; # adt, bil, mfu 

	eval { $results = $heap->{'dbh'}->exec_sql(
				"select mailroot,smtpserver,smtpport from org where site = $site");
	};
	if ($@) {
		print STDERR __PACKAGE__."::process_message() $@".(caller())[0]."\r\n";
		return 0;
	}

	my $smtpport   = $results->[0]->{smtpport};
	my $smtpserver = $results->[0]->{smtpserver};
	
	## these values are tested more in mail package
	##
	unless($smtpserver && $smtpport =~ /\d+/) {
		print STDERR "[$now] Error alpha_page invalid smtp server ip $smtpserver $heap->{path}\r\n";
		return 0;
	}
 
	my $subject = '*TouchPoint ED NOTIFICATION* for '.$heap->{description};
	my $mail_object = IBEX::MAIL::EXTERNAL->new({db  => $self->{ibexdb},
						   site  => $site,
						smtpport => $smtpport,
					      smtpserver => $smtpserver
	});

	unless (ref($mail_object)) {
		my $errors = $mail_object->geterrors();
		print STDERR "[$now] Error alpha_page mail errors $errors\r\n";
		return 0;
	}

	## time since interval alarm set
	##
	my $intervaltime = (time() - ($options->{alphapageinterval}->{val} * 60));
	my $alarmtime    = localtime($intervaltime);

	my $message;
	if ($type eq 'inbound') {
		$message  = "Inbound interface $heap->{description} ";
		$message .= "has no current inbound host connection from [$alarmtime].";
	} elsif ($type eq 'outbound') {
		$message  = "Outbound interface $heap->{description} ";
		$message .= "was unable to send generated files to destination";
	}
 
	$message   .= "\n\nPLEASE DO NOT RESPOND TO THIS EMAIL";

	for my $emailaddress (split /\|/,$heap->{options}->{alphapageaddress}->{val}) {
		my %message = (
			sender    => 'TouchPoint_ED',
			subject   => $subject,
			message   => $message,
			recipient => $emailaddress,
		);

		unless($mail_object->sendmsg(%message)) {
			print STDERR "[$now] Error alpha_page mail message failed delivery\r\n";
			print STDERR $mail_object->geterrors(),"\r\n";
			return 0;
		}
	}

	return 1;
}

1;
