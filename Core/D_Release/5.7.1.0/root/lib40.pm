#################################################################
### Copyright 2019 Picis Clinical Solutions, Inc. hereinafter referred to as “PulseCheck”. - All rights reserved. ###
### 844-240-9554                       ###
#################################################################
use strict;    #we are now strict compliant

require 'IBEX/die_handler_lib40.pm';

package lib40;

use Win32::ODBC;

#cheap export of several routines to default package
#THESE ARE ONLY HERE FOR BACKWARD COMPATIBILITY
#PLEASE USE FULLY QUALIFIED PACKAGE NAMES IN THE FUTURE
#These will likely be replaced in the calling programs in the future
sub import {
  my $pkg = scalar( caller() );
  no strict 'refs';
  *{ $pkg . '::gettext' } = *IBEX::STRING_LOCALE::gettext;
  *{ $pkg . '::loc' }     = *IBEX::Utils::loc;
  *{ $pkg . '::wlr' }     = *IBEX::Utils::wlr;
  *{ $pkg . '::GLPAGE' }  = *IBEX::AUTH::GLPAGE;

  *{ $pkg . '::lib40_ibexinit' } = *IBEX::LIB40::ibexinit;

  return 1;
}

require 'IBEX/Transaction.pm';
require 'IBEX/Time.pm';
require 'IBEX/DB.pm';
require 'IBEX/Utils.pm';
require 'IBEX/AUTH.pm';

#Locale specifc strings from the BerkeleyDB file 'lang.current' which is expected to be the current language.
#Similiar to the gettext() routine common in UNIX C programming.
#Three public methods: gettext(string_id), gettext_tmpl(string_id), init_language()
#with a call to init_language(), this package is now mod_perl safe
package IBEX::STRING_LOCALE;    #not an class instance

sub gettext {
  die "IBEX::STRING_LOCALE::gettext is not to be used anymore";
}

package IBEX::LIB40;

sub ibexinit {
  my @params = @_;
  my $USER = IBEX::AUTH::ibexinit(@params);

  
  my $DB = _openDB();
  
  no strict 'refs';
  my $pkg = scalar( caller() );
  ${$pkg . '::USER'} = $USER;  
  ${$pkg . '::DB'} = $DB;

  return wantarray ? ($USER, $DB) : $USER;
}

sub _openDB {
  my $dsn = IBEX::DB::get_dsn();

  my $db;
  for ( 1 .. 30 ) {    #retry/timeout connect
    $db = new Win32::ODBC( $dsn );
    last if $db;
    sleep( 1 );
  }

  IBEX::Utils::wlr('D') if !$db and $ENV{ 'REQUEST_METHOD' };

  return $db;
}

# All Subroutines are now located in IBEX\Utils.pm

#0: optional number of characters to return or 8
sub crand {
  &IBEX::Utils::crand;
}

#writes a DTFL (data write failure) record to the sitre specific dtfl.txt
#Parameters
# 0: SQL of statement that failed
# 1: Error text of failure
# 2: $ROOT (will try to be derived if empty)
# 3: $SITE site of failure (defaults to site 1)
#TESTS:
# lib40_dtfl.t
#
sub dtfl {
  &IBEX::Utils::dtfl;
}

#get $ROOT (should only be used under adverse circumstances since it uses new db connection)
#TESTS:
# lib40_get_root.t
sub get_root {
  &IBEX::Utils::get_root;
}

sub get_user_data {
  &IBEX::Utils::get_user_data;
}

sub multi_part_params {
  &IBEX::Utils::multi_part_params;
}

sub interface_params {
  &IBEX::Utils::interface_params;
}

sub get_params {
  &IBEX::Utils::get_params;
}

sub file_params {
  &IBEX::Utils::file_params;
}

sub grid_params {
  &IBEX::Utils::grid_params;
}

sub parse_params {
  &IBEX::Utils::parse_params;
}

1;