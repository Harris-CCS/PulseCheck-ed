############################################################################
## CLASS ATNA::SyslogTransport
############################################################################
package ATNA::SyslogTransport;

use strict;

use IO::Socket::INET;
use IO::Socket::SSL;
use MIME::Base64 qw[encode_base64 decode_base64];
use Digest::HMAC_MD5 qw[hmac_md5_hex];

use HIE::Time;
use ATNA::Channel;

##**************************************************************************
## CONSTANTS
##**************************************************************************
## IHE CP-ITI-477 (March 18, 2010) 3.20.6.3 Audit Message Transports
use constant MSGID => 'IHE+RFC-3881';

use constant {
	## RFC 5424 6.2.2
	SYSLOG_VERSION	=> 1,	
	FAC_AUTHPRIV	=> 10,	
	LEVEL_NOTICE	=> 5
};

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $args) = @_;
	
    my $self = bless ({ '_configuration' => $args } => $class);
	$self->_create_socket();
	return $self;
}

##**************************************************************************
## DESTRUCTOR
##**************************************************************************
sub DESTROY {
	my ($self) = @_;
	if (defined $self->{'_socket'}) {
		eval {
			$self->{'_socket'}->close();
		};
		if ($@) {
			print STDERR __PACKAGE__.
				"::DESTROY error occurred when closing socket";
		}
	}
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## HIE::ObserverableBuffer Callback Method
## -------------------------------------------------------------------------
sub observe {
    my ($self, $buffer) = @_;
    while ($buffer->has_more()) {
		my $msg = $buffer->peek();
		$self->_send($msg);
		## if failed to _send() will throw an exception so message won't get
		## dequeued.
		$buffer->dequeue();
    }
}

##**************************************************************************
## PRIVATE METHODS
##**************************************************************************
## -------------------------------------------------------------------------
## SUBROUTINE ATNA::SyslogTransport::_create_socket
## -------------------------------------------------------------------------
sub _create_socket {
	my ($self, $refresh) = @_;
	
	if ((not defined($self->{'_socket'})) || $refresh) {
		my ($socket);	
		my $cfg = $self->{'_configuration'};
		my $context = {
			PeerAddr => $cfg->{'ATNARepository'},
			PeerPort => $cfg->{'ATNARepositoryPort'},
			Proto    => lc($cfg->{'ATNARepositoryProtocol'}),
		};
		if ($cfg->{ATNAUseTLS}) {
			if ($context->{'Proto'} ne 'tcp' ) {
				die __PACKAGE__.":: ATNA Protocol must be 'tcp' for TLS\n";
			}			
			$context->{SSL_version} = 'TLSv1';
			$context->{SSL_cipher_list} = $cfg->{'ATNATLSCiphers'}
				if $cfg->{'ATNATLSCiphers'};
			if ($cfg->{ATNATLSCertFile}) {
				-e $cfg->{'ATNATLSCertFile'}
					|| die __PACKAGE__.":: ATNA TLS certificate does not exist\n";
				-e $cfg->{'ATNATLSKeyFile'}
					|| die __PACKAGE__.":: ATNA TLS key file does not exist\n";
				-e $cfg->{'ATNATLSCACertFile'}
					|| die __PACKAGE__.":: ATNA TLS CA certificate does not exist\n";
					
				$context->{SSL_use_cert}  = 1 ;				
				$context->{SSL_cert_file} = $cfg->{'ATNATLSCertFile'};
				$context->{SSL_key_file}  = $cfg->{'ATNATLSKeyFile'}
					if $cfg->{'ATNATLSKeyFile'};
				$context->{SSL_passwd_cb} = sub { $cfg->{'ATNATLSPassPhrase'} }
					if $cfg->{'ATNATLSPassPhrase'};
				$context->{SSL_ca_file}   = $cfg->{'ATNATLSCACertFile'}
					if $cfg->{'ATNATLSCACertFile'};
				$context->{SSL_ca_path}   = $cfg->{'ATNATLSCACertPath'}
					if $cfg->{'ATNATLSCACertPath'};	
			}		
			$socket = IO::Socket::SSL->new(%$context) 
					|| die __PACKAGE__.":: Failed to create IO::Socket::SSL\n";
		} else {
			$socket = IO::Socket::INET->new(%$context)
				|| die __PACKAGE__.":: Failed to create IO::Socket::INET\n";
		}	
		$self->{'_socket'} = $socket;
	}
	return $self->{'_socket'};
}

## -------------------------------------------------------------------------
## METHOD ATNA::SyslogTransport->_to_rfc_5424()
## -------------------------------------------------------------------------
sub _to_rfc_5424 {
    my ($self, $pri, $msg) = @_;
	
	my $cfg = $self->{'_configuration'};
    return sprintf ("<%d>%d %s %s %s %s %s - %s",
		$pri,
		SYSLOG_VERSION,
		HIE::Time::utc($msg->timestamp()) || '-',
		$cfg->{HostName} || $cfg->{HostAddress} || '-',
		$cfg->{ApplicationName} || '-',
		$cfg->{ProcessID} || '-',
		MSGID,
		$msg->content()
	);
}

## -------------------------------------------------------------------------
## METHOD ATNA::SyslogTransport->_send()
## -------------------------------------------------------------------------
sub _send {
	my ($self, $msg) = @_;
	my $pri = FAC_AUTHPRIV * 8 + LEVEL_NOTICE;
	my $packet = $self->_to_rfc_5424($pri, $msg);
	## re-connect every time because Perl IO::Socket is not reliable on
	## reporting data transmission failure.
	my $socket = $self->_create_socket(1);

	my $cfg = $self->{'_configuration'};
	if ($cfg->{'ATNAUseTLS'}) {
		$packet = sprintf ("%d %s", length($packet), $packet);
	}
	$ATNA::Channel::TRACE &&
		printf STDERR __PACKAGE__." about to send:\n%s\n", $packet;
	my $bytes_sent = 0;
	eval {
		$bytes_sent = $socket->syswrite($packet);
	};
	if ( $bytes_sent != length($packet)) {
		## socket failed, retry
		$socket = $self->_create_socket(1);
		eval {
			$bytes_sent = $socket->syswrite($packet);
		};
		if ( $bytes_sent != length($packet)) {
			die __PACKAGE__."->_send() Failed to send message";
		}
	}
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::SyslogTransport::_validate_host
## -------------------------------------------------------------------------
sub _validate_host {
    my ($host) = @_;
    return 1
        if $host =~ /^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/
        || $host =~ /^[A-Z\d\-\.]+$/i;
    return 0;
}

## -------------------------------------------------------------------------
## SUBROUTINE ATNA::SyslogTransport::_validate_port
## -------------------------------------------------------------------------
sub _validate_port {
    my ($port) = @_;
    return $port > -1 && $port < 65536;
}

1;

__END__