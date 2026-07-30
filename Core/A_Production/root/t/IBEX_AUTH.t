# Tests IBEX::AUTH package functions

BEGIN {
  *CORE::GLOBAL::exit = sub { };
}

use strict;

use Test::More  'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::Time');
use_ok('IBEX::DB');
use_ok('TestMethods');

my ($cookie, $testcookie, %user_data);
my ($cookie1_key, $cookie2_key, $cookie3_key );
my ($Cookie, $GLHAWK);
my ($type, $COOKIEKEY);
my ($session_type, $cookie_data);

my $DB = IBEX::DB->create();
ok ( $DB, "Database handle created" );

my $ORG = $DB->select_row("SELECT opts,maxdepts,timeout FROM org WHERE site=255");
my $OPTS = $ORG->{'opts'};
substr($OPTS, 37, 1, 'Y');

my $sql = "SELECT * FROM drs WHERE site=255 AND init='AUTH'";
my $user_data = $DB->select_row($sql);
if ( ! $user_data->{'num'} ) {
  $user_data = $DB->select_row('SELECT * FROM drs');
  delete $user_data->{'num'};
  $user_data->{'site'} = 255;
  $user_data->{'last'} = 'IBEX::AUTH';
  $user_data->{'first'} = 'Test';
  $user_data->{'init'}  = 'AUTH';
  $user_data->{'loginid'} = 'TEST::AUTH';
  $user_data->{'status'} = 'A';
  $user_data->{'type'} = 'A';
  $user_data->{'grid'} = 'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWXWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWXWWXXXXXXXXXXXXXXXX';
$DB->execute( "INSERT INTO drs (".join ( ',', keys %{$user_data} ).") VALUES ('".join ( "','", values %{$user_data} )."')" );
  $user_data = $DB->select_row($sql);
}
if ( ! $user_data->{'num'} ) {
  ok ( 0, "No User" );
}

# Check to see that the cookie name is returned
my $cookie_name = IBEX::AUTH::get_cookie_name();
ok ( $cookie_name eq 'seedG77a', "cookie_name = '$cookie_name' - expected 'seedG77a'" );

# Check cookietype() for returned sessiontype and cookie data
foreach ( '', $cookie_name.'=', $cookie_name.'='.'x123' ) {
  $ENV{'HTTP_COOKIE'} = $_;
  ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  ok ( $session_type eq '', "session_type ($session_type)" );
  ok ( $cookie_data eq '', "cookie_data ($cookie_data)" );
}

foreach ( 's255', 'u'.$user_data->{'num'}, 'c'.$user_data->{'num'} ) {
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='.$_;
  my $test_session = substr($_,0,1);
  my $test_cookie  = substr($_,1);
  my ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  ok ( $session_type eq $test_session, "session_type ($session_type)" );
  ok ( $cookie_data eq $test_cookie, "cookie_data ($cookie_data)" );
}

$ENV{'HTTP_COOKIE'} .= ';default_site=255;WTF';
my ( $session_type, $cookie_data, $site ) = IBEX::AUTH::cookietype();
is ( $session_type, 'c', 'default_site: session_type ok');
is ( $cookie_data, $user_data->{'num'}, 'default_site: cookie_data ok');
is ( $site, 255, 'default_site: site value ok');
$ENV{'HTTP_COOKIE'} = 'default_site=123123;WTF';
my ( $session_type, $cookie_data, $site ) = IBEX::AUTH::cookietype();
is ( $session_type, undef, 'default_site: session_type ok');
is ( $cookie_data, undef, 'default_site: cookie_data ok');
is ( $site, '123123', 'default_site: site value ok');

my $session_type = IBEX::AUTH::cookietype();

$ENV{'HTTP_COOKIE'} = '' ;

# Test the setcookie functions using the site (s) option
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('s', 255 );
$cookie = substr($Cookie,length($cookie_name)+1);
ok ( substr($Cookie,0,length($cookie_name)+1) eq $cookie_name.'=', "Type 's' cookie returned OK" );
ok ( $cookie eq 's255', "Cookie value ($cookie)" );
ok ( $GLHAWK eq '', "GLHAWK = '$GLHAWK'" );
( $type, $COOKIEKEY ) = IBEX::AUTH::cookietype();
ok ( $type eq '', "cookietype type ($type)" );

