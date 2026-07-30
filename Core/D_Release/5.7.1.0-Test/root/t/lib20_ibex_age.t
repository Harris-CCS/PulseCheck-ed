# Test some routines in lib20/IBEX::Age not tested by other
# lib20_ibex_age_***.t tests.
#
# R. Rarey 12/21/2009

use Test::More 'no_plan';
use strict;
use_ok('IBEX::Time');

require_ok('lib20.ibx');
require_ok('lib32.ibx');
require_ok('lib54.pm');

# Test adjust_for_dst
is(IBEX::Age::adjust_for_dst(undef), 0, 'Got expected return with undef argument');
is(IBEX::Age::adjust_for_dst(0), 0, 'Got expected return 0 arugment');

my $ts = time;
my $dst = lib32_isDst();

if ($dst) {
  is(IBEX::Age::adjust_for_dst($ts), $ts + 3600, 'Timestamp adjusted for DST properly');
} else {
  is(IBEX::Age::adjust_for_dst($ts), $ts, 'Timestamp unchanged when not observing DST');
}

# Test check_dob
my $limit = IBEX::Time::timestamp();
my $tomorrow = IBEX::Time::add_days(1, $limit);

my $current_year = (localtime)[5] + 1900;
my $lower_limit_year = ($current_year - $IBEX::LocalizedDateTimeEntry::YEARS_BACK);
my $minimum_dob = $lower_limit_year . '0101';
my $outside_limit_dob = ($lower_limit_year - 1) . '1231';

ok(!IBEX::Age::check_dob(''), 'No errors returned from blank DOB');
ok(!IBEX::Age::check_dob(' '), 'No errors returned from single-space DOB');
ok(!IBEX::Age::check_dob(undef), 'No errors returned from undef DOB');
ok(!IBEX::Age::check_dob('00000000'), 'DOB of all 0s was not considered invalid');
ok(!IBEX::Age::check_dob($minimum_dob), 'Minimum allowable DOB (using lib54 year limit) is valid');

foreach('A', '0', '1', '2009', '200912', '200913', '20091', '20091240',
        '20090230', $tomorrow, '2009122002', '200912200230',
        '20091220023059', '20090229', '20090229010100', '18000101', $outside_limit_dob) {
  single_error_invalid_dob($_);
}

single_error_dob_after_triage(substr($tomorrow, 0, 8));
single_error_dob_after_triage(substr($tomorrow, 0, 8), {'adt' => 1});
ok(!IBEX::Age::check_dob(substr($tomorrow, 0, 8), {'max_date' => $tomorrow}), 'Future date DOB is acceptable with future max_date');
ok(!IBEX::Age::check_dob(substr($tomorrow, 0, 8), {'max_date' => $tomorrow, 'adt' => 1}), 'Future date DOB is acceptable with future max_date and ADT');

sub single_error_invalid_dob {
  my $invalid = shift;

  my @errors = IBEX::Age::check_dob($invalid);
  ok(@errors == 1, "Received 1 error for invalid DOB ($invalid)");
  like($errors[0], qr/Not a valid birthdate \Q($invalid)/, 'Invalid birthdate error message seems correct');

  my @errors = IBEX::Age::check_dob($invalid, {'adt' => 1});
  ok(@errors, "Received errors for invlaid DOB ($invalid) for ADT");
  like(join('', @errors), qr/ADT birthdate is not valid \Q($invalid)/, 'Invalid birthdate error message for ADT seems correct');

  return;
}

sub single_error_dob_after_triage {
  my $DOB = shift;
  my $opts = shift;
  $opts ||= {};

  my @errors = IBEX::Age::check_dob($DOB, $opts);
  my $err_count = ($opts->{'adt'} ? 3 : 1);
  ok(@errors == $err_count, "Received $err_count error(s) for DOB after Triage");
  my $err_str = join('', @errors);

  if ($opts->{'adt'}) {
    like($err_str, qr/ADT birthdate is not valid \Q($DOB)/, 'Invalid ADT birthdate error message seems correct');
    like($err_str, qr/PulseCheck/i, 'Invalid ADT birthdate error message says PulseCheck');
    unlike($err_str, qr/ibex/i, 'Invalid ADT birthdate error message does not say Ibex');
  } else {
    like($err_str, qr/Birthdate cannot be after triage date/, 'Invalid birthdate error message seems correct');
  }

  return;
}