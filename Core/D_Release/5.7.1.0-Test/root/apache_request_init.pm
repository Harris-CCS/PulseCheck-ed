#request init installed as an Apache mod_perl PerlPostReadRequestHandler
#We can do things here that need done exactly once per request BEFORE the
#request has been processed.
#
#We don't want to do something too complicated because this request MIGHT be
#an internal redirect
#
#The main purpose of this script is to chdir() to the doc root (if necessary)
#and
#reset global user possibly left over from previous request
#
#installed in httpd.conf as:
#	PerlPostReadRequestHandler apache_request_init
package apache_request_init;
use Apache2::RequestRec;
use Apache2::RequestUtil;
use Apache2::Log;
use Apache2::Const -compile => qw(:log OK DECLINED);
use APR::Const -compile     => qw(:error SUCCESS);
use APR::Pool ();
use Apache2::MPM;
use APR::OS ();
use Cwd;
use threads;
use threads::shared;
use Time::HiRes qw(gettimeofday tv_interval);

use strict;
use constant MAX_REQUEST_HISTORY => 50;
use constant POST_CHARACTER =>
  '^'; #character in query_string that means that the request was a POST
use constant PROGRAM_PATTERN    => qr/\.(ibx|mpex)$/;
use constant TRACK_TIME_ENABLED => 1;

eval {
  require
    Apache2::Module; #this module will only run correctly under mod_perl
  if ( Apache2::Module::loaded( 'Apache2::Status' ) ) {
    Apache2::Status->menu_item(
                      'picis_exec_watcher' => 'Picis Execution Watcher',
                      \&status_menu_item );
    Apache2::Status->menu_item(
                                'picis_exec_watcher_extended' =>
                                  'Picis Execution Watcher (extended)',
                                \&extended_status_menu_item
                              );
  }
};

our %processes : shared
  ; #thread shared table (YOU HAVE TO LOAD THIS MODULE EARLY in Apache to get this to work across threads... i.e. PerlModule directive)
our $processes_reset :
  shared;    #store when %processes gets reset back to zero

sub handler {
  my $r       = shift;
  my $docroot = $r->document_root();

#chdir() if process NOT running in document root ($ROOT\root)
#we have to do this because mod_perl 2 scripts do not chdir() to the script directory like they used to in mod_perl 1
#(and thereby mimicking CGI environment)
#as mentioned in the documentation a chdir() is a PROCESS command and will change the cwd of all threads running
#in the same process. This seems to be OK though.
  if ( index( cwd(), $docroot ) == -1 ) {
    $r->log->info( "apache_request_init: chdir() to $docroot" );
    eval { chdir( $docroot ); };
    if ( $@ ) {
      $r->log->crit(
        "apache_request_init: FAIL chdir() to $docroot. OS error: $!. The application will not function properly"
      );
    }
  }
  $^T = $r->request_time()
    ; #reset this variable to current time because -M, -A, and -C file tests use it to determine age
  $IBEX::AUTH::USER = 0
    ; #reset global user at start of each request to overcome possible user id corruption

  if ( TRACK_TIME_ENABLED ) {
    my $m   = $r->method();
    my $uri = $r->uri();
    if (    ( $m eq 'GET' || $m eq 'POST' )
         && ( $uri =~ PROGRAM_PATTERN || $uri eq '/' ) )
    {

#the main execution of the cleanup handler will occur AFTER the client has already been disconnected.
#The Perl thread will continue to work. So, the user should notice NO overhead with this processing
      my $args = $m eq 'POST' ? POST_CHARACTER : ( $r->args() or '' );
      $r->pool->cleanup_register(
                                  \&track_time,
                                  [
                                    $uri,  $r->request_time(),
                                    $args, gettimeofday()
                                  ]
                                );
    }
  }
  Apache2::Const::OK;
}

