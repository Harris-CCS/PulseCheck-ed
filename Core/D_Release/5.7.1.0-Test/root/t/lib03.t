use strict;
use Test::More 'no_plan';

our($LIB03_GS, $LIB03_GS_FORMAT);

require_ok('lib03.ibx');

# Test package renaming for backwards compatibility
my @tests = (
  {'pkg' => 'Postscript::Grid',           'methods' => ['new', 'add_row']},
  {'pkg' => 'IBEX::FDF',                  'methods' => ['new', 'add_fdf']},
  {'pkg' => 'IBEX::FDF::RX',              'methods' => ['new']},
  {'pkg' => 'IBEX::FLOWSHEET',            'methods' => ['flowsheet']},
  {'pkg' => 'IBEX::MAKE_TABLE_MARKUP',    'methods' => ['new', 'add_header_row']},
  {'pkg' => 'IBEX::PATIENT_SUMMARY',      'methods' => ['patient_summary', 'patient_summary_header']},
  {'pkg' => 'IBEX::POSTSCRIPT',           'methods' => ['new', 'escape']},
  {'pkg' => 'IBEX::POSTSCRIPT::BARCODE',  'methods' => ['b392ps', 'barcode39']},
  {'pkg' => 'IBEX::POSTSCRIPT::TEMPLATE', 'methods' => ['pdftemplate', 'psconv']},
  {'pkg' => 'IBEX::PRINT',                'methods' => ['make_print', 'pcl2ps']},
  {'pkg' => 'IBEX::PRINTERS',             'methods' => ['printer_info', 'sel_area_printers']},
);

foreach my $test (@tests) {
  foreach my $method (@{$test->{'methods'}}) {
    can_ok($test->{'pkg'}, $method);
  }
}

# Test exports for backwards compatibility
foreach my $method (qw(hardcopy text2ps text2pcl pcl2ps)) {
  can_ok('main', $method);
}
isnt($LIB03_GS, undef, '$LIB03_GS was set in main');
isnt($LIB03_GS_FORMAT, undef, '$LIB03_GS_FORMAT was set in main');
isnt($IBEX::PRINT::LIB03_GS, undef, '$LIB03_GS was set in IBEX::PRINT');
isnt($IBEX::PRINT::LIB03_GS_FORMAT, undef, '$LIB03_GS_FORMAT was set in IBEX::PRINT');