# Test the setcookie functions using the user (u) option
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
my $u_cookie = substr($Cookie,length($cookie_name)+2);
ok ( $ENV{'HTTP_COOKIE'} eq '', 'HTTP_COOKIE ('.$ENV{'HTTP_COOKIE'}.')' );
ok ( substr($Cookie,length($cookie_name)+1,1) eq 'u', 'Cookie type (u)' );
ok ( substr($Cookie,0,length($cookie_name)+1) eq $cookie_name.'=', "Type 'u' cookie returned OK" );
ok ( $GLHAWK eq $Cookie, "GLHAWK eq Cookie" );
my $res = $DB->select_row("SELECT * FROM ath WHERE athkey='$u_cookie'");
my $ucoookie - $res->{'athkey'};
ok ( $res->{'usr'} eq $user_data->{'num'}, 'DB ath user OK ' );
ok ( $res->{'generic'} eq 'N',  'DB generic ('.$res->{'generic'}.')' );

# Test the setcookie functions using the (c) option
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('c', $user_data->{'num'}, 'N' );
my $c_cookie = substr($Cookie,length($cookie_name)+2);
ok ( substr($Cookie,length($cookie_name)+1,1) eq 'c', 'Cookie type (s)' );
ok ( substr($Cookie,0,length($cookie_name)+1) eq $cookie_name.'=', "Type 'c' ookie returned OK" );
ok ( $GLHAWK eq $Cookie, "GLHAWK eq Cookie" );
$res = $DB->select_row( "SELECT * FROM ath WHERE athkey='$c_cookie'" );
ok ( $res->{'usr'} eq $user_data->{'num'}, 'DB ath user OK' );
ok ( $res->{'generic'} eq 'N',  'DB generic ('.$res->{'generic'}.')' );

ok ( $u_cookie ne $c_cookie, 'Type (u) cookie is different from type (s) cookie' );

# Test the the setcookie function using the (s) option for retaining the type (u) cookie
$ENV{'HTTP_COOKIE'} = $cookie_name.'=u'.$u_cookie ;
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('s', $u_cookie, 'N' );
my $res = $DB->select_row("SELECT * FROM ath WHERE athkey='$u_cookie'");
ok ( $res->{'usr'} eq $user_data->{'num'}, 'ucoo OK ' );

# Test the the setcookie function using the (s) option for clearing the type (c) cookie
$ENV{'HTTP_COOKIE'} = $cookie_name.'=c'.$c_cookie ;
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('s', $c_cookie, 'N' );
my $res = $DB->select_row("SELECT * FROM ath WHERE athkey='$c_cookie'");
ok ( ! exists $res->{'usr'}, 'DB ath user OK ' );

# Clear the 'ath' table for the test user
$DB->execute( "DELETE FROM ath WHERE usr='$user_data->{num}'" );
ok ( ! $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}'")->{'usr'}, 'DB cleared for test user' );

my $out = redirect_stdout();

# Verify operations using the XCEPT
for ( 's', 'u', 'c' ) {
  $ENV{'HTTP_COOKIE'} = '';
  ok ( IBEX::AUTH::authenticate($DB,0,0,$_) eq 0, "Type $_: authentication with no HTTP_COOKIE and XCEPT not set" );
  is ( last_location($out), 'N', "Type $_: Proper ibex00 redirect with no HTTP_COOKIE and XCEPT not set" );
  ok ( IBEX::AUTH::authenticate($DB,0,1,$_) eq 0 , "Type $_: authentication with no HTTP_COOKIE and XCEPT set" );
  is(last_location($out), '', "Type $_: No ibex00 redirect with no HTTP_COOKIE and XCEPT set" );
  $ENV{'HTTP_COOKIE'} = 'xxxx=1;';
  ok ( IBEX::AUTH::authenticate($DB,0,0,$_) eq 0, "Type $_:authentication with bad HTTP_COOKIE and XCEPT not set" );
  is(last_location($out), 'C', "Type $_: Proper ibex00 redirect with bad HTTP_COOKIE and XCEPT not set" );
  ok ( IBEX::AUTH::authenticate($DB,0,1,$_) eq 0, "Type $_: authentication with bad HTTP_COOKIE and XCEPT set" );
  is(last_location($out), '', "Type $_: No ibex00 redirect with bad HTTP_COOKIE and XCEPT set" );
}

