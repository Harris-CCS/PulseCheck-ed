## NAME
##     Net::LDAP - Lightweight Directory Access Protocol
##
## AUTHOR
##    Graham Barr <gbarr@pobox.com>
##
## DESCRIPTION
##    Net::LDAP is a collection of modules that implements a LDAP services API
##    for Perl programs. The module may be used to search directories or
##    perform maintenance functions such as adding, deleting or modifying
##    entries.
##
##    This document assumes that the reader has some knowledge of the LDAP
##    protocol.
##
##-------------------------------------------------------------------------##
##
##   This test program cvperlmods_netldap.t will run 31 tests.  There are
##   14 PM's that are assosciated with the LDAP.pm in order for the package
##   to work properly.  Most of the modules have a NEW() function test and
##   almost all have a Version test but they all have a USE test.
##
##
##    NET::LDAP test program cvperlmods_netldap.t modules all CPAN
##                 Written by: Brad Harum
##
##
use Test::Simple tests => 31;
use Net::LDAP;
use Net::LDAP::BIND;
use Net::LDAP::CONSTANT;
use Net::LDAP::CONTROL;
use Net::LDAP::ENTRY;
use Net::LDAP::EXTENSION;
use Net::LDAP::EXTRA;
use Net::LDAP::FILTER;
use Net::LDAP::ROOTDSE;
use Net::LDAP::SCHEMA;
use Net::LDAP::SEARCH;
use Net::LDAP::UTIL;
use Net::LDAP::LDIF;
use Net::LDAP::MESSAGE;
use Bundle::Net::LDAP;
use net::ldap::control::EntryChange;
use net::ldap::control::ManageDsaIT;
use net::ldap::control::Paged;
use net::ldap::control::PersistentSearch;
use net::ldap::control::ProxyAuth;
use net::ldap::control::Sort;
use net::ldap::control::SortResult;
use net::ldap::control::VLV;
use net::ldap::control::VLVResponse;
use Net::LDAP::Extension::SetPassword;

## use Net::LDAP::DSML; ## currently not loaded ##

## USE only test for LDAPI, LDAPS
use Net::LDAPI;
use Net::LDAPS;
use Net::SSL;

ok($Net::LDAP::VERSION == 0.51,'NET::LDAP VERSION 0.51');

ok(Net::LDAP->new( 'ross-intdev.picis.com' ),"LDAP BIND ross-intdev");

ok($Net::LDAPS::VERSION == 0.06,'NET::LDAPS VERSION 0.06');

ok($Net::SSL::VERSION == 2.85,'NET::SSL VERSION 2.85');

ok($Net::LDAP::Bind::VERSION == 1.04,'NET::LDAP::BIND VERSION 1.04');

ok($Net::LDAP::Constant::VERSION == 0.17,'NET::LDAP::Constant VERSION 0.17');

ok($Net::LDAP::Control::VERSION == 0.13,'NET::LDAP::Control VERSION 0.13');

ok($Net::LDAP::Entry::VERSION == 0.25,'NET::LDAP::ENTRY VERSION 0.25');

ok(Net::LDAP::Entry->new,'NET::LDAP::ENTRY NEW()');

ok($Net::LDAP::Extension::VERSION == 1.03,'NET::LDAP::Extension VERSION 1.03');

ok($Net::LDAP::Extra::VERSION == 0.02,'NET::LDAP::Extra VERSION 0.02');

ok($Net::LDAP::Filter::VERSION == 0.18,'NET::LDAP::Filter VERSION 0.18');
ok(Net::LDAP::Filter->new(),'NET::LDAP::Filter -> NEW()');

ok($Net::LDAP::LDIF::VERSION == 0.19,'NET::LDAP::LDIF VERSION 0.19');

ok($Net::LDAP::Message::VERSION == 1.12,'NET::LDAP::Message VERSION 1.12');

ok($Net::LDAP::RootDSE::VERSION == 0.02,'NET::LDAP::RootDSE VERSION 0.02');

ok($Net::LDAP::Schema::VERSION == 0.9906,'NET::LDAP::Schema VERSION 0.9906');
ok(Net::LDAP::Schema->new,'NET::LDAP::Schema -> NEW()');

ok($Net::LDAP::Search::VERSION == 0.14,'NET::LDAP::Search VERSION 0.14');

ok($Net::LDAP::Util::VERSION == 0.14,'NET::LDAP::Util VERSION 0.14');

ok($Net::LDAP::Control::EntryChange::VERSION == 0.02,'NET::LDAP::Control::EntryChange Version 0.02');

ok($Net::LDAP::Control::ManageDsaIT::VERSION == 0.02,'NET::LDAP::Control::ManageDsaIT Version 0.02');

ok($Net::LDAP::Control::Paged::VERSION == 0.03,'NET::LDAP::Control::Paged Version 0.03');

ok($Net::LDAP::Control::PersistentSearch::VERSION == 0.02,'NET::LDAP::Control::PersistentSearch Version 0.02');

ok($Net::LDAP::Control::ProxyAuth::VERSION == 1.07,'NET::LDAP::Control::ProxyAuth Version 1.07');

ok($Net::LDAP::Control::Sort::VERSION == 0.03,'NET::LDAP::Control::Sort Version 0.03');

ok($Net::LDAP::Control::SortResult::VERSION == 0.02,'NET::LDAP::Control::SortResult Version 0.02');

ok($Net::LDAP::Control::VLV::VERSION == 0.04,'NET::LDAP::Control::VLV Version 0.04');

ok($Net::LDAP::Control::VLVResponse::VERSION == 0.04,'NET::LDAP::Control::VLVResponse Version 0.04');

ok($Net::LDAP::Extension::SetPassword::VERSION == 0.05,'Net::LDAP::Extension::SetPassword Version 0.05');

ok($Bundle::Net::LDAP::VERSION == 0.03,'Bundle::Net::LDAP Version 0.03');
