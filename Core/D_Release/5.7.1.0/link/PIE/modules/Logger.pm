package Logger;

use strict;
use CGI;
use corelib;
use TPED::DB;

sub new {
	my $class = shift;
	my $self  = {};
	bless($self, $class);
    
	return (ref $self->_init(shift(@_)) ? $self : undef);
}

sub _init {
	my $self = shift;
	my $args = shift;

	$self->{'dbh'} 	                = (exists $args->{'dbh'} && ref $args->{'dbh'} eq 'TPED::DB' ? $args->{'dbh'} : TPED::DB->new());
	$self->{'instance id'}          = $args->{'instance_id'};
	$self->{'instance_description'} = $args->{'instance_description'};

	return $self;
}

sub log {
	my $self 	    = shift;
	my $message_code    = shift;
	my $additional_info = shift;

	my $site            = ($self->{'siteid'} =~ /\d+/ ? $self->{'siteid'} : $self->{'instance_id'});
	my $dbh 	    = $self->{'dbh'};
	my $message_id	    = $self->{'titlemessageid'};

	my $results;

	## CREATE LOG HEADER AND GET MESSAGE ID
	##
	if (! $message_id) {
		my $datetime = corelib::timestamp();
		my $hour     = substr($datetime,8,2);
		my $date     = substr($datetime,0,8);
		my $sql =
		'INSERT INTO pie_hl7_log '.
			'(received_datetime,received_hour,received_date,instance_id,message_type,message_event,site) '.
		'VALUES '.
			"('$datetime','$hour','$date','$self->{'instance_id'}',".
			"'$self->{'instance_description'}','$self->{'instance_description'}',$site)";

		eval {$results = $dbh->exec_sql("$sql",'touchpoint')};
		$self->_sqlerror($@,$sql) if ($@);

		$sql = 'SELECT @@IDENTITY AS message_id';

		eval{$results = $dbh->exec_sql("$sql",'touchpoint')};
		$self->_sqlerror($@,$sql) if ($@);

		$self->{'titlemessageid'} = $message_id = $results->[0]->{'message_id'};
	}

	my %fields = (
		'instance_id'     => $self->{'instance id'},
		'message_code'    => $message_code,
		'message_id'      => $message_id,
		'info_date_time'  => corelib::timestamp(),
		'additional_info' => $additional_info
	);

	my $sql = sprintf( "INSERT INTO pie_info_log (%s) VALUES (%s)",
						join(', ', (sort keys %fields)),
						join(', ', (map { $dbh->quote($fields{$_}) } sort keys %fields)));

	eval { $results = $dbh->exec_sql("$sql",'touchpoint')};
	$self->_sqlerror($@,$sql) if ($@);

	if ($message_code && $message_code =~ /^pe/i) {
		$self->update_hl7_status($message_id,$message_code,'E');
	}

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
}

sub add_hl7 {
	my $self        = shift;
	my $hl7_message = CGI::escape(shift);
	my $path        = shift;
	my $other_data  = shift;
	my $site        = ($self->{'siteid'} =~ /\d+/ ? $self->{'siteid'} : $self->{'instance_id'});
	my $dbh 	= $self->{'dbh'};

	my $results;

	$site = $other_data->{site} if (exists $other_data->{site} && $other_data->{site} =~ /\d+/);

	my $datetime = corelib::timestamp();
	my $hour     = substr($datetime,8,2);
	my $date     = substr($datetime,0,8);

	my %fields = (
		'path'              => $path,
		'site'              => $site,
		'raw_message'       => $hl7_message,
		'instance_id'       => $self->{'instance id'},
		'received_hour'     => $hour,
		'received_date'     => $date,
		'received_datetime' => $datetime
	);

	my $sql = sprintf ("INSERT INTO pie_hl7_log (%s) VALUES (%s)",
			join(', ', (sort keys %fields), (map { 'patient_'.$_ } sort keys %{$other_data})),
			join(', ', (map {$dbh->quote($_)} (map {$fields{$_}} sort keys %fields), (map {$other_data->{$_}} sort keys %{$other_data}))));

	eval { $results = $dbh->exec_sql($sql,'touchpoint')};
	$self->_sqlerror($@,$sql) if ($@);

	$sql = 'SELECT @@IDENTITY AS message_id';

	eval { $results = $dbh->exec_sql($sql,'touchpoint')};
	$self->_sqlerror($@,$sql) if ($@);

	my $message_id = (exists $results->[0]->{'message_id'} ? $results->[0]->{'message_id'} : '');

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{add}->('MESSAGE ID: '.$message_id);
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
	return $message_id;
}

sub update_hl7 {
	my $self       = shift;
	my $message_id = shift;
	my $path       = shift;
	my $other_data = shift;
	my $dbh        = $self->{'dbh'};

	## If there is a update for multiple message id's then a hash of these id's
	## is created and built into a string below
	##	
	my $msg_id = (ref $message_id ? join (',', keys %{$message_id}) : $message_id);
	$msg_id =~ s/\,$//;

	$other_data->{'path'} = $path;

	my $sql = sprintf ("UPDATE pie_hl7_log SET %s WHERE message_id IN (%s)",
		join(',', (map {"$_ = ".$dbh->quote($other_data->{$_})} keys(%$other_data))),
		$msg_id);

	eval { my $results = $dbh->exec_sql($sql,'touchpoint'); };
	$self->_sqlerror($@,$sql) if ($@);

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
}