#PerlCleanUpHandler implementing...
#tracks the average execution time of each PulseCheck program (params not included)
#the lowest execution time
#the highest execution time
#the count of calls to a program
#A thread shared hash is being used to store the data for the whole server process
sub track_time {
  my ( $info_array ) = @_;
  if ( ref( $info_array ) eq 'ARRAY' ) {

#I'm doing this the long way because of possible threading issues in Perl
    ##START VERBOSE variable copying##
    my (
         $temp_uri,          $temp_request_time,
         $temp_query_string, @temp_timeofday
       ) = @{ $info_array };
    my $uri : shared;
    my $request_time : shared;
    my $query_string : shared;

    $uri          = $temp_uri;
    $request_time = $temp_request_time;
    $query_string = $temp_query_string;
    ##END VERBOSE variable copying##

    { #start lock	(will block the track_time routine for ALL service requests)
      lock %processes;
      my $prev = $processes{ $uri };
      my $elapsed : shared = tv_interval( \@temp_timeofday );
      if ( ref( $prev ) ) {
        my $last = $prev->{ 'last' };

        my @this : shared = ( @{ $last } );
        my $this : shared = \@this;

        $this->[0] = ( $this->[0] + $elapsed ) / 2;    #average
        if ( $elapsed < $this->[1] ) {                 #low
          $this->[1] = $elapsed;
        }
        elsif ( $elapsed > $this->[2] ) {              #high
          $this->[2] = $elapsed;
          $this->[5] =
            $query_string;    #store query string of longest request
          $this->[6] =
            $request_time;    #store request time of longest request
        }
        $this->[3]++;         #count
        $this->[4] = $request_time;    #time of last request
        $this->[7] = $elapsed;

        add_shared_values( $prev, $this );
        $processes{ $uri } = $prev;

      }
      else {
        if ( scalar( keys( %processes ) ) == 0 ) {    #first entry
          lock $processes_reset;
          $processes_reset = $request_time;
        }
        my @vals : shared = ();
        my $vals : shared;
        $vals = \@vals;

        my @this : shared =
          ( undef, undef, undef, undef, undef, undef, undef, undef );
        my $this : shared;
        @this = (
                  $elapsed, $elapsed, $elapsed, 1, $request_time,
                  $query_string, $request_time, $elapsed
                );
        $this = \@this
          ; #average, lowest value, highest value, count, request time, query string of longest request, time of longest request, elapsed time of last request
        push( @vals, $this );

        my %struct : shared = ( vals => $vals, last => $vals->[0] );
        my $struct : shared = \%struct;
        $processes{ $uri } = $struct;
      }
    }    #end lock;
  }
  Apache2::Const::OK;
}

use constant POST_WORDING => '[POST request. No params available.]';
use HTML::Template;
our $tmpl_string = q[
<link rel="stylesheet" type="text/css" media="all" href="/display01.css" />
<TMPL_IF NAME="extended">
	<BR>
	Extended Status
</TMPL_IF>
<BR>
Process/Thread ID: <TMPL_VAR NAME="current_thread_id">
<BR>
Last reset: <TMPL_VAR NAME="last_reset">
<TMPL_IF NAME="current_process_memory">
	<BR>
	Current memory use: <TMPL_VAR NAME="current_process_memory"> KB
</TMPL_IF>
<P>
<TABLE CLASS="grid">
	<TR CLASS="grid_header">
		<TH>Program</TH>
		<TH># Execs</TH>
		<TH>Average<BR>Exec<BR>Time</TH>
		<TH>Lowest<BR>Exec<BR>Time</TH>
		<TH COLSPAN=2>Longest Exec<BR>Time</TH>
		<TH COLSPAN=2>Last Exec</TH>
		<TH>Longest Exec<BR>Query String</TH>
	</TR>
	<TMPL_LOOP NAME="progs">
		<TR CLASS="data_row<TMPL_VAR NAME=row_class>">
			<TD CLASS="grid">
				<TMPL_IF NAME="has_vals">
					<TMPL_IF NAME="extended">
						<A HREF="/perl-status?picis_exec_watcher" TITLE="Show normal">
					<TMPL_ELSE>
						<A HREF="/perl-status?picis_exec_watcher_extended" TITLE="Show extended">
					</TMPL_IF>
						<TMPL_VAR NAME="name">
					</A>
				<TMPL_ELSE>
					<TMPL_VAR NAME="name">
				</TMPL_IF>
			</TD>
			<TD CLASS="grid_num"><TMPL_VAR NAME="num_exec"></TD>
			<TD CLASS="grid_num"><TMPL_VAR NAME="avg_exec"></TD>
			<TD CLASS="grid_num"><TMPL_VAR NAME="low_exec"></TD>	
			<TD CLASS="grid_num"><TMPL_VAR NAME="high_exec"></TD>
			<TD CLASS="grid"><TMPL_VAR NAME="high_exec_time"></TD>
			<TD CLASS="grid_num"><TMPL_VAR NAME="last_exec"></TD>
			<TD CLASS="grid"><TMPL_VAR NAME="last_exec_time"></TD>
			<TD CLASS="grid"><TMPL_VAR NAME="query_string"></TD>
		</TR>
		<TMPL_LOOP NAME="prog_history">
			<TR CLASS="data_row<TMPL_VAR NAME=row_class>">
				<TD COLSPAN="2" CLASS="grid">&nbsp;</TD>
					<TD CLASS="grid_num"><TMPL_VAR NAME="avg_exec"></TD>
					<TD CLASS="grid" COLSPAN="3">&nbsp;</TD>	
					<TD CLASS="grid_num"><TMPL_VAR NAME="last_exec"></TD>
					<TD CLASS="grid"><TMPL_VAR NAME="last_exec_time"></TD>
					<TD CLASS="grid"><TMPL_VAR NAME="query_string"></TD>
			</TR>	
		</TMPL_LOOP>
	</TMPL_LOOP>
	<TMPL_IF NAME="count">
		<TR CLASS="grid_footer">
			<TD CLASS="grid_num"><TMPL_VAR NAME="count"></TD>
			<TD CLASS="grid_num"><TMPL_VAR NAME="exec_count"></TD>
			<TD class="grid_num"><TMPL_VAR NAME="count_avg_exec"></TD>
			<TD class="grid_num"><TMPL_VAR NAME="count_low_exec"></TD>
			<TD class="grid_num"><TMPL_VAR NAME="count_high_exec"></TD>
			<TD class="grid" COLSPAN=4>&nbsp;</TD>
		</TR>
	</TMPL_IF>
</TABLE>
];

