# Package:
#   IBEX::AUTH
#
# Purpose:
#   Static functions for authenticating into the application (i.e.
#   checking for a valid cookie).  NOT to be confused with IBEX::LOGON
#   (checking whether supplied credentials are valid).
#
# Notes:
#   The 'ath' table;
#     athkey    - The key generated in the setkey() method and used as the users cookie in the authenticate routine
#     usr       - the users 'num' value in the 'drs' table
#     ip        - the IP address of the computer issuing the http request
#     timestamp - The time of the setkey() operation or the last authenticate()
#     generic   - used to identify the login type/status
#                 'Y' - an active session with simultaneous logins allowed            
#                 'N' - an active session with simultaneous logins disabled
#                 'I' - a session made inactive when a user logs in multiple times when simultaneous logins are disabled
#
#   Timeout of sessions based on idle time and the users Timeout not being set to None ('A'):
#     The user session will get a type 'C' exception for 'No Cookie Found' after 24 hours if the cookie was removed
#     The user session will get a type 'N' exception for 'No session' after 24 hours if the cookie stil exists
#     The user session will get a type 'T' exception for 'Time out' after the session timeout from Admin -> Sites
#
# Methods:
#   authenticate
#   cleanup - For interfaces and TouchPoint
#   cookietype
#   get_cookie_name
#   ibexinit
#   logout
#   setcookie
#   _reset_globals
#
# Tests:   IBEX_AUTH.t
#

package IBEX::AUTH;
use IBEX::die_handler;
use IBEX::DB;
use IBEX::MasterPage;

use constant {
  COOKIE_NAME => 'seedG77a',
  ATH_LOOKUP  => "SELECT ath.*, drs.site,drs.short_date_fmt,drs.long_date_fmt,drs.timeout FROM ath, drs WHERE ath.usr=drs.num AND drs.status='A' AND drs.grid > '' AND ath.athkey=?",
  ATH_CLEANUP => 'DELETE FROM ath WHERE athkey=?',
  LOGOUT_CLEANUP => 'DELETE FROM ath WHERE athkey=? and ip=?',
  # from IBEX::Time - redefined here for performance reasons
  SECONDS_IN_DAY => 86400,
};

our $USER = 0;
our $USER_SITE = 0;
our $SHORT_DATE_FMT = undef;
our $LONG_DATE_FMT = undef;
our $GLPAGE;
our $MasterPage = IBEX::MasterPage->new();