foreach ( 'u', 'c' ) {
  sleep(1);
    
  # Check 'ath' entries when GENERIC='N'
  $ENV{'REMOTE_ADDR'} = '1.2.3.4';
  ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $cookie1_key = substr($Cookie,index($Cookie,'=')+2);
  is ( $DB->select_row( "SELECT * FROM ath WHERE athkey='$cookie1_key'" )->{'generic'}, 'N', "Cookie 1 created when generic='N'" );
  # Check the retain of 'ath' entries when GENERIC='N' for the same remote IP
  my ( $Cookie2, $GLHAWK2 ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $cookie2_key = substr($Cookie2,index($Cookie2,'=')+2);
  ok ( $DB->select_row( "SELECT * FROM ath WHERE athkey='$cookie2_key'" )->{'generic'} eq 'N', "Cookie 2 created on same IP when generic='N'" );
  ok ( $DB->select_row( "SELECT * FROM ath WHERE athkey='$cookie1_key'" )->{'generic'} eq 'N', "Cookie 1 kept when generic='N'" );
  # Check the disable of 'ath' entries when GENERIC='N' for different remote IP
  $ENV{'REMOTE_ADDR'} = '4.3.2.1';
  my ( $Cookie3, $GLHAWK2 ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $cookie3_key = substr($Cookie3,index($Cookie3,'=')+2);
  ok ( $DB->select_row( "SELECT * FROM ath WHERE athkey='$cookie3_key'" )->{'generic'} eq 'N', "Cookie 3 created on new IP when generic='N'" );
  ok ( $DB->select_row( "SELECT * FROM ath WHERE athkey='$cookie2_key'" )->{'generic'} eq 'I', "Cookie 2 inactivated on other IP when generic='N'" );
  ok ( $DB->select_row( "SELECT * FROM ath WHERE athkey='$cookie1_key'" )->{'generic'} eq 'I', "Cookie 1 inactivated on other when generic='N'" );

  $ENV{'REMOTE_ADDR'} = '1.2.3.4';
  $ENV{'HTTP_COOKIE'} = $cookie_name . '=' . $_ . $cookie1_key;
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), 'I', "Cookie 1 rejected when generic='N'" );

  $ENV{'HTTP_COOKIE'} = $cookie_name . '=' . $_ . $cookie2_key;
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), 'I', "Cookie 2 rejected when generic='N'" );
  
  $ENV{'REMOTE_ADDR'} = '4.3.2.1';
  $ENV{'HTTP_COOKIE'} = $cookie_name . '=' . $_ . $cookie3_key;
  is ( IBEX::AUTH::authenticate($DB,0,0,$_), $user_data->{'num'}, "Cookie 3 accepted when generic='N'" );

  $ENV{'REMOTE_ADDR'} = '1.2.3.4';
  $ENV{'HTTP_COOKIE'} = $cookie_name . '=' . $_ . $cookie3_key;
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), 'B', "Cookie 3 changed IP when generic='N'" );
  

   # Check the Delete of 'ath'  entries when setting a type 's' cookie
  ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
  ok ( $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}'" )->{'usr'}, 'Cookie stored for test user' );
  ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  ok ( $session_type eq $_, "session_type ($_)" );
  ok ( $cookie_data, "cookie_data ($cookie_data)" );
  ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('s', 255 );
  $res = $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}'" );
  if ( $_ eq 's' ) {
    ok ( ! $res->{'usr'}, "Type '$_' cookie removed on set of type 's'" );
  } else {
    ok ( $res->{'usr'}, "Type '$_' cookie kept on set of type 's'" );
  }


  # Check the retain of 'ath' entries when GENERIC='Y'
  ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'Y' );
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
  ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  $DB->execute( "UPDATE ath SET ip='0.0.0.0' WHERE athkey='$cookie_data'" );
  my ( $Cookie2, $GLHAWK2 ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'Y' );
  ok ( $DB->select_row("SELECT * FROM ath WHERE athkey='$cookie_data'")->{'usr'}, "Cookie retained until timeout when generic='Y'" );

  # Check the Delete of 'ath' entries on timeout
  $DB->execute ( "UPDATE ath SET timestamp='".(time()- (IBEX::Time::SECONDS_IN_DAY()-60))."' WHERE usr='$user_data->{num}'" );
  ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
  ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  ok ( $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}' AND athkey<>'$cookie_data'" )->{'usr'},
       'Old Cookies retained when nearing timeout' );
  $DB->execute( "UPDATE ath SET timestamp='".(time()-((IBEX::Time::SECONDS_IN_DAY()*2)+1))."' WHERE usr='$user_data->{num}'" );
  ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
  ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  ok ( ! $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}' AND athkey<>'$cookie_data'" )->{'usr'},
       'Old Cookies deleted when past timeout' );

}

