#################################################################
#                                                               #
#                        IBEX_Barcode.t                         #
#                                                               #
#   This program uses the Test::More module to test the         #
#   functionality contained within the IBEX::Barcode package.   #
#                                                               #
#   R. Rarey  02/03/2010                                        #
#                                                               #
#################################################################

use strict;
use Test::More 'no_plan';
use_ok('IBEX::DB');
use_ok('IBEX::Barcode');

my $SITE = 255;
my $DB = IBEX::DB->create();
my @patient_id_fields = qw(medrec acctnum person);

my $patient = $DB->select_row("SELECT * FROM pat WHERE site=?", $SITE);
foreach(@patient_id_fields) {
	$patient->{$_} = $_ . '_' . $patient->{$_};
}

my $no_info_check = 'No Patient information';

unlike(IBEX::Barcode::verification($patient), qr/\S/, 'No content without valid barcode type');
unlike(IBEX::Barcode::verification($patient, 'A'), qr/\S/, 'No content without valid barcode type');
unlike(IBEX::Barcode::verification($patient, 0), qr/\S/, 'No content without valid barcode type');

my $pat_and_drug_mode_output = IBEX::Barcode::verification($patient, 'P', '4h');


ok($pat_and_drug_mode_output =~ /barcode\.destination\s*=\s*'4h'/, 'Destination appears correct');
ok($pat_and_drug_mode_output =~ /barcode\.type\s*=\s*'P'/, 'Type is correct');
ok($pat_and_drug_mode_output =~ /name="pat_bc"/, 'Found patient input in patient & drug mode');
ok($pat_and_drug_mode_output =~ /barcode\.target\s*=\s*'window'/, 'Target is correct when not provided');

my $drug_only_mode_output = IBEX::Barcode::verification($patient, 'D', '4h', 'center_frame');
ok($drug_only_mode_output !~ /name="pat_bc"/,'Did not find patient input in drug-only mode');
ok($drug_only_mode_output =~ /barcode\.target\s*=\s*'top.center_frame'/, 'Target appears correct when provided');

foreach(@patient_id_fields) {
	my $var = ($_ eq 'person' ? 'pat_id' : $_);
	unlike(IBEX::Barcode::verification($patient, 'P'), qr/\Q$no_info_check/, 'No missing patient info message when info is not missing');
	delete $patient->{$_};
}

unlike(IBEX::Barcode::verification($patient, 'D'), qr/\Q$no_info_check/, 'No missing patient info message in drug only mode');
like(IBEX::Barcode::verification($patient, 'P'), qr/\Q$no_info_check/, 'Found missing patient info message in patient & drug mode');