#
# method: authenticate
#
# Parameters
#  0: database handle
#  1: Flag for ignore IP address check
#  2: suppress exception (wlr) if user not found
#     The $XCEPT parameters is used by interfaces that need to have a cookie and authenticate with a user of '0'.
#     If true, it is OK to NOT find a user ( Custom Interface / TouchPoint )
#  3: authentication mode (u = user cookie, c = password change, s = site)
# 
# Returns:
#  The user ID ( optionally, the user ID and site in a list )
#
sub authenticate {
  my $DB            = IBEX::DB->allocate( shift );
  my $ignore_ip     = shift;
  my $XCEPT         = shift;
  my $AMODE         = shift;
  my $AUTHUSER      = 0;
  my $AUTHUSER_SITE = 0;

  my $address = $ENV{ 'REMOTE_ADDR' };

  # Local hosts should ignore ip addresses to assist in debugging
  $ignore_ip = 1 if $address eq '127.0.0.1';

  my $cookie = $ENV{ 'HTTP_COOKIE' };
  if ( ! $cookie ) {
    # HTTP Cookie is missing
    IBEX::Utils::wlr( 'N' ) if ! $XCEPT;

  } elsif ( index( $cookie, IBEX::AUTH::get_cookie_name() . '=' ) == -1 ) {
    # Cookie authorization info  is missing
    IBEX::Utils::wlr( 'C' ) if ! $XCEPT;

  } else {
    # process the authorization
    my ( $t, $COOKIEKEY ) = IBEX::AUTH::cookietype();
    
    if ( $t eq 'u' || ( $AMODE eq 'c' && $t eq $AMODE ) ) {
      my $res = $DB->select_row( ATH_LOOKUP, $COOKIEKEY );

      $SHORT_DATE_FMT = $res->{'short_date_fmt'};
      $LONG_DATE_FMT = $res->{'long_date_fmt'};
      $AUTHUSER = $res->{ 'usr' };
      my $GEN = $ignore_ip ? 'Y' : $res->{ 'generic' };

      if ( $AUTHUSER > 0 ) {
        $AUTHUSER_SITE = $res->{ 'site' };

        my $org = $DB->select_row( 'SELECT timeout,loginto FROM org WHERE site=?', $AUTHUSER_SITE );

        # a new login for this user forced this session to expire ( set in setcookie() )
        if ( $GEN eq 'I' ) {
          $DB->execute(ATH_CLEANUP, $COOKIEKEY);
          IBEX::Utils::wlr( 'I' );
        }
      
        if ( $GEN ne 'Y' && $res->{ 'ip' } ne $address ) {
          # IP of cookie has changed (this can happen at certain load balancing sites)
          $DB->execute(ATH_CLEANUP, $COOKIEKEY);
          IBEX::Utils::wlr( 'B' );
        }

        my $idle_time = ( time() - $res->{ 'timestamp' } );

        # Excess idle time on the cookie (and no logins have occurred to delete expired cookies)
        if ( $idle_time > ( SECONDS_IN_DAY ) ) {
          $DB->execute(ATH_CLEANUP, $COOKIEKEY);
          IBEX::Utils::wlr( 'J' );
        }
        
       # Session timeout if required (it is stored in seconds with a max of 4 hours)
       # Note: pages that auto-refresh do authenticate() to update the 'timestamp' 
       if ( $res->{'timeout'} ne 'A' && $idle_time > $org->{'timeout'} ) {
          $DB->execute(ATH_CLEANUP, $COOKIEKEY);
          IBEX::Utils::wlr( 'T' );
        }
        
        # Valid user, refresh the cookie time
        $DB->execute( 'UPDATE ath SET timestamp=? WHERE athkey=?', time(), $COOKIEKEY );

      } elsif ( ! $XCEPT ) {
        # Process errors unless the interface exception is set

        # Cookie looks corrupted
        if ( length( $COOKIEKEY ) != 32 || $COOKIEKEY =~ /[^a-z0-9]/ ) {
          IBEX::Utils::wlr( 'L' );
          
        } elsif ( $res->{ 'ip' } ne $address ) {
          # the current request came from a different ip address
          IBEX::Utils::wlr( 'P' )
        
        } elsif ( $res->{ 'usr' } ) {
          # no user for the cookie in authorization table
          IBEX::Utils::wlr( 'N' );
          
        } else {
          # Some other unknown reason why we can't find the cookie
          IBEX::Utils::wlr( 'A' );
        }
      }

    } elsif ( ! $XCEPT ) {
      # We have site cookie, we didn't come from login (because of login link on
      # anon tracking board) or tracking board (prevent possible endless loop)...
      # re-locate to tracking board (might pull up anonymous tracking board)
      if ( $t eq 's' && $GLPAGE ne 'ibex23' && $GLPAGE ne 'index' ) {
        require IBEX::Utils;
        IBEX::Utils::loc( 'index.mpex' );
  
      # Invalid session type
      } else {
        IBEX::Utils::wlr( 'H' );
      }
    }
  }

  return wantarray() ? ( $AUTHUSER, $AUTHUSER_SITE ) : $AUTHUSER;
}

#
# Method:
#  cleanup
#
# Parameters:
#  0: database handle
#  1: User number in ath table (key in drs table)
#
# Returns:
#  None
#
sub cleanup {
  my $DB = IBEX::DB->allocate( shift );
  $DB->execute( "DELETE FROM ath WHERE usr = '$_[0]'" );
}

#
# Method:
#  cookietype
#
# Purpose:
#  Interrogate cookie, return sessiontype and cookie data
#  handles multiple cookies
#
# Parameters:
#  None
#
# Returns:
#  The session type or a list containing the session tye, cookie data and the default site
#
sub cookietype {
  my ( $SESSIONTYPE, $COOKIEDATA, $DEFAULTCOOK );
  my $cookie = $ENV{ 'HTTP_COOKIE' };
  $cookie =~ s/\;\s+/;/g;
  $cookie =~ s/^\s+//;
  $cookie =~ s/\s+$//;

  my $ibexcook = IBEX::AUTH::get_cookie_name();

  for my $item ( split( /;/, $cookie ) ) {
    if ( $item =~ /^default_site=(\d+)$/ai ) {
      $DEFAULTCOOK = $1;
    } elsif ( $item =~ /$ibexcook\=([usc])(.*)/i ) {
      $SESSIONTYPE = $1;
      $COOKIEDATA = $2;
    }
  }

  ( wantarray() )
    ? ( $SESSIONTYPE, $COOKIEDATA, $DEFAULTCOOK )
    : $SESSIONTYPE;
}

