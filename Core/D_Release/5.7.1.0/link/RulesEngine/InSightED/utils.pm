use strict;

# Maintenance constants for operational settinge
#
# A = Finance, B = Dept & Patient, C = Dept & Finance, P = Patient
#

package IBEX::UTILS;

  # Maintenance constants for operational settinge
  #
  # A = Finance, B = Dept & Patient, C = Dept & Finance, P = Patient
  #
  my $VALID_PATIENT_RULESETTING = 'ABCP';
  
  use DBI;
  use Win32::TieRegistry( TiedHash => '%reg' );

  my $db;
  my $log_fp;
  
  get_db_handle();
  
  sub get_db_handle {
    my $db_lost = shift;
    $IBEX::UTILS::log_fp->print( 'Insight Database communication lost' ) if $db_lost && $IBEX::UTILS::log_fp;
    while ( 1 ) {
      last if $db = DBI->connect('dbi:ODBC:ibex') ;
      sleep 10;
    }
    $IBEX::UTILS::log_fp->print( 'Insight Database communication restored' ) if $db_lost && $IBEX::UTILS::log_fp;
  }
  
  sub _is_syntax_error {
    my ( $handle, $cmd, @parms ) = @_;
    my $errstr = $handle->errstr();
    # Try a command that will only fail if there is no communication with the Sql Server.
    return 0 unless $db->do( 'USE ibex' );
    if ( $IBEX::UTILS::log_fp ) {
      chomp $errstr;
      my @info = ( "Sql Error: $errstr", "Command: $cmd" );
      push @info, 'Parms: ' . join ( ', ', map { "'$_'" } @parms ) if @parms;
      $IBEX::UTILS::log_fp->print( @info ); 
    }
    return 1;
  }

  sub sql_exec {
    my ( $cmd, @parms ) = @_;
    while ( 1 ) {
      if ( my $sth = $db->prepare( $cmd ) ) {
        if ( $sth->execute( @parms ) ) {
          $sth->finish();
          last;
        } else {
          last if _is_syntax_error ( $sth, $cmd, @parms  );
        }
      } else {
        last if _is_syntax_error ( $db, $cmd, @parms );
      }
      get_db_handle(1);
    }
  }
  
  sub sql_hash {
    my ( $cmd, @parms ) = @_;
    my $res;
    while ( 1 ) {
      if ( my $sth = $db->prepare( $cmd ) ) {
        $sth->{ChopBlanks} = 1;
        $sth->{LongReadLen} = 65536;
        if ( $sth->execute( @parms ) ) {
          $res = $sth->fetchrow_hashref();
          $sth->finish();
          last;
        } else {
          last if _is_syntax_error ( $sth, $cmd, @parms );
        }
      } else {
        last if _is_syntax_error ( $db, $cmd, @parms );
      }
      get_db_handle(1);
    }
    return $res;
  }
  
  sub sql_list {
    my ( $cmd, @parms ) = @_;
    my @list;
    while ( 1 ) {
      if ( my $sth = $db->prepare( $cmd ) ) {
        $sth->{ChopBlanks} = 1;
        $sth->{LongReadLen} = 65536;
        if ( $sth->execute( @parms ) ) {
          while ( my $res = $sth->fetchrow_hashref() ) {
            push @list, $res;
          }
          $sth->finish();
          last;
        } else {
          last if _is_syntax_error ( $sth, $cmd, @parms );
        }
      } else {
        last if _is_syntax_error ( $db, $cmd, @parms );
      }
      get_db_handle(1);
    }
    return \@list;
  }

  my ( $ROOT, $LOCAL_ROOT );
  sub get_root{
    return ( $ROOT ) if $ROOT;
    my $org = sql_hash ( "SELECT root FROM org WHERE site=1" );
    unlink $org->{'root'} . '/link/rul/settings.dat' unless $ROOT; # delete the file on startup
    $ROOT = $org->{'root'};
    $ROOT =~ s/\s*$//;
    return ( $ROOT );
  }
  
  sub get_local_root{
    return ( $LOCAL_ROOT ) if $LOCAL_ROOT;
    if ( $ENV{'INSIGHT_ED_LOCAL_ROOT'} ) {
      $LOCAL_ROOT = $ENV{'INSIGHT_ED_LOCAL_ROOT'}.'/';
    } else {
      my $KEY = 'HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Services\\';
      use Win32::TieRegistry( TiedHash => '%reg' );
      my $ai = 'InSight ED Rules Engine';
      die "'$ai' service is not installed" if ! $reg{$KEY.$ai.'\\Parameters'};
      $LOCAL_ROOT = $reg{$KEY.$ai.'\\Parameters\\AppParameters'};
    }
    $LOCAL_ROOT =~ s/\\/\//g;
    $LOCAL_ROOT =~ s/\/+/\//g;
    $LOCAL_ROOT =~ s/^\//\/\//;
    $LOCAL_ROOT =~ s/link\/RulesEngine.*//;
    return ( $LOCAL_ROOT );
  }

  sub get_now{
    my @now = localtime();
    $now[4]++;
    $now[5] += 1900;
    sprintf('%d%02d%02d%02d%02d%02d', @now[5,4,3,2,1,0]);
  }
  
  sub check_timezone_change {
    # recognize any change in 2d setings
    my $log_object = shift;
    my $settings_change_key = $ROOT . '/link/rul/settings.dat';
    if ( -e $settings_change_key ) {
      $log_object->print ( "'org' information change detected (check 2d audit trails)" );
      @{IBEX::Time::site_org} = (); # force the site_time/site_localtime requests to reload the org info
      unlink $settings_change_key;
    }
  }

1;
