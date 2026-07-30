## package : IBEX::Transaction
##
## purpose : Record transactions made on a patient by storing them in the trx database
use strict;

package IBEX::Transaction;

use IBEX::DB;
use IBEX::Drs qw(DRS_NUM);
use IBEX::Time;
use IBEX::Utils;

##trx insert routine
##
##  PARAMETERS:
##   0 - an ODBC database connection ($DB, for example)
##   1 - the current site ($SITE, for example)
##   2 - the triage date of the patient ($IBEX, for example)
##   3 - the user making the transaction ($USER, for example)
##   4 - a hash ref for the patient
##   5 - a hash ref with trx info
##   6 - an optional hash reference with actions, described below
##
##  Values for optional hash:
##   yesroll - a tag saying to rollback the database on a write failure,
##   nowlr   - a tag saying not to call wlr on failure,
##   losecs  - for the rare occasion when a specific losecs should be used,
##   testing - if we are just testing the routine, we probably don't want to call wlr
##
## Required values to be in the trx hash (no default values): service, type, name
##
## If any of the required values are missing (i.e. parameters 0 - 6), a Data Write Failure is thrown and an
##   error message is written to the dtfl
sub add_transaction {
  my (
       $database, $trxsite, $trxibex, $trxuser,
       $patdocs,  $trxvals, $options
     ) = @_;
  if ( !$options ) { $options = {}; }

  unless (
       $database
    && $trxsite =~ /^\d+$/
    && ( $trxibex =~ /^\d+$/ && length( $trxibex ) == 14 )
    && $trxuser =~ IBEX::Drs::DRS_NUM()
    && $trxvals->{ 'name' } =~ /\S/
    && $trxvals->{ 'service' } =~ /^\d+$/
    && $trxvals->{ 'type' }
    || ( $trxvals->{ 'trxdate' } && $trxvals->{ 'trxdate' } =~ /^\d+$/ )
    || (    $trxvals->{ 'thrudate' }
         && $trxvals->{ 'thrudate' } =~ /^\d+$/ )
    )
  {
    unless ( $options->{ 'nowlr' } ) {
      my $errmsg;
      $errmsg =
        "  The database handle has not been passed into the Transaction routine.\n"
        unless $database;
      $errmsg .=
        "  An invalid site number has been passed into the Transaction routine: [$trxsite].\n"
        unless $trxsite =~ /^\d+$/;
      $errmsg .=
        "  An invalid Ibex number has been passed into the Transaction routine: [$trxibex].\n"
        unless ( $trxibex =~ /^\d+$/ && length( $trxibex ) == 14 );
      $errmsg .=
        "  An invalid user number has been passed into the Transaction routine: [$trxuser].\n"
        unless $trxuser =~ IBEX::Drs::DRS_NUM();
      $errmsg .=
        "  Name has not been passed into the Transaction routine.\n"
        unless $trxvals->{ 'name' } =~ /\S/;
      $errmsg .=
        "  An invalid service has been passed into the Transaction routine: ["
        . $trxvals->{ 'service' } . "].\n"
        unless $trxvals->{ 'service' } =~ /^\d+$/;
      $errmsg .=
        "  Type has not been passed into the Transaction routine.\n"
        unless $trxvals->{ 'type' };
      $errmsg .=
        "  An invalid trxdate has been passed into the Transaction routine: [$trxvals->{'trxdate'}].\n"
        if $trxvals->{ 'trxdate' }
          && $trxvals->{ 'trxdate' } !~ /^\d+$/;
      $errmsg .=
        "  An invalid thrudate has been passed into the Transaction routine: [$trxvals->{'thrudate'}].\n"
        if $trxvals->{ 'thrudate' }
          && $trxvals->{ 'thrudate' } !~ /^\d+$/;

      IBEX::Utils::dtfl( IBEX::Utils::stack_trace( $errmsg ),
                         '', IBEX::Utils::get_root(), $trxsite );
      IBEX::Utils::wlr( 'F' ) unless $options->{ 'testing' };
    }
    return 0;
  }
  $database = IBEX::DB->allocate( $database ); #convert to IBEX::DB object
  my $sysdate = $trxvals->{'sysdate'} || IBEX::Time::timestamp();
  my $trxdate = (
                  $trxvals->{ 'trxdate' }
                  ? substr( $trxvals->{ 'trxdate' }, 0, 12 )
                  : substr( $sysdate,                0, 12 )
                );
  my $thrudate = substr( $trxvals->{ 'thrudate' }, 0, 12 ) || '';
  my %patdefaults = (
                      resident         => 0,
                      doctor           => 0,
                      nurse            => 0,
                      extender         => 0,
                      drextender       => 0,
                      care_coordinator => 0,
                      ward             => '',
                      dept             => '',
                      bed              => ''
                    );

  $patdefaults{'nurse'} = $patdocs->{'primarynurse'} if exists $patdocs->{'primarynurse'};

  ##the default values for trx inserts
  ##
  ##As of 5/22/06, name, service, and type are "required" values for each trx entry
  my $ibex_dt = substr($trxibex,0,4) . '-' . substr($trxibex,4,2) . '-'
                . substr($trxibex,6,2) . ' ' . substr($trxibex,8,2) . ':'
                . substr($trxibex,10,2) . ':' . substr($trxibex,12,2);
  my %trxdefaults = (
                      mins       => 0,
                      qty        => 1,
                      tid        => '',
                      alienkey   => '',
                      dispense   => '',
                      status     => 'A',
                      usrchg     => 0,
                      datechg    => '',
                      amt        => 0,
                      face       => '',
                      svctype    => 0,
                      riskred    => '',
                      riskgreen  => '',
                      apc        => '',
                      lvlpts     => 0,
                      cr         => 'N',
                      cpt        => '',
                      lmrp       => 'N',
                      losecslink => 0,
                      rvu        => 0,
                      site       => $trxsite,
                      ibex       => $trxibex,
                      usr        => $trxuser,
                      name       => undef,
                      service    => undef,
                      type       => undef,
                      trxday     => ( localtime )[6],
                      ibex_dt    => $ibex_dt,
                    );
  ######################################
  ##
  ## creating the sql query

  ##because we set sysdate and change trxdate and thrudate, use those values, not the passed in ones
  my $ins     = 'Insert into trx(trxdate,thrudate,sysdate,';
  my @sql_vals = ($trxdate, $thrudate, $sysdate);
  my @hasharr = (\%patdefaults, $patdocs, \%trxdefaults, $trxvals);
  while ( my ( $defhash, $inphash ) = splice( @hasharr, 0, 2 ) ) {
    foreach my $hashkey ( keys %{ $defhash } ) {
      if ( defined $inphash->{ $hashkey } ) {
        $defhash->{ $hashkey } = $inphash->{ $hashkey };
      }
      $ins  .= "$hashkey, ";
      push @sql_vals, $defhash->{$hashkey};
    }
  }
  $ins .= "losecs)";
  ## finished creating sql query
  ##
  ######################################

  my ($ERN, $SQL);
  my $trxlosecs = IBEX::Time::diff_seconds( $trxibex, $trxdate ) || 1;

  ##When a specific losecs is passed in thru options,
  ## it only tries the insert once, which is why it shouldn't be done for
  ## the average trx insert
  if ($options->{'losecs'}) {
    $SQL = $ins . ' VALUES (' . ( join ',', ('?') x (@sql_vals + 1) ) . ')';

    unless ($database->execute($SQL, @sql_vals, $options->{'losecs'})) {
      $ERN = $database->error();
    }
    
    $options->{ 'keycollide' } = $ERN->num()
      if (    $ERN
           && $ERN->num() == IBEX::DB::KEY_COLLIDE()
           && $options->{ 'nowlr' } );
  }
  else {
    ## Try running the statement many times to ensure the failure isn't due to a key collide
		## BUT - if every attempt gets a key collide, fail on that after the loop is complete
		## (@sql_vals+1) includes the $trxlosecs value that will be first in @check_vals
		$SQL = $ins . ' SELECT ' . ( join ',', ('?') x (@sql_vals+1) ) . ' WHERE NOT EXISTS (SELECT losecs FROM ibex..med WHERE site=? AND ibex=? AND losecs=?)';
		my $no_err_code_msg = "Key collision for 'losecs' in 'med' information";
    for ( 1 .. 100 ) {
      $trxlosecs += ( int( rand( 1000 ) ) + 1 );
			my @check_vals = ( $trxlosecs );
			push @check_vals, $trxdefaults{'site'}, $trxdefaults{'ibex'}, $trxlosecs;
			if ( $database->execute($SQL, @sql_vals, @check_vals) ) {
				$ERN = ''; # in case there was a previous key collide in either the 'trx' or 'med' table
				last;
			}
			$ERN = $database->error();
			if ( $ERN->num() == 0 ) {
				$ERN->{'num'} = -1;
				$ERN->{'text'} = $no_err_code_msg;
				next;
			}
      last if ($ERN->num() ne IBEX::DB::KEY_COLLIDE() && $ERN->num() ne IBEX::DB::UNIQ_CONSTR());
    }
  }
  if ( $ERN ) {
    IBEX::Utils::dtfl( IBEX::Utils::stack_trace( $SQL . "\n" . join ( ',', map { "'$_'" } @sql_vals ) ), $ERN, IBEX::Utils::get_root(), $trxsite );
    $database->execute( 'ROLLBACK' ) if $options->{ 'yesroll' };

    IBEX::Utils::wlr( 'F' )
      if !$options->{ 'nowlr' } && !$options->{ 'testing' };

    $options->{ 'SQL' } = $SQL;
    $options->{ 'ERN' } = $ERN->num();
    $options->{ 'ERT' } = $ERN->text();
    return 0;
  }
  return $trxlosecs;
}

1;