## updates entries for outbound messages
##
sub update_titletime {
	my $self       = shift;
	my $dbh        = $self->{'dbh'};
	my $message_id = shift;

	my $datetime = corelib::timestamp();
	my $hour     = substr($datetime,8,2);
	my $date     = substr($datetime,0,8);

	my %fields = (
		'received_hour'     => $hour,
		'received_date'     => $date,
		'received_datetime' => $datetime
	);

	my $sql = sprintf ("UPDATE pie_hl7_log SET %s WHERE message_id = %s",
		join(',', (map { "$_ = ".$dbh->quote($fields{$_})} keys (%fields))),
		$message_id);

	eval { my $results = $dbh->exec_sql($sql,'touchpoint');};
	$self->_sqlerror($@,$sql) if ($@);

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
}

sub add_ack {
	my $self        = shift;
	my $message_id  = shift;
	my $ack_message = shift;
	my $dbh         = $self->{'dbh'};

	my $sql = "UPDATE pie_hl7_log SET ack_message = ".$dbh->quote($ack_message)." WHERE message_id = $message_id";

	eval {my $results = $dbh->exec_sql($sql,'touchpoint');};
	$self->_sqlerror($@,$sql) if ($@);

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
}

sub add_title {
	my $self   = shift;
	my $type   = shift;
	my $event  = shift;
	my $path   = shift;
	my $instid = shift;
	my $dbh    = $self->{'dbh'};

	my $results;
	my $datetime = corelib::timestamp();
	my $hour     = substr($datetime,8,2);
	my $date     = substr($datetime,0,8);

	my $sql =
	'INSERT INTO pie_hl7_log '.
		'(received_datetime,received_hour,received_date,instance_id,path,message_type,message_event,site) '.
	'VALUES '.
		"('$datetime','$hour','$date','$instid','$path','$type','$event',0)";

	eval { $results = $dbh->exec_sql($sql,'touchpoint'); };
	$self->_sqlerror($@,$sql) if ($@);

	$sql = 'SELECT @@IDENTITY AS message_id';

	eval { $results = $dbh->exec_sql($sql,'touchpoint');};
	$self->_sqlerror($@,$sql) if ($@);

	my $message_id = (exists $results->[0]->{'message_id'} ? $results->[0]->{'message_id'} : '');

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}

	return $message_id;
}

sub add_info {
	my $self            = shift;
	my $message_id      = shift;
	my $message_code    = shift;
	my $additional_info = shift;
	my $dbh             = $self->{'dbh'};

	my %fields = (
		'message_id' 	  => $message_id,
		'info_date_time'  => corelib::timestamp(),
		'message_code'    => $message_code,
		'additional_info' => $additional_info,
		'instance_id' 	  => $self->{'instance id'}
	);
	
	if (ref $message_id) {		
		for my $msg_id (keys %{$message_id}) {
			$fields{'message_id'} = $msg_id;
			my $sql = sprintf( "INSERT INTO pie_info_log (%s) VALUES (%s)",
						join(', ', (sort keys %fields)),
						join(', ', (map {$dbh->quote($fields{$_})} sort keys %fields)));
			eval { my $results = $dbh->exec_sql($sql,'touchpoint'); };
			$self->_sqlerror($@,$sql) if ($@);
			if ($message_code && $message_code =~ /^pe/i) {
				$self->update_hl7_status($message_id,$message_code,'E');
			}
		}
	} else {
		my $sql = sprintf( "INSERT INTO pie_info_log (%s) VALUES (%s)",
					join(', ', (sort keys %fields)),
					join(', ', (map {$dbh->quote($fields{$_})} sort keys %fields)));
		eval { my $results = $dbh->exec_sql($sql,'touchpoint'); };
		$self->_sqlerror($@,$sql) if ($@);
		if ($message_code && $message_code =~ /^pe/i) {
			$self->update_hl7_status($message_id,$message_code,'E');
		}
	  }

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
}

sub update_hl7_status {
	my $self 	 = shift;
	my $message_id   = shift;
	my $message_code = shift;
	my $status_code  = shift;
	my $dbh          = $self->{'dbh'};

	## If there is a update for multiple message id's then a hash of these id's
	## is created and built into a string below
	##	
	my $msg_id = (ref $message_id ? join ',',keys %{$message_id} : $message_id);
	$msg_id =~ s/\,$//;

	my $sql = "UPDATE pie_hl7_log SET STATUS = '$status_code' WHERE MESSAGE_ID IN ( $msg_id )";
	eval { my $results = $dbh->exec_sql($sql,'touchpoint'); };
	$self->_sqlerror($@,$sql) if ($@);

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}
}

sub _sqlerror {
	my $self = shift;
	my ($err,$sql) = @_;

	my $now   = '['.localtime().']';
	my $error = "logger() SQL: $sql\n\t- $err";

	print STDERR "$now ".(caller(0))[3]." - $error\r\n";

	if ($self->{msgtrace}->{trace_on} ) {
		$self->{msgtrace}->{add}->("VAR SQL: $sql","ERROR: $error");
		$self->{msgtrace}->{write}->((caller(0))[1..3]);
	}

	return;
}

1;
