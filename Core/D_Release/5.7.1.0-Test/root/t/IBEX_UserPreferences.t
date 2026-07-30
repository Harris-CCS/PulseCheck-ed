use strict;

use IBEX::die_handler;

use Test::More qw/no_plan/;

use_ok('IBEX::DB');
use_ok('IBEX::UserPreferences');
use_ok('TestMethods');

use constant {
  SINGLE_PREF      => 'XXX',
  MULTIPLE_PREF    => ['X', 'X', 'X'],
  PAIR_PREF        => {'A'=>'X','B'=>'X','C'=>'X'},
  SORTED_PAIR_PREF => [{'A'=>'X'},{'B'=>'X'},{'C'=>'X'}],
};

my $SITE = get_test_site();
$IBEX::AUTH::USER_SITE = $SITE;
my $user = get_test_user($SITE, 'A');
$IBEX::AUTH::USER = $user;

my $db = IBEX::DB->allocate();

# object creation with no parameters
my $user_pref = test_object('IBEX::UserPreferences');
is( $user_pref->user(), $user, 'User lookup worked '.$user );
isa_ok( $user_pref->_db(), 'IBEX::DB', 'db creation' );

# object creation with both db and user
$user_pref = test_object('IBEX::UserPreferences', $db, $user);

# test get() receives the right data types
foreach my $pref (sort keys %{IBEX::UserPreferences::USER_PREF_TABLE()}) {
  my $type = IBEX::UserPreferences::USER_PREF_TABLE()->{$pref};
  if ($type == IBEX::UserPreferences::SINGLE()) {
    ok( !ref $user_pref->get($pref), 'get pref '.$pref.' returns scalar.' );
  }
  elsif ($type == IBEX::UserPreferences::PAIR()) {
    isa_ok( $user_pref->get($pref), ref {}, 'get pref '.$pref );
  }
  else {
    isa_ok( $user_pref->get($pref), ref [], 'get pref '.$pref );
  }
}

# test set() works
foreach my $pref (sort keys %{IBEX::UserPreferences::USER_PREF_TABLE()}) {
  my $type = IBEX::UserPreferences::USER_PREF_TABLE()->{$pref};
  my $value = $type == IBEX::UserPreferences::SINGLE()      ? SINGLE_PREF():
              $type == IBEX::UserPreferences::MULTIPLE()    ? MULTIPLE_PREF():
              $type == IBEX::UserPreferences::PAIR()        ? PAIR_PREF():
              $type == IBEX::UserPreferences::SORTED_PAIR() ? SORTED_PAIR_PREF(): '';

  if( ok( $value, 'Pref '.$pref.' type found: '.$type ) ) {
    ok( !$user_pref->set($pref, $value), 'Pref '.$pref.' is set.' );
    is_deeply( $user_pref->get($pref), $value, 'get pref '.$pref.' returns value' );
  }
}

# save changes
ok( $user_pref->save(), 'All changes saved.' );

# reload everything
ok( !$user_pref->load(), 'load()' );

# check and reload one by one
foreach my $pref (sort keys %{IBEX::UserPreferences::USER_PREF_TABLE()}) {
  my $type = IBEX::UserPreferences::USER_PREF_TABLE()->{$pref};
  my $value = $type == IBEX::UserPreferences::SINGLE()      ? SINGLE_PREF():
              $type == IBEX::UserPreferences::MULTIPLE()    ? MULTIPLE_PREF():
              $type == IBEX::UserPreferences::PAIR()        ? PAIR_PREF():
              $type == IBEX::UserPreferences::SORTED_PAIR() ? SORTED_PAIR_PREF(): '';

  if( ok( $value, 'Pref '.$pref.' type found: '.$type ) ) {
    is_deeply( $user_pref->get($pref), $value, 'get pref '.$pref.' returns value' );
    ok( !$user_pref->load($pref), 'load('.$pref.')' );
    is_deeply( $user_pref->get($pref), $value, 'get pref '.$pref.' returns value' );
  }
}

# clear out everything
foreach my $pref (sort keys %{IBEX::UserPreferences::USER_PREF_TABLE()}) {
  ok( !$user_pref->set($pref), 'Pref '.$pref.' is cleared.' );
}

# save changes
ok( $user_pref->save(), 'All changes saved.' );

# make sure everything is empty
ok( !$db->select_row('SELECT COUNT(*) as cnt FROM user_preferences WHERE user_num=?', $user)->{'cnt'}, 'All cleared' );
