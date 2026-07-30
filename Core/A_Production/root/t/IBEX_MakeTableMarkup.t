# Tests for IBEX::MakeTableMarkup

use strict;
use Test::More 'no_plan';
use_ok('Data::Dumper');
use_ok('IBEX::MakeTableMarkup');
use_ok('IBEX::Time');

my $mtm = IBEX::MakeTableMarkup->new();
ok(ref($mtm), "IBEX::MakeTableMarkup->new(), object set successful");
my $header_row = [{
  'value' => 'Drug Name',
  'value' => 'Dose',
  'value' => 'Route',
  'value' => 'Status',
  'value' => 'Ordered',
}];
ok($mtm->add_header_row($header_row), "add_header_row() successful");

my ($repeat, $dose, $time, $trxstat, $unit) = split(/\|/, '|1|16:31|H:200610251632:232:|CAP(');
my $trxdate = 200611071200;
my $apc     = 0612;
my $name    = 'test';

$mtm->add_row([{'value' => $name, 'query' => 'foo'}], 1);

our $status;
my $t = [{
  'value' => $name,
  'value' => $dose . ' ' . $unit,
  'value' => $apc,
  'value' => $status,
  'value' => IBEX::Time::short_time($trxdate) . ' ' . IBEX::Time::short_date($trxdate),
}];

ok($mtm->add_row($t),                      "add_row() successful");
ok($mtm->get_count == 3,                   "get_count() successful");
ok($mtm->add_raw($t),                      "add_raw() successful");
ok($mtm->add_non_table_text('&\n'),        "add_non_table_text() successful");
ok(@{$mtm->{'non_table'}} !~ /(&|\n)/,     "add_non_table_text() successful swap for & and \\n");
ok($mtm->get_chart_string(),               "get_chart_string() successful");
ok($mtm->_text_with_label({value=>''}, 1), "_text_with_label(), successful");

ok($mtm->add_row({'value' => $name}, 1, 'Name'), 'IBEX::MakeTableMarkup, add_row() successful for abnormal');
is($mtm->{'rows'}->[-1]->[1], 1, 'Data row just added was marked as abnormal');

my $mtm_no_head = IBEX::MakeTableMarkup->new();
ok($mtm_no_head->add_row($t), "add_row() successful without header row");
ok($mtm_no_head->get_chart_string(), "get_chart_string() successful without header row");

my @tests = (
  {'row' => {'query' => 1, 'value' => 'test', 'col_span' => 2,},                         'res' => '^G=&^gcs2= - test&^D=<LF> - test&^G=&'},
  {'row' => {'query' => 0, 'value' => 'test', 'col_span' => 1, 'bold' => 1,},            'res' => '^G=&^gcs1B=test&^D=<LF> - test&^G=&'},  
  {'row' => {'value' => 'test', 'col_span' => 1, 'bold' => 0,},                          'res' => '^G=&^gcs1=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'col_span' => 1, 'bold' => 1, 'keep_row_color' => 1,},   'res' => '^G=&^gcs1KCB=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'col_span' => 1, 'bold' => 1, 'keep_row_color' => 0,},   'res' => '^G=&^gcs1B=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'bold' => 1, 'keep_row_color' => 1,},                    'res' => '^G=&^gKCB=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'keep_row_color' => 1,},                                 'res' => '^G=&^gKC=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'bold' => 0,},                                           'res' => '^G=&^g=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'bold' => 1,},                                           'res' => '^G=&^gB=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'col_span' => 'a', 'bold' => 1, 'keep_row_color' => 0,}, 'res' => '^G=&^gB=test&^D=<LF>test&^G=&'},              
  {'row' => {'value' => 'test', 'col_span' => 1, 'keep_row_color' => 1,},                'res' => '^G=&^gcs1KC=test&^D=<LF>test&^G=&'},
  {'row' => {'value' => 'test', 'col_span' => 1, 'keep_row_color' => 0,},                'res' => '^G=&^gcs1=test&^D=<LF>test&^G=&'},    
  {'row' => {'value' => 'test', 'keep_row_color' => 0,},                                 'res' => '^G=&^g=test&^D=<LF>test&^G=&'},
);
foreach my $t (@tests) {
  my $mtm_no_head = IBEX::MakeTableMarkup->new();
  ok($mtm_no_head->add_row([$t->{'row'}]), 'add_row successful');
  my $output = $mtm_no_head->get_chart_string();
  unless(is($output, $t->{'res'}, 'Got expected chart string output')) {
    diag("Input row:");
    diag(Dumper($t->{'row'})); 
  }
}
