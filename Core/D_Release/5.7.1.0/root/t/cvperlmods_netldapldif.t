## NAME
##     Net::LDAP::LDIF - LDIF reading and writing
##
## DESCRIPTION
##     Net::LDAP::LDIF provides a means to convert between Net::LDAP::Entry
##     objects and LDAP entries represented in LDIF format files. Reading and
##     writing are supported and may manipulate single entries or lists of
##     entries.
##
##     As when reading an entire file into memory with perl normally, take into
##     account the possibility of memory use when loading an LDIF file in one
##     go.
##
## AUTHOR
##     Graham Barr <gbarr@pobox.com>.
##
##     Please report any bugs, or post any suggestions, to the perl-ldap
##     mailing list <perl-ldap@perl.org>.
##
##------------------------------------------------------------------##
##
## This test program will check the current version and the NEW() function.
##
## NET::LDAP::LDIF CPAN Module, test program - cvperlmods_netldapldif.t
##
## Written by: Brad Harum
##

use Test::Simple tests => 2;
use Net::LDAP::LDIF;

my $file = "file.ldif";

ok($Net::LDAP::LDIF::VERSION == 0.19,'NET::LDAP::LDIF VERSION 0.19');
ok(Net::LDAP::LDIF->new($file, "w", onerror => 'undef' ),'LDIF NEW() TEST');
unlink($file);
