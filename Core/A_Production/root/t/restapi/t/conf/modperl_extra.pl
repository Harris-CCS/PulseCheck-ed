#!/usr/bin/perl -w
use strict;

use ModPerl::Util        ();
use Apache2::RequestRec  ();
use Apache2::RequestIO   ();
use Apache2::RequestUtil ();
use Apache2::ServerRec   ();
use Apache2::ServerUtil  ();
use Apache2::Connection  ();
use Apache2::Log         ();
use Apache2::Const -compile => ':common';
use APR::Const -compile     => ':common';
use APR::Table        ();

#use Apache2::compat   ();
#
# This is commented out because it causes an error at startup.  This is a bug
# that is address is later version of mod_perl.  Once we upgrade, we can uncomment
# the line.
#
# Example of the error:
# Bareword "Apache2::ServerUtil::server_root" not allowed while "strict subs" in 
# use at C:/Perl/site/lib/Apache2/compat.pm line 347.
# BEGIN not safe after errors--compilation aborted at 
# C:/Perl/site/lib/Apache2/compat.pm line 430.

use ModPerl::Registry ();
use CGI               ();

1;
