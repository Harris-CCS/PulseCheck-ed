# Automated tests for the IBEX::WS::ERx module
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::DrugDB');
use_ok('IBEX::Org');

my $DB = IBEX::DB->create();
my $SITE = 255;
my $IBEX = IBEX::Time::timestamp();

my $org = IBEX::Org->new(get_test_site($SITE));

my $drug_db = test_object('IBEX::DrugDB');