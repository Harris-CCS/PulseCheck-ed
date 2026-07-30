#modperl PerlPostReadRequestHandler
#deny_attack for Apache.
#
#This script examines the cookie and url of the request, determines when the last time that combination occured,
#If it happens too fast, too often... redirects request to static .htm file.
#The idea is that the server can withstand hitting the static file much more than hitting a CGI.
#Needless to say, this handler will not work with a client that does not listen to a redirect (i.e. probably most viruses).
#
#A similiar module written for WebSite Pro helps with stuck keys and abusive users who pound on the system.
#The timings referenced below in the TOOFAST_SEC constant were derived from some testing of actual application use.
#It is possible for an abusive user to methodically and consistently pound on the application yet in a time period greater than
#TOOFAST_SEC. This handler will not catch such an action.
#
#This handler can not trap a non-logged-in user.
#
#Configure httpd.conf with:
#PerlModule modules::deny_attack
#PerlPostReadRequestHandler modules::deny_attack

package apache_deny_attack
  ;    #place this handler in the Apache modules dir
use threads;
use threads::shared;
use Apache2::Const -compile => qw(REDIRECT OK M_GET M_POST DECLINED);
use Apache2::RequestRec ();
use APR::Table
  ; #when -c this script, you must have the Apache/bin directory in the path or be in that directory because this module needs the libaprutil.dll that lives there
use Apache2::Log;
use Apache2::Connection;
use Time::HiRes qw(gettimeofday tv_interval);
use DBI;
use warnings;
use strict;

#table to hold timing values
#this table will grow over time with each new user cookie it finds... but only within one child process.
#When Apache restarts the child process it should clear because you can't share variables across Perl interpreters.
#If multiple Apache child processes are started (some Apache configurations do this... depending on the platform)
#and requests are served from both, this module may be ineffective. Likewise, this module maybe ineffective in a load balanced
#environment where requests are being served from varying physical web servers.
#
#thread shared global container
#this module must be loaded EARLY in the apache startup in order for this shared data structure to be shared across threads
#use a PerlModule directive in the httpd.conf to load this module
#key: session cookie
#value: array reference holding previous values [seconds_timing,nanoseconds_timing,suspect_counter,url,# of times this cookie "caught",ip address]
our %db : shared;

use constant MAX_SUSPECT => 2
  ; #max number of times a cookie/url combo will be considered before crying foul (i.e. too many of same request in a row). Actually is MAX_SUSPECT + 1 before we kick them out.
use constant TOOFAST_SEC => .750;    #how fast is too fast?
use constant IBEX_COOKIE =>
  "seedG77a=u";    #unique signature of PulseCheck cookie
use constant PROGRAM_EXCEPTION_LIST => qw(ibex5f ibex5e)
  ; #a couple of programs legitimately need to make the same (POST) request more than once, damn exceptions
use constant TOOMANY_HTML =>
  '/toomany.htm';    #where to redirect attacks to
use constant LOG_MESSAGE => __PACKAGE__
  . " request overload detected at url %s from client address %s"
  ;                  #"gotcha" message

use constant IBEX_PERL_SCRIPT =>
  qr/\.(ibx|mpex)/;   #unique signature of PulseCheck application script

eval {
  require
    Apache2::Module; #this module will only run correctly under mod_perl
  if ( Apache2::Module::loaded( 'Apache2::Status' ) ) {
    Apache2::Status->menu_item(
                             'picis_deny_attack' => 'Picis Deny Attack',
                             \&status_menu_item );
  }
};

