#THIS MODULE HAS BEEN OBSOLETED
#The reload module does not work as expected...
#it appears to only reload SOME Perl interpreters taht are running as threads in Apache

#OLD description:
#mod_perl reload trigger implemented as PerlResponseHandler
#triggers a reload of all modules using a touch file
#the proper setup would have to be applied to the httpd.conf for the Apache2::Reload module in order for this to work:
#
#<Location /perl-reload>
#	SetHandler modperl
#	PerlResponseHandler apache_reload
#</Location>
#
#redirects to perl-status when complete

package apache_reload;
use strict;
use Apache2::Const -compile => qw(:common);
use Apache2::RequestRec;
use Apache2::RequestUtil;

sub handler {
  my $r = shift;
  Apache2::Const::NOT_FOUND;
}

1;
