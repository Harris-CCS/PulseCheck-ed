# Automated tests for IBEX::Printout
use strict;

use Test::More 'no_plan';
use Test::Exception;
use_ok('IBEX::DB');
use_ok('IBEX::Print');
use_ok('IBEX::Printout');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
require_ok('lib34.ibx');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $site = 255;
my $ibex = IBEX::Time::timestamp();
my $db = IBEX::DB->create();
my $org = $db->select_row('SELECT * FROM org WHERE site=?', $site);
my $drs = $db->select_row('SELECT TOP 1 * FROM drs WHERE status=?', 'A');
my $pat = $db->select_row('SELECT TOP 1 * FROM pat WHERE site=? ORDER BY ibex DESC', 1);

$drs->{'site'} = $site;
$pat->{'site'} = $site;
$pat->{'ibex'} = $ibex;

dies_ok(sub { IBEX::Printout->new({'foo' => 'bar'}) }, 'hashref new without site dies');
dies_ok(sub { IBEX::Printout->new('foo' => 'bar') }, 'hash new without site dies');
dies_ok(sub { IBEX::Printout->new({'site' => $site}) }, 'hashref new without ibex dies');
dies_ok(sub { IBEX::Printout->new({'site' => $site, 'ibex' => $ibex}) }, 'hashref new without type dies');
dies_ok(sub { IBEX::Printout->new({'site' => $site, 'ibex' => $ibex, 'type' => 'A'}) }, 'hashref new without valid type dies');

my $pt;
lives_ok(sub { $pt = IBEX::Printout->new({'site' => $site, 'ibex' => $ibex, 'type' => IBEX::Printout::PCL_PRINT_TYPE()}) }, 'hashref new with chart file lives');

unless(ref $pt eq 'IBEX::Printout') {
  diag('Expected IBEX::Printout object has not been created. Cannot continue.'); 
  exit;
}

# TODO: Set/change IBEX::OrgOptions::RESULTS_IN_PANDT() and IBEX::OrgOptions::PROCEDURE_OPTS() while testing.
clear_inputs($pt);
dies_ok(sub { $pt->create_print() }, 'create_print without input lines dies');

# Test add_line
my @test_lines = ('foo', 'bar');
$pt->add_line(@test_lines);
is(@{$pt->{'pcl_input'}}, @test_lines, 'PCL input added by add_line');
is(@{$pt->{'ps_input'}}, @test_lines, 'PS input added by add_line');

# Test add_bold_line
$pt->add_bold_line(@test_lines);
is(@{$pt->{'pcl_input'}}, (@test_lines * 2), 'PCL input added by add_bold_line');
is($pt->{'pcl_input'}->[-1], IBEX::Print::esc() . '<PB>' . $test_lines[-1], 'PCL input has escaped <PB> prepended');
is(@{$pt->{'ps_input'}}, (@test_lines * 2), 'PS input added by add_bold_line');
is($pt->{'ps_input'}->[-1], '<PB>' . $test_lines[-1], 'PS input has <PB> prepended');

# Test add_gray_line
clear_inputs($pt);
my $indent = 10;
my $gray_chars = 4;
$pt->add_gray_line($indent, $gray_chars, @test_lines);
is(@{$pt->{'ps_input'}}, 0, 'add_gray_line did not add PS input lines');
is(@{$pt->{'pcl_input'}}, (@test_lines + 1), 'PCL input added by add_gray_line');
is($pt->{'pcl_input'}->[0], IBEX::Print::esc() . '(g' . scalar @test_lines . '-' . $indent . '-' . ($gray_chars * 29.855), 'PCL input has gray line markup');

# Test add_table
clear_inputs($pt);
dies_ok(sub { $pt->add_table() }, 'add_table dies without table data');
dies_ok(sub { $pt->add_table({'table_rows' => ''}) }, 'add_table dies without valid table rows');
dies_ok(sub { $pt->add_table({'table_rows' => \@test_lines}) }, 'add_table dies without valid table rows');
dies_ok(sub { $pt->add_table({'table_rows' => \@test_lines, 'table_bold' => 1}) }, 'add_table dies without valid table rows');


# Test set_type
$pt->set_type(IBEX::Printout::POSTSCRIPT_PRINT_TYPE());
is($pt->{'type'}, IBEX::Printout::POSTSCRIPT_PRINT_TYPE(), 'PS print type set');
$pt->set_type('A');
is($pt->{'type'}, IBEX::Printout::POSTSCRIPT_PRINT_TYPE(), 'PS print type still set after set with invalid type');

sub cleanup {
  
}

sub clear_inputs {
  my $pt = shift;
  
  $pt->{'pcl_input'} = $pt->{'ps_input'} = undef;
  
  return;
}