#
# Method:
#   get_cookie_name
#
# Parameters:
#   None
#
# Returns:
#   COOKIE_NAME
#
sub get_cookie_name { COOKIE_NAME; }

#
# Method:
#  ibexinit
#
# Parameters
#  0: Program name
#  1: Authentication mode (u = user cookie, c = password change, s = site)
#  2: suppress exception (wlr) if user not found
#  3: Ignore the IP address check in the ath table
#  4: hash reference of additional settings =>
#     use_dbi= use pure DBI for database access, $DB will be a DBI database handle
#     you must have done a 'use DBI' in the calling program prior to using this setting
#
# Returns:
#  user number or the list containing user number, DBI handle, DB handle, Master Page reference
#
sub ibexinit {

  _reset_globals();

  $GLPAGE = shift;
  my $AMODE     = shift;
  my $XCEPT     = shift;
  my $ignore_ip = shift;
  my $settings  = shift;

  my $DB = IBEX::DB::opendb_DBI();

  # Since Win32::ODBC will crash Apache under mod_perl, we have to open a DBI
  # handle under mod_perl.  Of course the calling application needs to be setup
  # to handle a DBI handle or use the IBEX::DB handle
  return unless $DB;
  my $wantarray = wantarray();
  my $idb = IBEX::DB->allocate( $DB );
  $MasterPage->renew('idb'=>$idb);

  # Special handling of ibex00 to prevent endless loop (ibex00 is error handle screen)
  if ( $GLPAGE eq 'ibex00' ){
    my $cookie = $ENV{ 'HTTP_COOKIE' };
    if ( !$cookie ) { return ( $wantarray ? ( 0, $DB, $idb, $MasterPage ) : 0 ); }
    my ( $type, $COOKIEKEY ) = cookietype();
    my $res = IBEX::DB::select_row($DB, "SELECT usr FROM ath WHERE athkey = ?", $COOKIEKEY);
    my $user = $res->{ 'usr' } or 0;
    $MasterPage->user($user);
    return ( $wantarray ? ( $user, $DB, $idb, $MasterPage ) : $user );
  }

  ($USER, $USER_SITE) = authenticate( $DB, $ignore_ip, $XCEPT, $AMODE );
  $MasterPage->user($USER);
  $MasterPage->site($USER_SITE);

  return ( $wantarray ? ( $USER, $DB, $idb, $MasterPage ) : $USER );
}

#
# Method:
#  logout
#
# Parameters:
#  0: ID that determines whether to do a simple return or to redirect to index.mpex
#
# Returns:
#  user number or the list containing user number, DBI handle, DB handle, Master Page reference
#
sub logout {
  my $ID     = shift;
  my $USER   = shift || $IBEX::AUTH::USER;
  
  my $DB     = IBEX::DB->allocate();
  my $cookie = $ENV{ 'HTTP_COOKIE' };
  my ( $res, $COOKIEVAL, $SITE, $DEPTVIEW, $OPTS, $MAXDEPTS );
  if ( $USER ) {
    $res = $DB->select_row( "SELECT site,deptview FROM drs WHERE num=$USER" );
    $SITE     = $res->{ 'site' };
    $DEPTVIEW = $res->{ 'deptview' };
    $res = $DB->select_row( "SELECT opts,maxdepts FROM org WHERE site=$SITE" );
    $OPTS     = $res->{ 'opts' };
    $MAXDEPTS = $res->{ 'maxdepts' };
  }
  
  foreach my $cky ( split( /\;/, $cookie ) ) {
    my ( $ckyn, $ckyv ) = split( /=/, $cky );
    $ckyn =~ s/^\s+//;
    $ckyv =~ s/^\s+//;
    $ckyv =~ s/\s+$//;
    if ( $ckyn =~ /^default_site/i ) {
      next;
    } elsif ( $ckyn eq IBEX::AUTH::get_cookie_name() ) {
      $COOKIEVAL = $ckyv;
    } else {
      print 'Set-Cookie: ' . $ckyn . '=0; expires=Friday, 01-May-98 23:12:40 GMT', "\n";
    }
  }

  my $deleted_rows;
  if ( $COOKIEVAL ) {
    $COOKIEVAL = substr( $COOKIEVAL, 1 );
    $DB->execute(LOGOUT_CLEANUP, $COOKIEVAL, $ENV{'REMOTE_ADDR'});
  }

  if ( $OPTS && substr( $OPTS, 37, 1 ) eq 'Y' ) {
    $SITE = $SITE . '|' . $DEPTVIEW if ( $MAXDEPTS > 1 );
    print 'Set-Cookie: ' . IBEX::AUTH::get_cookie_name() . '=s', $SITE, "\n";
  } else {
    print 'Set-Cookie: '
      . IBEX::AUTH::get_cookie_name()
      . '=0; expires=Friday, 01-May-98 23:12:40 GMT', "\n";
  }
  require IBEX::Utils;
  IBEX::Utils::loc('index.mpex') unless $ID eq 'S';
}