#this handler will be called once per request... hopefully we are not doing anything too expensive in here
#remember, return to DECLINED in order to remain transparent
sub handler {
  my $r = shift;     #Apache2::RequestRec object

  #if not GET or POST... skip
  if (    $r->method_number() != Apache2::Const::M_GET
       && $r->method_number() != Apache2::Const::M_POST )
  {
    return ( Apache2::Const::DECLINED );
  }

  my $cookie : shared = $r->headers_in->get( 'Cookie' );
  if ( !$cookie || index( $cookie, IBEX_COOKIE ) == -1 ) {
    return ( Apache2::Const::DECLINED );
  }                  #no user cookie... skip

  my $url : shared = $r->unparsed_uri();
  if ( $url !~ IBEX_PERL_SCRIPT ) {
    return ( Apache2::Const::DECLINED );
  }                  #not a Perl script... skip
  if ( $url ) {
    if ( grep { index( $url, $_ ) > -1 } PROGRAM_EXCEPTION_LIST ) {
      return ( Apache2::Const::DECLINED );
    }                #url on program exception list... skip
  }

  #	this request info
  my $this_sec : shared;
  my $this_nanosec : shared;
  ( $this_sec, $this_nanosec ) = gettimeofday();

  #previous request info
  my $prev_sec                 = 0;
  my $prev_nanosec             = 0;
  my $prev_counter : shared    = 0;
  my $prev_deny_catch : shared = 0;
  my $ip : shared              = $r->connection->remote_ip;

  my $deny = 0;
  my $diff = 0;

LOCK_BLOCK: {

    #setup some stuff
    my $prev_url;
    my $prev_ref_to_timings;
    my @store_timings : shared =
      ( undef, undef, undef, undef, undef, undef );
    my $store_ref_to_timings : shared = \@store_timings;

    lock %db
      ; #lock the whole table for searching... this COULD block... start as late as possible; stop as early as possible

    $prev_ref_to_timings = $db{ $cookie };
    if ( ref( $prev_ref_to_timings ) eq 'ARRAY' ) {
      (
        $prev_sec, $prev_nanosec, $prev_counter, $prev_url,
        $prev_deny_catch
      ) = @{ $prev_ref_to_timings };
    }

    #evaluate timings
    if ( $prev_sec && $prev_url eq $url && $url )
    { #same url as last time, and we have a url, and we've been here before
      $diff = tv_interval( [ $prev_sec, $prev_nanosec ],
                           [ $this_sec, $this_nanosec ] )
        ;    #when were we last here?
      if ( $diff < TOOFAST_SEC ) {    #suspect
        if ( $prev_counter > MAX_SUSPECT )
        {                             #already too many suspects... deny
          $prev_deny_catch++;
          $deny = 1;
#### need to store deny_catch					last LOCK_BLOCK;	#don't bother storing; unlock things ASAP
        }
        else {    #suspect... increment the suspect count
          $prev_counter++;
        }
      }
      else {   #$diff longer this time... not a suspect; reset suspicion
        $prev_counter = 0;
      }
    }
    else
    { #never been here before or different consecuative url, not a suspect; reset suspicion
       #yes, if you pound on two different urls... this will not catch you
      $prev_counter = 0;
    }

    @store_timings = (
                       $this_sec, $this_nanosec, $prev_counter, $url,
                       $prev_deny_catch, $ip
                     );
    $db{ $cookie } = $store_ref_to_timings;
  }    #end LOCK_BLOCK

  ###warn(__PACKAGE__ . " uniq: $uniq   url: $url   prev_sec: $prev_sec   prev_nanosec: $prev_nanosec   prev_counter: $prev_counter   diff: $diff");

  if ( $deny ) {    #redirect to warning .htm file
    $r->log->crit( sprintf( LOG_MESSAGE, $url, $ip ) )
      ;             #log to Apache error.log as [error]
    $r->method( 'GET' );
    $r->method_number( Apache2::Const::M_GET );
    $r->headers_out->set( 'Location' => TOOMANY_HTML );
    return ( Apache2::Const::REDIRECT );
  }
  else {            #all is fine, remain transparent
    return ( Apache2::Const::DECLINED );
  }
}

sub status_menu_item {
  my ( $r, $q ) = @_;
  my @output = (
    '<link rel="stylesheet" type="text/css" media="all" href="/display01.css" /><P>'
  );
  my %current;
  my $db = IBEX::DB::opendb_DBI();
  {                 #lock block
    lock %db;
    my ( $cookie, $watch_data );
    while ( ( ( $cookie, $watch_data ) = each %db ) ) {
      $current{ $cookie } = {
                              num_suspect => $watch_data->[2],
                              last_url    => $watch_data->[3],
                              num_caught  => $watch_data->[4],
                              last_time   => $watch_data->[0],
                              ip          => $watch_data->[5]
                            };
    }
  }    #end lock block
  push( @output,
        '<TABLE CLASS="grid"><TR CLASS="grid_header"><TH>User/Cookie</TH><TH># Deny attacks</TH><TH>Last URL</TH><TH># suspects</TH><TH>Last request time</TH><TH>IP Address</TH></TR>'
      );
  my $count    = 0;
  my $denys    = 0;
  my $suspects = 0;
  foreach my $acookie ( keys( %current ) ) {
    push( @output, '<TR CLASS="data_row', ( $count++ % 2 ), '">' );
    push( @output,
          '<TD CLASS="grid">',
          _to_user( $db, $acookie ), '</TD>' );
    push( @output,
          '<TD CLASS="grid_num">',
          $current{ $acookie }->{ 'num_caught' }, '</TD>' );
    $denys += $current{ $acookie }->{ 'num_caught' };
    push( @output,
          '<TD CLASS="grid">',
          $current{ $acookie }->{ 'last_url' }, '</TD>' );
    push( @output,
          '<TD CLASS="grid_num">',
          $current{ $acookie }->{ 'num_suspect' }, '</TD>' );
    $suspects += $current{ $acookie }->{ 'num_suspect' };
    push( @output,
          '<TD CLASS="grid">',
          scalar( localtime( $current{ $acookie }->{ 'last_time' } ) ),
          '</TD>' );
    push( @output,
          '<TD CLASS="grid">',
          $current{ $acookie }->{ 'ip' }, '</TD>' );
    push( @output, '</TR>' );
  }
  push( @output,
    '<TR CLASS="grid_footer"><TD CLASS="grid_num">',
    $count,
    '</TD><TD CLASS="grid_num">',
    $denys,
    '</TD><TD CLASS="grid">&nbsp;</TD><TD class="grid_num">',
    $suspects,
    '</TD><TD class="grid">&nbsp;</TD><TD class="grid">&nbsp;</TD></TR>'
  );
  push( @output, '</TABLE>' );
  $db->disconnect();
  \@output;
}

sub _to_user {
  require lib40;
  my ( $db, $cookie ) = @_;
  $ENV{ 'HTTP_COOKIE' } = $cookie;
  my ( $type, $key ) = IBEX::AUTH::cookietype();
  my $res = $db->selectrow_arrayref(
    "SELECT drs.last,drs.first,drs.num FROM ath,drs WHERE ath.usr = drs.num AND ath.athkey='$key' "
  );
  if ( $res && $res->[2] ) {
    join( ' ', @{ $res } );
  }
  else {
    $cookie;
  }
}

1;
