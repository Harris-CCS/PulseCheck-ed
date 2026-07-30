use strict;

package IBEX::Audit;
use IBEX::DB;

use constant KEEP_START_INFO => {
  'protocol' => 1,
};

##Audit Permission grid library
#write file maintenance audit records
#One aud record with user friendly field labels: aud.site=0
#One aud record with last change data values: aud.site=site, aud.dte='0'
#Many aud records with data differences as they occur: aud.site=site, aud.dte=datetime

sub audit {
  my ($db, $site, $date, $user, $addr, $prog, $key, $parms, $force) = @_;

  $db = IBEX::DB->allocate( $db );
  my $results = $db->select_row('SELECT num,parms FROM aud WHERE site=? AND prog=? AND audkey=? AND dte=?', $site, $prog, $key, 0);

  if (!$results->{'num'}) {
    $db->execute('INSERT INTO aud(site,dte,usr,ip,prog,audkey,parms) VALUES(?,?,?,?,?,?,?)',
                 $site, 0, $user, $addr, $prog, $key, $parms);
    return unless exists KEEP_START_INFO->{$prog};
  }

  my ( %curr, %prev );

  # split the parms from the last update
  foreach ( split( /\|/, $results->{ 'parms' } ) ) {
    my ( $nam, $val ) = split( /=/, $_ );
    $prev{ $nam } = $val;
  }

  # substitute the 'force' fake values to force a report on those parameters
  foreach ( split( /\|/, $force ) ) {
    my ( $nam, $val ) = split( /=/, $_ );
    $prev{ $nam } = $val;
  }

  #split the parms for the current update
  foreach ( split( /\|/, $parms ) ) {
    my ( $nam, $val ) = split /=/, $_, 2;
    $curr{ $nam } = $val;
  }

  my $diff;
  foreach (sort keys %curr) {
    if (!exists $prev{$_} || $curr{$_} ne $prev{$_}) {
      $diff .= $_ . '=' . $curr{ $_ } . '|';
    }
  }

  return unless $diff;

  chop( $diff );
  $db->execute('INSERT INTO aud(site,dte,usr,ip,prog,audkey,parms) VALUES(?,?,?,?,?,?,?)', $site,$date,$user,$addr,$prog,$key,$diff);

  $db->execute('UPDATE aud SET parms=?,usr=?,ip=? WHERE site=? AND prog=? AND audkey=? AND dte=?', $parms, $user, $addr, $site, $prog, $key, 0);

}

1;
