# Package: IBEX::Proxy
#
# Purpose: Used by interface services programs that currently can only retrieve
#          status innormation when executed on the interface server.
#
# Methods: execute
#
# Tests: IBEX_Proxy.t

use strict;

package IBEX::Proxy;

#
# Method: execute
#
# Purpose: Provide the ability to run code on a proxy server.
#
# Parameters: 0 - source - The name of the program perl source that is to be executed on the proxy server.
#             1 - title  - The descriptive name of the program to be used in error messages.
#
# Returns: 0 when code is to be run by the calling script, or an Error message describing the failure.
#
# Note: When the proxy execution of the code completes successfully, the local execution terminates with
#       an 'exit 0;' since the HTML to be output was received and processed. This removes the need for the
#       program that called 'execute' from determining whether it should continue or exit.
#

use constant {
	HTTP_PORT      => 80,
	IBEX_INTERFACE => 'IBEX_INTERFACE', # All servers other than the Interface server will have this environment variable defined
	REQUEST_METHOD => 'REQUEST_METHOD', # Created by Web server
	QUERY_STRING   => 'QUERY_STRING',   # Created by Web server
  REGISTRY_KEY   => 'HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Control\\Session Manager\\Environment\\IBEX_INTERFACE'
};

sub execute {
	my $source = shift;
	my $title  = shift;
	my %reg;
	
	use Socket;
	use Win32::TieRegistry( TiedHash => \%reg );
	
	my $interface = $ENV{IBEX_INTERFACE()} || $reg{REGISTRY_KEY()};
  chomp $interface;
	return 0 unless $interface; # The initial execution is on the Interface Server. Let it process the page.
	
	# Set up the connection to the Interface Server
  my $sock;
  my $paddr = sockaddr_in( HTTP_PORT, inet_aton( $interface ) );
  return "$title - Bad IP: $interface<BR>" unless $paddr;
  return "$title - Server Socket error: $!<BR>" unless socket( $sock, PF_INET, SOCK_STREAM, getprotobyname('tcp') );
  select $sock;
  $| = 1;
  select( STDOUT );
  return "Connect for $title Server @ '$interface' failed<BR>" unless connect( $sock, $paddr );
  
  # Request that the specified perl script be processed
  my @proxy = ( $ENV{REQUEST_METHOD()}." /$source".( $ENV{QUERY_STRING()} ? '?'.$ENV{QUERY_STRING()} : '' )." HTTP/1.0\n" );
  foreach ( grep { /^HTTP/ } keys %ENV ) {
    my $key = $_;
    s/^HTTP_//;
    push @proxy, ucfirst( lc( $_ ) ) . ':' . $ENV{$key} . "\n";
  }
  print $sock @proxy, "\n";
  
  # Read the information returned from the Interface Server and output the page to the user.
  my $skip_line = <$sock>; # skip the first line of returned information
  print <$sock>;           # Output the remaining information
  close $sock;
  exit 0; # Exit execution since the processing for the page was done on the Interface server.
}

1;