# Verify the 'cleanup' function
IBEX::AUTH::cleanup($DB,$user_data->{'num'});
ok ( ! $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}'" )->{'usr'}, 'Cleanup operation' );

# Verify the 'authenticate' function
my %expected = (
  's' => ['', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex', 'index.mpex'],
  'u' => ['', '', 'B', 'P', 'P', 'T', 'T', '', 'P', 'L', 'L', 'L', 'P'],
  'c' => ['', '', 'B', 'A', 'A', 'T', 'T', '', 'A', 'L', 'L', 'L', 'A'],
);

#foreach ( 's', 'u', 'c' ) {
foreach ( 'u', 'c' ) {
  my $c = 0;
  $DB->execute ( 'DELETE FROM ath WHERE usr=?', $user_data->{'num'} );
  my ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'N' );
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='. substr($Cookie,index($Cookie,'=')+1);
  ( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
  my $res = $DB->select_row( 'SELECT * FROM ath WHERE athkey=?', $cookie_data );
  if ($_ ne 's') {
    ok ( $res->{'usr'}, "Type '$_' auth entry created" );
  } else {
    ok ( ! $res->{'usr'}, "Type '$_' auth entry not created" );
  }
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $c++;
  IBEX::AUTH::authenticate($DB,0,0,$_);
  my $res = $DB->select_row( 'SELECT * FROM ath WHERE athkey=?', $cookie_data );
  if ( $_ ne 's' ) {
    ok ( $res->{'usr'}, "Type '$_' auth entry created" );
  } else {
    ok ( ! $res->{'usr'}, "Type '$_' auth entry not created" );
  }
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $c++;
  $ENV{'REMOTE_ADDR'} = ($_ eq 'u' ? 'A' : '');
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $ENV{'HTTP_COOKIE'} = $cookie_name.'='. substr($Cookie,index($Cookie,'=')+1);
  my $res = $DB->select_row( "SELECT TOP 1 * FROM ath WHERE usr='$user_data->{num}' ORDER BY timestamp DESC" );
  $DB->execute("UPDATE ath SET ip='WTF',generic='Y' WHERE timestamp=?", $res->{'timestamp'});
  IBEX::AUTH::authenticate($DB,0,0,$_);
  $c++;
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  my $res = $DB->select_row( "SELECT TOP 1 * FROM ath WHERE usr='$user_data->{num}' ORDER BY timestamp DESC" );
  my $new_time = ($res->{'timestamp'} - IBEX::Time::SECONDS_IN_DAY()) - 60;
  $DB->execute("UPDATE ath SET timestamp='$new_time' WHERE timestamp=?", $res->{'timestamp'});
  IBEX::AUTH::authenticate($DB,0,0,$_);
  $c++;
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  for my $to ( 'N', 'Y', 'A' ) {
    my ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie($_, $user_data->{'num'}, 'Y' );
    $ENV{'HTTP_COOKIE'} = $cookie_name.'='. substr($Cookie,index($Cookie,'=')+1);
    my $res = $DB->select_row( "SELECT TOP 1 * FROM ath WHERE usr='$user_data->{num}' ORDER BY timestamp DESC" );
    my $new_time = ($res->{'timestamp'} - $ORG->{'timeout'}) - 60;
    $DB->execute("UPDATE ath SET ip='WTF', generic='Y', timestamp='$new_time' WHERE timestamp=?", $res->{'timestamp'});
    $DB->execute ( 'UPDATE drs SET timeout=? where num=?', $to, $user_data->{num} );
    IBEX::AUTH::authenticate($DB,0,($_ eq 'u') ? 1 : 0,$_);
    $c++;
    is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");
    my $res = $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}' ORDER BY timestamp DESC" );
    if ( $to eq 'A' ) {
      ok ( $res->{'usr'}, 'cookie exists on timeout with setting of None OK' );
    } else {
      ok ( ! $res->{'usr'}, 'cookie deleted on timeout with setting not None OK' );
    }
  }
  $DB->execute ( 'DELETE FROM ath WHERE usr=?', $user_data->{'num'} );

  if ($_ eq 'c') {
    my @change;
    my $sql = "SELECT * FROM ath WHERE usr=?";
    while(my $res = $DB->select_rows($sql, $user_data->{'num'})) {
      push(@change, $res);
    }
    foreach(0..5) {
      $DB->execute("INSERT INTO ath VALUES('" . substr($change[0]->{'athkey'}, 0, -1) . $_ . "', '$change[0]->{'usr'}', 'B', '$change[0]->{'timestamp'}', '$change[0]->{'generic'}')");
    }
  }

  $c++;
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $c++;
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='. $_ . substr($Cookie,index($Cookie,'=')+1);
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $c++;
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='. $_ . substr($Cookie,index($Cookie,'=')+2) . '!';
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $c++;
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='. $_ . substr($Cookie,index($Cookie,'=')+3) . '!';
  IBEX::AUTH::authenticate($DB,0,0,$_);
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");

  $c++;
  $DB->execute("UPDATE ath SET usr=9999 WHERE usr=?", $user_data->{'num'});
  $ENV{'HTTP_COOKIE'} = $cookie_name.'='. substr($Cookie,index($Cookie,'=')+1);
  IBEX::AUTH::authenticate($DB,0,0,$_);
  $DB->execute("UPDATE ath SET usr=? WHERE usr=9999", $user_data->{'num'});
  is(last_location($out), $expected{$_}->[$c], "Got expected ibex00 redirect $c");
}