sub add_shared_values {
  my ( $record );
  my $this : shared;
  ( $record, $this ) = @_;
  my $val_count = @{ $record->{ 'vals' } };
  if ( $val_count - 1 < MAX_REQUEST_HISTORY ) {
    push( @{ $record->{ 'vals' } }, $this );
  }
  else {
    my $smallest = 4294967296;
    my ( $which, $loop );
    foreach ( @{ $record->{ 'vals' } } ) {
      if ( $_->[4] < $smallest ) {
        $which    = $loop;
        $smallest = $_->[4];
      }
      $loop++;
    }
    $record->{ 'vals' }->[$which] = $this;
  }
  $record->{ 'last' } = $this;
}

#Apache::Status plugin for viewing the %processes hash in a more friendly way
sub status_menu_item {
  my ( $r, $q, $extended ) = @_;
  my $avg        = 0;
  my $avg_low    = 0;
  my $avg_high   = 0;
  my $exec_count = 0;
  my $reset_time;

  my @progs;
  { #LOCK block (will block the track_time routine above for ALL server requests)
    my $alt;
    lock %processes;
    foreach my $aproc (
      sort {
        $processes{ $b }->{ 'last' }->[0]
          <=> $processes{ $a }->{ 'last' }->[0]
      } keys( %processes )
      )
    {
      my $val      = $processes{ $aproc }->{ 'last' };
      my $main_row = _fill_row( $val );
      $main_row->{ 'name' }     = $aproc;
      $main_row->{ 'extended' } = $extended;

      my @vals = @{ $processes{ $aproc }->{ 'vals' } };

      $main_row->{ 'has_vals' } = ( @vals > 1 );
      my $color = ( $alt++ % 2 );
      $main_row->{ 'row_class' } = $color;

      if ( $extended ) {
        my @prog_history;
        my $count = 0;
        foreach my $aval ( sort { $b->[4] <=> $a->[4] } @vals ) {
          if ( $count++ == 0 ) { next; }
          my $details = _fill_row( $aval );
          $details->{ 'row_class' } = $color;
          push( @prog_history, $details );
        }
        if ( @prog_history ) {
          $main_row->{ 'prog_history' } = \@prog_history;
        }
      }

      push( @progs, $main_row );
      $avg        += $val->[0];
      $exec_count += $val->[3];
      $avg_low    += $val->[1];
      $avg_high   += $val->[2];

    }
    lock $processes_reset;
    $reset_time = $processes_reset;
  }    #LOCK block end
  my $count = @progs;
  my $tmpl = HTML::Template->new(
                                  scalarref         => \$tmpl_string,
                                  die_on_bad_params => 0,
                                  loop_context_vars => 1
                                );
  $tmpl->param(
           current_thread_id => $$ . ':' . APR::OS::current_thread_id(),
           extended          => $extended,
           count             => $count,
           exec_count        => $exec_count,
           last_reset => scalar( localtime( $reset_time || time() ) )
  );
  require lib40;
  my $dir = $IBEX::DIR || '\\';
  my $prog =
    IBEX::LIB40::get_root() . 'utils' . $dir . 'ps_win32 -pid ' . $$;
  my $fh;

  if ( open( $fh, $prog . ' |' ) ) {
    my $line = <$fh>;
    close( $fh );
    my $mem = ( split( "\t", $line ) )[2];
    if ( $mem && $mem !~ /\D/ ) {
      $tmpl->param( current_process_memory => $mem );
    }
  }

  if ( $count ) {
    $tmpl->param( progs => \@progs );
    $tmpl->param(
                  count_avg_exec  => sf( $avg / $count ),
                  count_low_exec  => sf( $avg_low / $count ),
                  count_high_exec => sf( $avg_high / $count )
                );
  }
  [ $tmpl->output() ];
}

sub sf { sprintf( '%.04f', $_[0] ); }

sub extended_status_menu_item {
  status_menu_item( $_[0], $_[1], 1 );
}

sub _fill_row {
  my ( $val ) = @_;
  $val->[5] = $val->[5] eq POST_CHARACTER ? POST_WORDING : $val->[5];
  $val->[5] =~ s/\&|,/ /g
    ; #convert ampersands into something that can wrap in the web browser
  {
    num_exec       => $val->[3],
    avg_exec       => sf( $val->[0] ),
    low_exec       => sf( $val->[1] ),
    high_exec      => sf( $val->[2] ),
    high_exec_time => scalar( localtime( $val->[6] ) ),
    last_exec_time => scalar( localtime( $val->[4] ) ),
    query_string   => $val->[5],
    last_exec      => sf( $val->[7] )
  };
}

1;
