## WebService parent class 
##
## Public Methods
##
## new()     - constructor creates singleton object
## request() - sends XDS request
## DESTROY   - undefines current singleton and object reference
## 
## Private Methods
##
## _init()       - sets configuration for transport 
## _get_(*)      - returns value for key match from $status hash
## _init_tls()   - sets TLS IO::Socket::SSL object 
## _set_tls()    - sets TLS error or error_code in $status hash 
## _reset_status - clears all values from $status hash
##
package HIE::WebService;

our $AUTOLOAD;

## status code response hash 
## used by AUTOLOADER accessor methods
##
my $status = {
	'tls_error'       => '',
	'tls_error_code'  => ''
};

use strict;
use IO::Socket::SSL;
use HIE::WebService::Request;

use constant {
	'FAIL'     => 0,
	'SUCCESS'  => 1,
	'CRITICAL' => 1
};

## Constructor - creates object type multiton
##
## Parameters 2
## 1. class
## 2. hash ref ( tls parameters )
##
sub new {
	my $class = shift;
	my $args  = shift;
	my $self  = {};

	bless( $self, $class );

	return $self->_init($args);
}

## _init() -  configures tls
##
## Parameters 2
## 	1. object
## 	2. hash ref
##	   tls_config  - TLS xml configuration options
##
sub _init {
	my ( $self, $args ) = @_;

	## Reset Status HASH
	##
	$self->_reset_status();

	## Create TLS 
	##
	if ( exists $args->{'tls_config'}                 &&
	     exists $args->{'tls_config'}->{'tlsenabled'} &&
	     $args->{'tls_config'}->{'tlsenabled'} =~ /^yes/i ) {
		$self->{'tls_object'} = $self->_init_tls($args->{'tls_config'});
	}

	## Create object for sending requests to XDS endpoint
	#
	$self->{'request_object'} = HIE::WebService::Request->new($args->{'paths'}->{'perllib'});
	
	return $self;
}

## parameters 2
##	1. object
##	2. $args - hash ref
##		options          - xml config options
##		protocol         - (http | https)
##		xcaquery         - ( 0 | 1 )
##		soapaction       - ( query | post )
##		certificateusage - ( global | individual )
##
sub request {
	my ( $self, $args ) = @_;

	$self->{'request_object'}->send_request($args);

}

## parameters 2
##	1. object
##	2. hash ref (IO::Socket::SSL parameter values)
##
## return
##	success - IO::Socket::SSL object
##	failure - undef
##
sub _init_tls {
	my ( $self, $args ) = @_;

	my $context = {
		SSL_version     => $args->{'tlsversion'},
		SSL_cipher_list => $args->{'tlscipher'},
		SSL_use_cert    => 1,
		SSL_key_file    => $args->{'tlskeyfile'},
		SSL_cert_file   => $args->{'tlscertfile'},
		SSL_ca_file     => $args->{'tlscafile'},
		SSL_verify_mode => ( -f $args->{'tlscafile'} ? 1 : 0 )
	};

	if ($args->{'password'} =~ /\S/) {
		$context->{'SSL_passwd_cb'} = sub { return $args->{'password'} };
	}

	my $ssl_object = IO::Socket::SSL::context_init($context);

	## Clear Default Context
	##
	IO::Socket::SSL::set_default_context(undef);

	if (IO::Socket::SSL::errstr()) {
		my $error = "TLS Error: ".IO::Socket::SSL::errstr();
		$self->_set_tls_error($error);
		$self->_set_tls_error_code(CRITICAL);

		print STDERR __PACKAGE__."::_init_tls() $error\r\n";
		return undef;
	}

	return $ssl_object;
}

## Parameters 3
## 	$AUTOLOAD - global
##	1. object
##	2. value 
##
sub AUTOLOAD {
	my ( $self, $value ) = @_;

	if ( $AUTOLOAD eq 'HIE::WebService::get_xca_errors' ) {
		return $self->{'request_object'}->get_status_xca_errors();
	} elsif ( $AUTOLOAD eq 'HIE::WebService::query_errors' ) {
		return $self->{'request_object'}->get_status_query_errors();
	} elsif ( $AUTOLOAD =~ /HIE\:+WebService\:+_set_tls_(.*)/i ) {
		$status->{'tls_'.$1} = $value;
	} elsif ( $AUTOLOAD =~ /HIE\:+WebService\:+get_tls_(.*)/i ) {
		return $status->{'tls_'.$1};
	} elsif ( $AUTOLOAD eq 'HIE::WebService::_reset_status' ) {
		map{$status->{$_} = ''} keys %{$status};
	} elsif ( $AUTOLOAD =~ /HIE\:+WebService\:+response/i ) {
		## Values returned from the HIE::WebService::Request class
		##
		return $self->{'request_object'}->get_response( 'request' => 'response_'.$value );
	} else {
		die "\$AUTOLOAD $AUTOLOAD undefined";
	  }
}

## Destroys object
##
## Parameters 1
## 1. object
##
sub DESTROY {
	my $self   = shift;
	$self      = undef;
}

1;