# Verify interfaces authentication with a '0' user
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('', 0, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
ok ( IBEX::AUTH::authenticate($DB,1,1,'s') == 0, "Type 's' authentication" );
is(last_location($out), '', "No ibex00 redirect");
ok ( IBEX::AUTH::authenticate($DB,1,1,'u') == 0, "Type 'u' authentication" );
is(last_location($out), '', "No ibex00 redirect");
ok ( IBEX::AUTH::authenticate($DB,1,1,'c') == 0, "Type 'c' authentication" );
is(last_location($out), '', "No ibex00 redirect");

my ($user, $db, $idb ) = IBEX::AUTH::ibexinit();
ok ( ! $user, "'Ibexinit()' - No Parms : User=$user" );
ok ( $db, "'Ibexinit()' - No Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - No Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','u',1);
ok ( ! $user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

# Verify operation when no session type speciified
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('', $user_data->{'num'}, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
( $session_type, $cookie_data ) = IBEX::AUTH::cookietype();
ok ( IBEX::AUTH::authenticate($DB,1,1,'s') eq $user_data->{'num'}, "Type 's' authentication" );
ok ( IBEX::AUTH::authenticate($DB,1,1,'u') eq $user_data->{'num'}, "Type 'u' authentication" );
ok ( IBEX::AUTH::authenticate($DB,1,1,'c') eq $user_data->{'num'}, "Type 'c' authentication" );

my ($user, $db, $idb ) = IBEX::AUTH::ibexinit();
ok ( $user, "'Ibexinit()' - No Parms : User=$user" );
ok ( $db, "'Ibexinit()' - No Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - No Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','u',1);
ok ( $user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

$user = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','u',1);

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','c',1);
ok ( $user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','s',1);
ok ( $user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

$ENV{'HTTP_COOKIE'} = '';
($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','u',1);
ok ( ! $user, "'ibexinit()' - with Parms : User=$user" );
ok ( $db, "'ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'ibexinit()' - with Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','c',1);
ok ( !$user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','s',1);
ok ( !$user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

$ENV{ 'REMOTE_ADDR' } = '127.0.0.1';
($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','s',1);
ok ( !$user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('lib40_AUTH_package.t','s',1, 1);
ok ( !$user, "'Ibexinit()' - with Parms : User=$user" );
ok ( $db, "'Ibexinit()' - with Parms : Database Set" );
ok ( $idb, "'Ibexinit()' - with Parms : Idb Set" );

($user, $db, $idb ) = IBEX::AUTH::ibexinit('ibex00','s',1, 1);

$user = IBEX::AUTH::ibexinit('ibex00','s',1, 1);

$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
($user, $db, $idb ) = IBEX::AUTH::ibexinit('ibex00','s',1, 1);

$user = IBEX::AUTH::ibexinit('ibex00','s',1, 1);

( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
$user = IBEX::AUTH::ibexinit('ibex00','s',1, 1);

$DB->execute( "DELETE FROM ath WHERE usr='$user_data->{num}'" );
ok ( ! $DB->select_row( "SELECT * FROM ath WHERE usr='$user_data->{num}'")->{'usr'}, 'DB cleared for test user' );

( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
IBEX::AUTH::logout('S');

( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
IBEX::AUTH::logout();

$ENV{'HTTP_COOKIE'} = 'default_site=255';
IBEX::AUTH::logout();

$ENV{'HTTP_COOKIE'} = 'WTF=255';
IBEX::AUTH::logout();

$IBEX::AUTH::USER = $user_data->{'num'};
$DB->execute("UPDATE org SET opts='$OPTS', maxdepts=1 WHERE site=255");
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
IBEX::AUTH::logout(undef, $user_data->{'num'});

$IBEX::AUTH::USER = $user_data->{'num'};
$DB->execute("UPDATE org SET opts='$OPTS', maxdepts=2 WHERE site=255");
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
IBEX::AUTH::logout(undef, $user_data->{'num'});

substr($OPTS, 37, 1, 'N');
$DB->execute("UPDATE org SET opts='$OPTS', maxdepts=1 WHERE site=255");
( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'N' );
$ENV{'HTTP_COOKIE'} = $cookie_name.'='.substr($Cookie,index($Cookie,'=')+1);
IBEX::AUTH::logout();

$DB->execute("UPDATE org SET opts='$ORG->{'opts'}', maxdepts=$ORG->{'maxdepts'} WHERE site=255");

eval { ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('d', $user_data->{'num'}, 'N' ); };
is ( substr ( $@, 0,32 ), 'Invalid cookie creation type (d)', 'Invalid cookie creation type (d) detected' );

for ( 0 .. 99 ) {
  srand ( 1 );
  eval { ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'Y' ); };
  is ( substr ( $@, 0,32 ), '', "cookie created ok ($_)" );
}
srand ( 1 );
eval { ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'Y' ); };
is ( substr ( $@, 0,39 ), 'Can not create unused random session id', "Can not create unused random session id  (100)" );

$DB->execute( "DELETE FROM ath WHERE usr='$user_data->{num}'" );

for ( 0 .. 999 ) {
  eval { ( $Cookie, $GLHAWK ) = IBEX::AUTH::setcookie('u', $user_data->{'num'}, 'Y' ); };
}
$res = $DB->select_row( "SELECT count(usr) as entries FROM ath WHERE usr='$user_data->{num}'" );
ok ( $res->{'entries'} == 1000, 'Always created session id' );
$DB->execute( 'DELETE FROM ath WHERE usr IN ( ?, ? )', 0, $user_data->{num} );

sub last_location {
  my $out = shift;

  my @parts = split(/\n/, ${$out});
  ${$out} = '';
  if ($parts[-1] =~ /Location:\s*(.+)$/) {
    my $loc = $1;
    if ($loc =~ /ibex00/ && $loc =~ /t=([A-Z])/) {
      return $1;
    }
    return $loc;
  } else {
    return '';
  }
}