#
# Method:
#  setcookie
#
# Purpose:
#  Performs the following operations when a user logs in;
#  1) Remove all 'ath' cookies for aall users that have no activity for longer than 1 day
#     The primary reason for this is to remove cookies for users that close browers without logging out.
#  2) Mark any current users 'ath' cookies inactive for user based the users Site -> Simultaneous Logins
#  3) Create a cookie for a user.
#
# Parameters:
#  0: Cookie type
#  1: Cookie data
#  2: Generic flag (Y/N)
#
# Returns:
#  None
#
sub setcookie {
  my $DB = IBEX::DB->allocate();
  my $CookieType = $_[0] || 'u';
  
  if ( $CookieType eq 's' ) {
    my $cdata = $_[1];
    my ( $sesstype, $cookiedata ) = cookietype();
    $DB->execute( 'DELETE FROM ath WHERE athkey=?', $cookiedata ) if $sesstype eq 'c';
    return ( IBEX::AUTH::get_cookie_name() . '=s' . $cdata, '' );
  }
  
  if ( $CookieType eq 'u' || $CookieType eq 'c' ) {
    my $user     = $_[1];
    my $GENERIC  = ( $_[2] || 'N' );
    my $ip = $ENV{ REMOTE_ADDR } || '';
    
    # All cookies with 24 hours idle time are cleared. These would almost always be browser exits without logout.
    # Normal session timeouts are handled in the authenticate() method
    $DB->execute( 'DELETE FROM ath WHERE timestamp<?', ( time() - SECONDS_IN_DAY ) );

    # Mark cookies as forced logouts for this user if Site -> Simultaneous Login is not 'Yes'.
    # The authenticate() methed will use the generic status to inform the user of the forced logout.
    if ( $GENERIC ne 'Y' ) {
      $DB->execute( 'UPDATE ath SET generic=? WHERE usr=? AND ip<>?', 'I', $user, $ip );
    }
    
    my $redo_count = 100;
    require IBEX::Utils;
    while ( $redo_count-- ) {
      my $SessRand = IBEX::Utils::crand( 32 );
      my $Cookie = my $GLHAWK = IBEX::AUTH::get_cookie_name() . '=' . $CookieType . $SessRand;
      # Got a random session id collision (or database fail... but that's unlikely)
      if ( $DB->execute( 'INSERT INTO ATH VALUES(?,?,?,?,?)', $SessRand, $user, $ip, time(), $GENERIC ) ) {
        return ( $Cookie, $GLHAWK );
      }
    }
    die "Can not create unused random session id";
  }
  die "Invalid cookie creation type ($CookieType)";
}

#
# Method:
#  _reset_globals
#
# Purpose:
#  Reset certain package globals for this Perl interpreter
#
# Parameters:
#  None
#
# Returns:
#  None
#
sub _reset_globals {
  $USER               = 0;
  $USER_SITE          = 0;
  $SHORT_DATE_FMT     = undef;
  $LONG_DATE_FMT      = undef;

  # Set flag for wlr to decide if it should return xml or not (SDK and CCOW
  # files will need to set this flag to 1 for XML errors to print out)
  $IBEX::SDK::ret_xml = 0;
}

1;
