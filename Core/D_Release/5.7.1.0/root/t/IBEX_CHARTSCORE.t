# Tests methods in IBEX::CHARTSCORE

use strict;
use Test::More 'no_plan';
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
require_ok('lib34.ibx');

my @DATS;
push(@DATS, IBEX::EMR::emr_line($_)) while <DATA>;
my $SCORETYPES = "'C','RES'";
my $NUMS = "11,204,7,2,17,1,18,16,6,210,3,800,9,202,1133,15,4,201,216,10,415,-1";
my @HPIS = (415,415,415,415,415,415,415);
my @hpi_results = (
	"0, HPI, 0, ",
	"1, HPI, 1, Brief",
	"2, HPI, 2, Brief",
	"3, HPI, 3, Brief",
	"4, HPI, 4, Extended",
	"5, HPI, 5, Extended",
	"5, HPI, 6, Extended"
);

my @cms_results = (0,1,2,3,4,5,5,0,1,2,3,4,5,5,0,1,2,3,4,5,5,0,1,2,3,4,5,5,0,0,0,0,0,0);

my @ros_results = (
	'0, ROS, 0, None',
	'1, ROS, 1, Problem Pertinent',
	'2, ROS, 2, Extended',
	'3, ROS, 3, Extended',
	'4, ROS, 4, Extended',
	'4, ROS, 5, Extended',
	'4, ROS, 6, Extended',
	'4, ROS, 7, Extended',
	'4, ROS, 8, Extended',
	'4, ROS, 9, Extended',
	'5, ROS, 10, Complete',
	'5, ROS, 11, Complete',
	'5, ROS, 12, Complete',
	'5, ROS, 13, Complete',
	'5, ROS, 14, Complete',
	'5, ROS, 15, Complete'
);

my @his_results = (
	"0, HISTORY, 0, None",
	"0, HISTORY, 0, None",
	"0, HISTORY, 0, None",
	"0, HISTORY, 0, None",
	"1, HISTORY, 1, Pertinent",
	"1, HISTORY, 1, Pertinent",
	"1, HISTORY, 1, Pertinent",
	"1, HISTORY, 1, Pertinent",
	"2, HISTORY, 2, Complete",
	"2, HISTORY, 2, Complete",
	"2, HISTORY, 2, Complete",
	"2, HISTORY, 2, Complete",
	"3, HISTORY, 3, Complete",
	"3, HISTORY, 3, Complete",
	"3, HISTORY, 3, Complete",
	"3, HISTORY, 3, Complete",
	"4, HISTORY, 4, Complete",
	"4, HISTORY, 4, Complete",
	"4, HISTORY, 4, Complete",
	"4, HISTORY, 4, Complete",
	"5, HISTORY, 5, Complete",
	"5, HISTORY, 5, Complete",
	"5, HISTORY, 5, Complete",
	"5, HISTORY, 5, Complete"
);

my @phy_results = (
	"0, PHYSICAL, 0, 5, ",
	"1, PHYSICAL, 1, 5, Problem focused",
	"1, PHYSICAL, 2, 5, Problem focused",
	"1, PHYSICAL, 3, 5, Problem focused",
	"1, PHYSICAL, 4, 5, Problem focused",
	"1, PHYSICAL, 5, 5, Problem focused",
	"3, PHYSICAL, 6, 5, Expanded problem focused",
	"3, PHYSICAL, 7, 5, Expanded problem focused",
	"4, PHYSICAL, 0, 6, Detailed",
	"4, PHYSICAL, 1, 6, Detailed",
	"4, PHYSICAL, 2, 6, Detailed",
	"4, PHYSICAL, 3, 6, Detailed",
	"4, PHYSICAL, 4, 6, Detailed",
	"4, PHYSICAL, 5, 6, Detailed",
	"4, PHYSICAL, 6, 6, Detailed",
	"4, PHYSICAL, 7, 6, Detailed",
	"4, PHYSICAL, 0, 7, Detailed",
	"4, PHYSICAL, 1, 7, Detailed",
	"4, PHYSICAL, 2, 7, Detailed",
	"4, PHYSICAL, 3, 7, Detailed",
	"4, PHYSICAL, 4, 7, Detailed",
	"4, PHYSICAL, 5, 7, Detailed",
	"4, PHYSICAL, 6, 7, Detailed",
	"4, PHYSICAL, 7, 7, Detailed",
	"4, PHYSICAL, 0, 8, Detailed",
	"4, PHYSICAL, 1, 8, Detailed",
	"4, PHYSICAL, 2, 8, Detailed",
	"4, PHYSICAL, 3, 8, Detailed",
	"4, PHYSICAL, 4, 8, Detailed",
	"4, PHYSICAL, 5, 8, Detailed",
	"4, PHYSICAL, 6, 8, Detailed",
	"4, PHYSICAL, 7, 8, Detailed",
	"5, PHYSICAL, 0, 9, Comprehensive",
	"5, PHYSICAL, 1, 9, Comprehensive",
	"5, PHYSICAL, 2, 9, Comprehensive",
	"5, PHYSICAL, 3, 9, Comprehensive",
	"5, PHYSICAL, 4, 9, Comprehensive",
	"5, PHYSICAL, 5, 9, Comprehensive",
	"5, PHYSICAL, 6, 9, Comprehensive",
	"5, PHYSICAL, 7, 9, Comprehensive"
);

my @mdm_results = (
	"0, MEDICAL DECISION MAKING, 1, Straightforward, , , , , , ",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 1, Straightforward, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, , , , , , ",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 2, Low Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , , , , ",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, , , , , , ",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 4, High Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , , , , , ",
	"0, MEDICAL DECISION MAKING, 5, , A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 5, , , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , , , , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, , , , , , ",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 2, Low Complexity, , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , , , , ",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, , , , , , ",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 4, High Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , , , , , ",
	"0, MEDICAL DECISION MAKING, 5, , A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 5, , , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , , , , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, A, , Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , , , , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , , Options Considered, , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, , , Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , A, , , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, , Options Considered, Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , A, Options Considered, , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, A, , Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , , , , ",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , , Options Considered, , ",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, , , Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , A, , , Level of Risk",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, , Options Considered, Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , A, Options Considered, , Level of Risk",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, A, , Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, , , , , , ",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, A, , , Options Considered, , ",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, , A, , , Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, , , A, , , Level of Risk",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, A, A, , Options Considered, Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, A, , A, Options Considered, , Level of Risk",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 4, High Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , , , , , ",
	"0, MEDICAL DECISION MAKING, 5, , A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 5, , , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , , , , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, A, , Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , , , , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , , Options Considered, , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, , , Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , A, , , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, , Options Considered, Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , A, Options Considered, , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, A, , Data Reviewed, Level of Risk",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , , , , ",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , , Options Considered, , ",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, , , Data Reviewed, ",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , A, , , Level of Risk",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, , Options Considered, Data Reviewed, ",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , A, Options Considered, , Level of Risk",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"3, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, A, , Data Reviewed, Level of Risk",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, , , , , , ",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, A, , , Options Considered, , ",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, , A, , , Data Reviewed, ",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, , , A, , , Level of Risk",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, A, A, , Options Considered, Data Reviewed, ",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, A, , A, Options Considered, , Level of Risk",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"3, MEDICAL DECISION MAKING, 4, High Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , , , , , ",
	"0, MEDICAL DECISION MAKING, 5, , A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 5, , , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , , , , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, A, , Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , , , , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , , Options Considered, , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, , , Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , A, , , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, , Options Considered, Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , A, Options Considered, , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, A, , Data Reviewed, Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , , , , ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , , Options Considered, , ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, , , Data Reviewed, ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , A, , , Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, , Options Considered, Data Reviewed, ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , A, Options Considered, , Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, A, , Data Reviewed, Level of Risk",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, , , , , , ",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, A, , , Options Considered, , ",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, , A, , , Data Reviewed, ",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, , , A, , , Level of Risk",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, A, A, , Options Considered, Data Reviewed, ",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, A, , A, Options Considered, , Level of Risk",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"4, MEDICAL DECISION MAKING, 4, High Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , , , , , ",
	"0, MEDICAL DECISION MAKING, 5, , A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 5, , , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , A, A, , Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , , , , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , , Options Considered, , ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, , , Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , , A, , , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, , Options Considered, Data Reviewed, ",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, , A, Options Considered, , Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"1, MEDICAL DECISION MAKING, 1, Straightforward, , A, A, , Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , , , , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , , Options Considered, , ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, , , Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , , A, , , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, , Options Considered, Data Reviewed, ",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, , A, Options Considered, , Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"2, MEDICAL DECISION MAKING, 2, Low Complexity, , A, A, , Data Reviewed, Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , , , , ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , , Options Considered, , ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, , , Data Reviewed, ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , , A, , , Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, , Options Considered, Data Reviewed, ",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, , A, Options Considered, , Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"4, MEDICAL DECISION MAKING, 3, Moderate Complexity, , A, A, , Data Reviewed, Level of Risk",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, , , , , , ",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, A, , , Options Considered, , ",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, , A, , , Data Reviewed, ",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, , , A, , , Level of Risk",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, A, A, , Options Considered, Data Reviewed, ",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, A, , A, Options Considered, , Level of Risk",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"5, MEDICAL DECISION MAKING, 4, High Complexity, , A, A, , Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , , , , , ",
	"0, MEDICAL DECISION MAKING, 5, , A, , , Options Considered, , ",
	"0, MEDICAL DECISION MAKING, 5, , , A, , , Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , , , A, , , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, , Options Considered, Data Reviewed, ",
	"0, MEDICAL DECISION MAKING, 5, , A, , A, Options Considered, , Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , A, A, A, Options Considered, Data Reviewed, Level of Risk",
	"0, MEDICAL DECISION MAKING, 5, , , A, A, , Data Reviewed, Level of Risk"
);

my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 0);

foreach my $cms (0..6) {
	$obj->{'hpi'} = $cms;
	my $res = join(", ", $obj->get_hpi($cms));
	my $test_res = $hpi_results[$cms];
	unless(ok($res eq $test_res, "Expected and actual HPI results match")) {
		diag("CMS: $cms");
		diag("Got: '$res', expected: '$test_res'");
	}
}

my $i;
foreach my $type (qw(HPI ROS HIS PHY MDM)) {
	foreach my $cms (0..6) {
		my $res = $obj->get_cms($type,$cms);
		my $test_res = $cms_results[$i];
		unless(ok($res == $test_res,"Expected and actual CMS results match")) {
			diag("Type: $type, CMS: $cms");
			diag("Got: $res, expected: $test_res");
		}
		$i++;
	}
}

foreach my $ros (0..15) {
	$obj->{'ros'} = $ros;
	my $res = join(", ", $obj->get_ros($ros));
	my $test_res = $ros_results[$ros];
	unless(ok($res == $test_res,"Expected and actual ROS results match")) {
		diag("ROS: $ros");
		diag("Got: '$res', expected: '$test_res'");
	}
}

$i = 0;
foreach my $score (0..5) {
	foreach my $ohis (0..3) {
		$obj->{'his'} = -$ohis;
		$obj->{'famhis'} = $ohis;
		$obj->{'sochis'} = $score;
		my $res = join(", ", $obj->get_his($score));
		my $test_res = $his_results[$i];
		unless(ok($res eq $test_res,"Expected and actual HIS results match")) {
			diag("Score: $score, his: -$ohis");
			diag("Got: '$res', expected: '$test_res'");
		}
		$i++;
	}
}

$i = 0;
foreach my $score (5..9) {
	foreach my $phy (0..7) {
		$obj->{'phy'} = $phy;
		$obj->{'com'} = $score;
		my $res = join(", ", $obj->get_phy($score));
		my $test_res = $phy_results[$i];
		unless(ok($res eq $test_res,"Expected and actual PHY results match")) {
			diag("Score: $score, phy: $phy");
			diag("Got: '$res', expected: '$test_res'");
		}
		$i++;
	}
}

$i = 0;
foreach my $score (0..5) {
	foreach my $mdm (1..5) {
		$obj->{'mdm'} = $mdm;

		foreach my $val ([undef,undef,undef], ["A",undef,undef], [undef,"A",undef], [undef,undef,"A"],
		                 ["A","A",undef], ["A",undef,"A"], ["A","A","A"],
		                 [undef,"A","A"]) {
			my ($opt_rev, $data_rev, $risk) = @{$val};
			$obj->{'opt_rev'} = $opt_rev;
			$obj->{'data_rev'} = $data_rev;
			$obj->{'risk'} = $risk;

			my $res = join(", ", $obj->get_mdm($score));
			my $test_res = $mdm_results[$i];
			unless(ok($res eq $test_res,"Expected and actual MDM results match")) {
				diag("Score: $score, mdm: $mdm, opt_rev: $opt_rev, data_rev: $data_rev, risk: $risk");
				diag("Got: '$res', expected: '$test_res'");
			}
			$i++;
		}
	}
}

ok($obj->get_caveat() eq 'Y', "Caveat is set to 'Y'");
@DATS = ();
$i = 0;
while (<DATA> && $i > 0) {
	push(@DATS, IBEX::EMR::emr_line($_));
	$i++;
}
my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 0);
ok($obj->get_caveat() eq '', "Caveat is empty");

# Now with mdm
my $test_dat = $DATS[-1];
my @flds = split(/\|/, $test_dat);
$flds[4] = '^D^A^B^C^MDM_Name1^MDM_Name1_Value1=F^G^H^MDM_Value1^J^K^MDM_Value1_Value1^M^N^O^P';
push(@DATS, IBEX::EMR::emr_line(join('|', @flds)));
$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^MDM_Value1_Value1^M^N^O^P';
push(@DATS, IBEX::EMR::emr_line(join('|', @flds)));
my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 1);
is($obj->{'mdm'}, 0, 'Got expected MDM value');

$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^567^M^N^O^P';
push(@DATS, IBEX::EMR::emr_line(join('|', @flds)));
my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 1);
is($obj->{'mdm'}, 4, 'Got expected MDM value');

$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^100^M^N^O^P';
$DATS[-1] = IBEX::EMR::emr_line(join('|', @flds));
my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 1);
is($obj->{'mdm'}, 0, 'Got expected MDM value');

$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^001^M^N^O^P';
$DATS[-1] = IBEX::EMR::emr_line(join('|', @flds));
my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 1);
is($obj->{'mdm'}, 0, 'Got expected MDM value');

$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^109^M^N^O^P';
$DATS[-1] = IBEX::EMR::emr_line(join('|', @flds));
my $obj = IBEX::CHARTSCORE->new(\@DATS, \@HPIS, 1);
is($obj->{'mdm'}, 1, 'Got expected MDM value');

$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^192^M^N^O^P';
$DATS[-1] = IBEX::EMR::emr_line(join('|', @flds));
my $obj = IBEX::CHARTSCORE->new(\@DATS, {}, 1);
is($obj->{'mdm'}, 2, 'Got expected MDM value');

$flds[4] = '^D^A^B^C^MDM_Name1^=F^G^H^MDM_Value1^J^K^239^M^N^O^P';
$DATS[-1] = IBEX::EMR::emr_line(join('|', @flds));
my $obj = IBEX::CHARTSCORE->new(\@DATS, undef, 1);
is($obj->{'mdm'}, 3, 'Got expected MDM value');

my $DB = IBEX::DB->create();
my @cli;
while(my $res = $DB->select_rows("SELECT * FROM cli WHERE ccminlos='Y'")) {
  push(@cli, $res->{'id'});
}
if(@cli) {
  $obj->{'cli'} = \@cli;
  is($obj->get_cli(), 'Y', 'get_cli() returned expected result');
} else {
  is($obj->get_cli(), 'N', 'get_cli() returned expected result');
}
$obj->{'cli'} = [];
is($obj->get_cli(), 'N', 'get_cli() returned expected result');


# Chart file data for testing IBEX::CHARTSCORE
__DATA__
20070524233814:748:|1|TRIAGE|COMPLAINT|^E=A&^sCOMPLAINT:^TRIAGEHEADER0=glass in right foot
20070524233814:748:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=4 - Less Urgent&^sADMISSION SOURCE:^TRIAGEHEADER4=Walk In&^sBED:^TRIAGEHEADER11=FAST
20070524233814:748:|1|TRIAGE|PREVIOUS VISIT ALLERGIES|^D=Nka
20070524233814:748:|3|HISTORY|MEDICAL HISTORY|^UAdditional history includes:^MEDICALINPUT=No past medical history.
20070524233814:748:|3|HISTORY|SURGICAL HISTORY|^U=Patient has had no previous surgical history.
20070524233814:748:|3|HISTORY|SOCIAL HISTORY|^U=Denies alcohol abuse, Denies tobacco abuse, Denies drug abuse.
20070524233814:748:|1|TRIAGE|ASSESSMENT:|^C Arrival Time:=2323&^CProvoked by:=walking &^D^qual=Pain qualities:&^D=sharp&^S=Pain scale: 6 out of 10^QX3130^U&^UOn-set was=4 days&^D^prov=Triage information provided by:&^D=patient&^CAdditional triage narrative:=stepped on broken glass 4 days ago, thinks it still may be in her foot no bleeding not red or swollen
20070524233814:748:|1|TRIAGE|LMP|^CLast menstrual period:=on now
20070524233814:748:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20070524233814
20070524233814:748|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20070524233814:748|1|TRIAGE|VITAL SIGNS|^sBP^TRIAGEHEADER12=109/69&^sPulse^TRIAGEHEADER13=60&^sResp^TRIAGEHEADER14=16&^sTemp^TRIAGEHEADER15=97.0&^sO2 Sat^TRIAGEHEADER17=99&^sTime^TRIAGEHEADER18=2337
20070524233800:748::::::::417316|216|CURRENT MEDICATIONS|Yasmin|
20070524234227:0|9|ADMIN|PATIENT DATA CHANGE|^s=A04 200705242242260927 by Interface&^s=Encounter Number: 808468107&^s=Payment: F&^s=Zip Code: 48036&^s=Language: (none)&^s=Race: 1&^s=SSN: 376117804
20070524234742:57|9|ADMIN|PATIENT DATA CHANGE|^s=  Resident changed from (none) to Thomas Jessup, PA-C
20070525001834:57::::::::::|204|RADIOLOGY INTERPRETATION|INTERPRETATION|^D^Extremity=Bones:^^U&^D^foot2=Right foot^^U&^D=No acute pathology noted at this time of the foot: no fracture, normal alignment, no foriegn body&^C^footfrac=no distinct foreign body noted&^D=Films reviewed by physician extender
20070525002033:57|17|INSTRUCTION|DISCHARGE|^s= FOREIGN BODY, SOFT TISSUE, NOT REMOVED
20070525002033:57|17|INSTRUCTION|FOLLOWUP|BRENT BOGGESS  M.D. 3570 SHATTUCK STREET HARITAGE FAMILY PHYSICANS SAGINAW MI 48603 989-792-5353
20070525002033:57|17|INSTRUCTION|SPECIAL|^s=Return if worse.  <LF>Tylenol or Advil for Pain.  <LF>Follow up with primary care physician.
20070525002033:57|17|INSTRUCTION|INSTRUCTIONS|St. Mary's of Michigan Emergency Care Center<BR>4599 Towne Center <BR>Saginaw, MI 48604<BR>989-497-3200<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR>BRENT BOGGESS  M.D.<BR>3570 SHATTUCK STREET<BR>HARITAGE FAMILY PHYSICANS<BR>SAGINAW MI 48603<BR>Phone: 989-792-5353<BR><BR><BR>SPECIAL INSTRUCTIONS<BR>Return if worse.  <BR>Tylenol or Advil for Pain.  <BR>Follow up with primary care physician.  <BR><BR><BR>MEDICAL INSTRUCTIONS<BR><BR>FOREIGN BODY, SOFT TISSUE, NOT REMOVED<BR>Foreign Body, Subcutaneous, Not Removed<BR><BR>GENERAL INFORMATION: <BR><BR>You have obtained a foreign body under your skin that the doctor has decided to leave there. The doctor feels that this object will cause you no harm and that removing the object may actually cause more damage than leaving the object under the skin. Frequently, the object will work its way to the surface and either come out on its own, or make removing it simple. Two very common foreign bodies seen in the Emergency Department are wood or metal slivers and BBs. This area may be painful for a couple of days. <BR><BR>INSTRUCTIONS:<BR><BR>1. Keep your dressing (bandage) clean and dry.  If the dressing gets wet it should be changed. If this happens, unwrap  it slowly and carefully. If the bandage sticks or starts to hurt, use warm water to gently loosen it. Pat the areas dry with a clean towel before putting on another dressing.<BR>2. If possible, keep the wound area raised to relieve soreness and swelling and promote healing.<BR>3. Keep the wound area dry for 24 hours.<BR>4. Clean the wound once a day gently with a cotton swab (Q-Tip) moistened with a mixture of half water and half hydrogen peroxide.<BR>5. Put Neosporin ointment (available at any pharmacy and many supermarkets without a prescription) on the wound twice a day, in the morning and in the evening.<BR>6. Do not soak the wound. Do not go swimming. If the wound is on your hand or arm do not wash dishes.<BR>7. Do not bump or overuse the injured area.<BR>8. If the wound is on the scalp, you may wash your hair gently after you get home.  Do not wash it again for a week.  You may then wash your hair daily, provided you do it gently.<BR><BR>GO TO THE NEAREST HOSPITAL EMERGENCY DEPARTMENT OR SEE YOUR DOCTOR IMMEDIATELY IF:<BR><BR>1. You have a fever of over 100.5 degrees F.<BR>2. Blood soaks through the dressing.<BR>3. You have persistent increased pain in the injured area.<BR>4. You have numbness or swelling at a point below the wound or cannot move a joint below the wound.<BR>5..You have redness, swelling, pus, a bad smell, or red streaks coming away from the wound. These are signs of infection.<BR><BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>St. Mary's of Michigan Emergency Care Center<BR>4599 Towne Center <BR>Saginaw, MI 48604<BR>989-497-3200<BR><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR>BRENT BOGGESS  M.D.<BR>3570 SHATTUCK STREET<BR>HARITAGE FAMILY PHYSICANS<BR>SAGINAW MI 48603<BR>Phone: 989-792-5353<BR><BR><BR>THE FOLLOWING SPECIAL INSTRUCTIONS WERE GIVEN<BR>Return if worse.  <BR>Tylenol or Advil for Pain.  <BR>Follow up with primary care physician.  <BR><BR><BR>THE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN<BR>FOREIGN BODY, SOFT TISSUE, NOT REMOVED<BR><BR>____________________<BR><BR><BR>During your visit with us, you may have been given medications to manage your pain and/or assist in making you comfortable. Such medications can impair your ability to drive and operatate machinery. We recommend that all discharged patients have a responsible adult drive them home and stay with them until the effects of such medications have worn off.<BR><BR>Additionally, if you are taking birth control medication, it is also possible that any such medications that you may have been given could adversly effect the functionality of your birth control medication.<BR><BR>Please ask your nurse or physician if you are unclear regarding this information. <BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Nurse<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!
20070525010234:57:5962|15|PRESCRIPTION|Tylenol with Codeine #3|^s=Tablet : 300 mg-30 mg : Oral=Quantity: ***1*** Unit:  Route: Oral Schedule: every 4 to 6 hours Dispense: ***20***
20070525010247:57|-1|||25
20070525023214:57::::::::::|415|HPI BLANK|CHIEF COMPLAINT|^U=right foot pain<LF>HPI:  The patient is a 21 year old white female who was walking in her apartment when she thinks she stepped on a piece of a broken beer bottle.  The patient has had continued pain to the right foot and she was concerned that there may be a piece of glass in the foot.  The patient has otherwise been in good health.  The patient describes her foot pain as a sharp pain which she rates at the level of 6 on a scale of 10.  This injury occurred four days ago.
20070525023214:57::::::::::|415|HPI BLANK|HISTORIAN|^D=History obtained from patient
20070525023214:57::::::::::|415|HPI BLANK|TIME COURSE|^D=Onset of symptoms reported as sudden^^U&^UOnset was=4 days ago &^D=Complaint is persistent^^U
20070525023214:57::::::::::|415|HPI BLANK|SEVERITY|^SMaximum severity is=moderate^^U^&^SCurrently=symptoms are moderate^^U^
20070525023234:57::::::::::|2|ROS|CONSTITUTIONAL|^D^Feverneg=No fever&^D^Chillsneg=No chills
20070525023234:57::::::::::|2|ROS|EYES|^D^Eyerednessneg=No eye redness
20070525023234:57::::::::::|2|ROS|ENT|^D^URISXneg=No URI symptoms&^D^Stridorneg=No stridor&^D^Droolingneg=No drooling&^D^Hoarsenessneg=No hoarseness
20070525023234:57::::::::::|2|ROS|CARDIOVASCULAR|^D^Chestpainneg=No chest pain
20070525023234:57::::::::::|2|ROS|GI|^D^Abdominalpainneg=No abdominal pain
20070525023234:57::::::::::|2|ROS|GENITOURINARY FEMALE|^D^UTISymptomsneg=No UTI symptoms&^D^Pregnancyneg=No pregnancy
20070525023234:57::::::::::|2|ROS|MUSCULOSKELETAL|^D^Jointpainpos=Historian reports joint pain^^U&^D^Injurypos=Historian reports injury^^U&^D^Neckpainneg=No neck pain&^D^Backpainneg=No back pain&^D^Deformityneg=No deformity&^D^Fallneg=No fall
20070525023234:57::::::::::|2|ROS|SKIN|^D^Skinlesionspos=Historian reports skin lesions^^U&^D^Indurationneg=No induration&^D^Cellulitisneg=No cellulitis
20070525023234:57::::::::::|2|ROS|NEUROLOGIC|^D^Parathesiasneg=No parethesias&^D^Focalweaknessneg=No focal weakness&^D^Sensorychangesneg=No sensory changes
20070525023242:57::::::::::|3|HISTORY|FAMILY HISTORY|^D=Family history is not contributory to this case
20070525023242:57::::::::::|3|HISTORY|NOTES|^D=Nursing records reviewed
20070525023345:57::::::::::|4|PHYSICAL EXAM|CONSTITUTIONAL|^D^Review3=Vital signs reviewed&^D^AO33=Alert and oriented X 3&^SO2 Sat=99%^QX61&^D=Patient appears uncomfortable^^U
20070525023345:57::::::::::|4|PHYSICAL EXAM|HEAD|^D^head1=Atraumatic&^D^head2=Normal cephalic
20070525023345:57::::::::::|4|PHYSICAL EXAM|EYES|^D^Sclera2=Sclera normal&^D^Conjunct2=Conjunctiva are normal
20070525023345:57::::::::::|4|PHYSICAL EXAM|LOWER EXTREMITY|^D^leInspect=Inspection normal&^D^leCCE=No cyanosis/clubbing/edema&^D^leCCE2=No calf tenderness&^U^bodymarkextreml=the patient has a very small puncture wound to the sole of the right foot over the ball of the foot.  There is no active bleeding from this point.  There is no evidence of erythema or purulent discharge.  There is no evidence of a palpable foreign body.  The right lower extremity is neurovascularly intact.
20070525023345:57::::::::::|4|PHYSICAL EXAM|NEURO|^D^motorxbv^^=Motor exam normal&^D^sensxnorm^^=Sensory exam normal
20070525023345:57::::::::::|4|PHYSICAL EXAM|SKIN|^D^Palp2=Skin is warm and dry&^D^Palp3=No rash or induration&^U^Extra notes:=small puncture wound to the sole of the right foot.
20070525023345:57::::::::::|4|PHYSICAL EXAM|PSYCHIATRIC|^D^OX3=Oriented X 3&^D^Naffect=Normal affect
20070525023428:57::::::::::|202|DOCTOR NOTES|TEXT|^U=the x-ray shows no evidence of a distinct retained foreign body.  The patient was instructed to use Tylenol or Motrin for pain and to watch for signs of infection.  The patient was instructed to follow-up with her primary care physician.  The patient was discharged in good condition and without further complications.  <LF>The care of this patient was over seen by the attending emergency department physician who agreed with the treatment plan and disposition as described above.
20070525023428:57::::::::::|202|DOCTOR NOTES|INTERVENTIONS|^S=O2 Sat normal
20070525023428:57::::::::::|202|DOCTOR NOTES|INTERVENTIONS|^S=
20070525023428:57::::::::::|202|DOCTOR NOTES|INTERVENTIONS|^E=
20070525023428:57::::::::::|202|DOCTOR NOTES|DATA REVIEWED|^D=Reviewed radiology films
20070525023428:57::::::::::|202|DOCTOR NOTES|PATIENT STATUS|^D^102=Patient's status is unchanged since admission
20070525023428:57::::::::::|202|DOCTOR NOTES|PATIENT PLAN|^D=The patient will be discharged&^D=The patient will follow up with primary care physician
20070525023452:57|18|DIAGNOSIS|FINAL|^SPRIMARY:=1.  Acute right foot pain, partial wound, possible subcutaneous foreign body^^U
20070525023457:57|-1|||54
20070525023457:57|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20070525023520:57|-1|||55
20070525023520:57|18|DIAGNOSIS|FINAL|^SPRIMARY:=1.  Acute right foot pain, puncture wound, possible subcutaneous foreign body^^U
20070525023531:57|16|DISPOSITION|PATIENT|^s=Disposition:    Treated and Released&^s=Condition: Stable
20070525023648:204|16|DISPOSITION|PATIENT|^s=Remove from ER
20070525023652:0|7|ADMIN|CHART PRINT|^s=Text interface send
20070525130757:2542::::262c:::::::20070525101744|1133|VITAL SIGNS|VITAL SIGNS|^CBP:^VVEBPS=1&^C/^VVEBPD=1&^CPulse:^VVEPulse=1&^CResp:^VVEResp=1&^CTemp:^VVETemp=1&^CPain:^VVEPain=1&^CO2 sat:^VVEO21=1&^C^VVEO22=1
20070525130757:2542::::522394f8:::::::20070525101744|11|FLOWSHEET||1/1^1^1^1^1^1 on 1^5/25/2007 10:17
20070525130844:2542::::0d84:::::::20070525101744|1133|VITAL SIGNS|VITAL SIGNS|^CBP:^VVEBPS=1&^C/^VVEBPD=1&^CPulse:^VVEPulse=1&^CResp:^VVEResp=1&^CTemp:^VVETemp=1&^CPain:^VVEPain=1&^CO2 sat:^VVEO21=1&^C^VVEO22=1
20070525130844:2542::::1032344e:::::::20070525101744|11|FLOWSHEET||1/1^1^1^1^1^1 on 1^5/25/2007 10:17
20070529130247:2542:::::::::::20070529130239|800|O2SAT INTERPRETATION|O2SAT|^S^O2 SAT:=O2 saturation reading 97%^deletethiscode61&^SO2 AMT:=.5L^deletethiscode1347&^S=O2 Sat normal&^S=None needed
20070529130306:2542:15829718&::::::::::20070529130253|201|EKG INTERPRETATION|MONITOR STRIP|^D=Interpreted by ED Physician&^CAt:^bd=1515&^SCardiac Monitor Strip interpretation is=Atrial Flutter^QX7268&^S^ectop=with multifocal premature ventricular contractions^QX354^U&^S=ST elevation noted^QX1491^U&^SRate is=normal&^URate=56&^d^bpm=beats per minute
20070601091532:2542::::aec8:::::::20070601091520|11|FLOWSHEET||0/0^0^0^0^0^0^6/1/2007 09:15
20070604080251:799:16330107|210|MEDICATION SERVICE|Basic Vitamins Brewers Yeast|^s=Order: Basic Vitamins Brewers Yeast (Brewers Yeast) : 4  : IVPB<LF>Time: 4 Repeat: 4<LF>Notes: a <LF>Ordered by: Shari Medina<LF>Entered by: Ray Rarey Mon Jun 04 2007 08:02
20070604080251:799:16330107::::::::::20070604080251|210|MEDICATION SERVICE|Basic Vitamins Brewers Yeast|^s=Order: Basic Vitamins Brewers Yeast (Brewers Yeast) : 4  : IVPB<LF>Time: 4 Repeat: 4<LF>Notes: a <LF>Ordered by: Shari Medina<LF>Entered by: Ray Rarey Mon Jun 04 2007 08:02 <LF>Acknowledged by: Ray Rarey Mon Jun 04 2007 08:02
20070604080258:2542|-1|||155
20070604081139:2542:16331091&16330818&:::::::::16330107:20070604080251|210|MEDICATION SERVICE|Basic Vitamins Brewers Yeast|^S^chestpainbb^QX865=On a scale 0-10 patient rates pain as 4^QX3130^U&^D=Distal CMS intact&^D^vcNO=Vomiting stopped&^D=Constipation continues&^D^sinst0=Advised not to ambulate without assistance&^D^sinst1=Patient in position of comfort&^D^sinst2=Side rails up&^D^sinst3=Cart in lowest position&^D^sinst4=Family at bedside&^C^TEXT2=Test pain scale
20070604104935:2542::::::::::16330107:20070604080251|210|MEDICATION SERVICE|Basic Vitamins Brewers Yeast|^D^sinst0=Advised not to ambulate without assistance&^D^sinst1=Patient in position of comfort&^D^sinst2=Side rails up&^D^sinst3=Cart in lowest position&^D^sinst4=Family at bedside
20070614144013:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=g^^U
20070614144013:2542|16|DISPOSITION|PATIENT|^s=Disposition: Home
20070620074053:2542|9|ADMIN|PATIENT DATA CHANGE|^s=Urgency: (none)&^s=Withdraw Consent: N
20070625111907:2932|-1|||56
20070625111907:2932|-1|||204
20070625111907:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=BICYCLIST INJURED (fall, not hit by car)^^U&^SADDITIONAL:=g^^U
20070625111912:2932|-1|||216
20070625111912:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=g^^U
20070625111915:2932|-1|||217
20070625111915:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20070625111919:2932|-1|||218
20070625111919:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=CHF (HYPERTENSIVE HEART DISEASE)^^U
20070625111930:2932|-1|||219
20070625111930:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=Amebiasis infection^^U&^SADDITIONAL:=CHF (HYPERTENSIVE HEART DISEASE)^^U
20070625111935:2932|-1|||220
20070625111935:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food Poisoning - Shigella^^U&^SADDITIONAL:=Amebiasis infection, CHF (HYPERTENSIVE HEART DISEASE)^^U
20070625111941:2932|-1|||221
20070625111941:2932|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Amebiasis infection, CHF (HYPERTENSIVE HEART DISEASE)^^U
20070629061402:2932|9|ADMIN|PATIENT DATA CHANGE|^s=  Attending changed from (none) to Ray (Phys) Rarey
20070629061820:2542|9|ADMIN|PATIENT DATA CHANGE|^s=  Attending changed from Ray (Phys) Rarey to Shari Medina
20070629062504:2932|9|ADMIN|PATIENT DATA CHANGE|^s=  Attending changed from Shari Medina to Ray (Phys) Rarey
20070629063932:2542:18485613|6|ADMIN|DIGITAL SIGNATURE|^C=Rarey, Ray&66de9af13a3da6dc037533c8223405a4f7e2cfe7
200706290706:2542|9|ADMIN|PATIENT DATA CHANGE|^s=Attending changed from Rarey Ray (Phys) to Robb Candice
20070702131326:2542:18768385|15|PRESCRIPTION|Aspirin|^s=Powder : - : Compounding=Quantity: ***1*** Unit: 1 Route: Compounding Schedule: 1 to 2 times a day Dispense: ***1***<LF>POTENTIAL MINOR INTERACTION: Capsicum<LF>POTENTIAL MODERATE INTERACTION: HalfLytely and Bisacodyl
20070702131426:2542:18768881|15|PRESCRIPTION|Benadryl|^s=Capsule : 25 Mg : Oral=Quantity: ***4*** Unit: 4 Route: Oral Schedule: 3 times a day (before meals) Dispense: ***4***<LF>POTENTIAL MODERATE INTERACTION: Abilify<LF>POTENTIAL SEVERE INTERACTION: HalfLytely and Bisacodyl
20070702131832:2542:18768291|15|PRESCRIPTION|Xanax|^s=Tablet : 0.25 Mg : Oral=Quantity: ***5*** Unit: 5 Route: Oral Schedule: 2 times a day (after meals) Dispense: ***5***<LF>POTENTIAL MODERATE INTERACTION: Abilify<LF>POTENTIAL MINOR INTERACTION: HalfLytely and Bisacodyl
20070702132103:2542:18768638|15|PRESCRIPTION|Xanax|^s=Tablet : 0.25 Mg : Oral=Quantity: ***5*** Unit: 5 Route: Oral Schedule: 2 times a day (after meals) Dispense: ***5***<LF>POTENTIAL MODERATE INTERACTION: Abilify<LF>POTENTIAL MINOR INTERACTION: HalfLytely and Bisacodyl
20070702132636:2542:18769610|15|PRESCRIPTION|Xanax|^s=Tablet : 0.25 Mg : Oral=Quantity: ***5*** Unit: 5 Route: Oral Schedule: 2 times a day (after meals) Dispense: ***5***<LF>POTENTIAL MODERATE INTERACTION: Abilify<LF>POTENTIAL MINOR INTERACTION: HalfLytely and Bisacodyl
20070702134348:2542:18770506|15|PRESCRIPTION|Xanax|^s=Tablet : 0.25 Mg : Oral=Quantity: ***5*** Unit: 5 Route: Oral Schedule: 2 times a day (after meals) Dispense: ***5***<LF>POTENTIAL MODERATE INTERACTION: Abilify<LF>POTENTIAL MINOR INTERACTION: HalfLytely and Bisacodyl
20070702135233:2542:18770564|15|PRESCRIPTION|Xanax|^s=Tablet : 0.25 Mg : Oral=Quantity: ***5*** Unit: 5 Route: Oral Schedule: 2 times a day (after meals) Dispense: ***5***<LF>POTENTIAL MODERATE INTERACTION: Abilify<LF>POTENTIAL MINOR INTERACTION: HalfLytely and Bisacodyl
20070702142343:2542|9|ADMIN|PATIENT DATA CHANGE|^s=Date of Birth: Apr 11, 1989
20070604080251:799:16330107::::::::::20070703103700|210|MEDICATION SERVICE|Basic Vitamins Brewers Yeast|^s=Order: Basic Vitamins Brewers Yeast (Brewers Yeast) : 4  : IVPB<LF>Time: 4 Repeat: 4<LF>Notes: a <LF>Ordered by: Shari Medina<LF>Entered by: Ray Rarey Mon Jun 04 2007 08:02 <LF>Acknowledged by: Ray Rarey Mon Jun 04 2007 08:02 <LF>Documented as given by: Ray Rarey Tue Jul 03, 2007 10:37 <LF>Patient, Medication, Dose, Route and Time verified prior to administration.<LF>  MEDICATION
20070703103704:2542|-1|||156
20070705074105:2542:19007510|6|ADMIN|DIGITAL SIGNATURE|^C=Rarey, Ray&b38cb5b00c402f4fe446b5527b8415c088e3c604
20070705074143:2542:::::::::::20070705074139|2|ROS|CONSTITUTIONAL|^D^Fatiguepos=Historian reports fatigue^^U&^D^Nightsweatspos=Historian reports night sweats^^U
20070705074149:2542:::::::::::20070705074139|2|ROS|CONSTITUTIONAL|^D^Fatiguepos=Historian reports fatigue^^U&^D^Nightsweatspos=Historian reports night sweats^^U
20070705092537:2542:19013867|6|ADMIN|DIGITAL SIGNATURE|^C=Rarey, Ray&b51afb607267ad0d1c3439291c89e430751fa298
20070705092602:2542:::::::::::20070705092559|2|ROS|CONSTITUTIONAL|^D^Chillspos=Historian reports chills^^U&^D^malaisemalaise568pos=Historian reports malaise^^U
20070705092611:2542:19013498|6|ADMIN|DIGITAL SIGNATURE|^C=Rarey, Ray&fc1499e39bdb48962f2c81945a934b2c8a34f733
20070705104227:2542:::::::::::20070705104221|2|ROS|CONSTITUTIONAL|^D^Fatiguepos=Historian reports fatigue^^U&^D^Nightsweatspos=Historian reports night sweats^^U
20070709094715:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709094715:2542:|2|ROS|CONSTITUTIONAL|^D^Chillspos=Historian reports chills^^U
20070709094715:2542:|2|ROS|CARDIOVASCULAR|^D^Chestpainneg=No chest pain
20070709094715:2542:|2|ROS|RESPIRATORY|^D^Sputumneg=No sputum^^U
20070709094715:2542:|2|ROS|GI|^D^Abdominalpainneg=No abdominal pain
20070709094715:2542:|2|ROS|GENITOURINARY FEMALE|^D^UTISymptomsneg=No UTI symptoms
20070709094715:2542:|2|ROS|MUSCULOSKELETAL|^D^Fallneg=No fall&^D^Injuryneg=No injury
20070709094715:2542:|2|ROS|SKIN|^D^Rashneg=No rash
20070709094715:2542:|2|ROS|NEUROLOGIC|^D^aHeadacheneg=No headache
20070709094715:2542:|2|ROS|ALL SYSTEMS NEGATIVE|^n^2rt=All relevant systems reviewed and all negative except for the above
20070709094715:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709094715:2542:|4|PHYSICAL EXAM|CONSTITUTIONAL|^D^Review3=Vital signs reviewed&^D^AO33=Alert and oriented X 3&^D=Patient appears uncomfortable^^U
20070709094715:2542:|4|PHYSICAL EXAM|HEAD|^D^head1=Atraumatic&^D^head2=Normocephalic
20070709094715:2542:|4|PHYSICAL EXAM|EYES|^D^eye002=No discharge from eye&^D^Sclera2=Sclera normal&^D^Conjunct2=Conjunctiva are normal
20070709094715:2542:|4|PHYSICAL EXAM|ENT|^D^ent01=Ears normal to inspection&^D^ent02=Nose examination normal&^D^ent04=Mucous membranes pink, moist, normal in color
20070709094715:2542:|4|PHYSICAL EXAM|NECK|^D^necks0=Normal ROM&^D^ntend^^=Cervical spine non-tender
20070709094715:2542:|4|PHYSICAL EXAM|RESPIRATORY/CHEST|^D^ChestNTa=Chest is non-tender&^D^BSNa=Breath sounds normal&^D^NoRDa=No respiratory distress
20070709094715:2542:|4|PHYSICAL EXAM|CARDIOVASCULAR|^D^CARDIO2=Heart sounds normal&^D^CARDIO3=No extremity edema
20070709094715:2542:|4|PHYSICAL EXAM|ABDOMEN|^D^abdomentender^^=Abdomen is non-tender&^D^ABD2=No masses&^D^ABD3=Bowel sounds normal&^D^ABD4=No distension&^D^peritoneal^^=No peritoneal signs
20070709094715:2542:|4|PHYSICAL EXAM|BACK|^D^neck7t=There is no CVA Tenderness&^D^norminsp=Normal inspection
20070709094715:2542:|4|PHYSICAL EXAM|UPPER EXTREMITY|^D^Inspect=Inspection normal&^D^CCE=No cyanosis/clubbing/edema&^D^uenormrom=Normal range of motion
20070709094715:2542:|4|PHYSICAL EXAM|LOWER EXTREMITY|^D^leInspect=Inspection normal&^D^leCCE=No cyanosis/clubbing/edema&^D^leCCE2=No calf tenderness&^D^leROMb=Normal range of motion
20070709094715:2542:|4|PHYSICAL EXAM|SKIN|^D^Palp2=Skin is warm and dry&^D^Palp3=No rash or induration
20070709094715:2542:|4|PHYSICAL EXAM|PSYCHIATRIC|^D^Naffect=Normal affect
20070709094715:2542:|202|DOCTOR NOTES|TEXT|^U=Clinical impression: Influenza.<LF>The patient will be treated with antiviral medications, as it is within the appropriate time window for treatment and the patient has no contraindications.  The patient is nontoxic, in no respiratory distress, and I can find no indication for admission.
20070709125215:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709125215:2542:|2|ROS|CONSTITUTIONAL|^D^Chillspos=Historian reports chills^^U
20070709125215:2542:|2|ROS|CARDIOVASCULAR|^D^Chestpainneg=No chest pain
20070709125215:2542:|2|ROS|RESPIRATORY|^D^Sputumneg=No sputum^^U
20070709125215:2542:|2|ROS|RESPIRATORY|^N^Sputumneg=No sputum!^^U
20070709125215:2542:|2|ROS|GI|^D^Abdominalpainneg=No abdominal pain
20070709125215:2542:|2|ROS|GENITOURINARY FEMALE|^D^UTISymptomsneg=No UTI symptoms
20070709125215:2542:|2|ROS|MUSCULOSKELETAL|^D^Fallneg=No fall&^D^Injuryneg=No injury
20070709125215:2542:|2|ROS|SKIN|^D^Rashneg=No rash
20070709125215:2542:|2|ROS|NEUROLOGIC|^D^aHeadacheneg=No headache
20070709125215:2542:|2|ROS|ALL SYSTEMS NEGATIVE|^n^2rt=All relevant systems reviewed and all negative except for the above
20070709125215:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709125215:2542:|4|PHYSICAL EXAM|CONSTITUTIONAL|^D^Review3=Vital signs reviewed&^D^AO33=Alert and oriented X 3&^D=Patient appears uncomfortable^^U
20070709125215:2542:|4|PHYSICAL EXAM|HEAD|^D^head1=Atraumatic&^D^head2=Normocephalic
20070709125215:2542:|4|PHYSICAL EXAM|EYES|^D^eye002=No discharge from eye&^D^Sclera2=Sclera normal&^D^Conjunct2=Conjunctiva are normal
20070709125215:2542:|4|PHYSICAL EXAM|ENT|^D^ent01=Ears normal to inspection&^D^ent02=Nose examination normal&^D^ent04=Mucous membranes pink, moist, normal in color
20070709125215:2542:|4|PHYSICAL EXAM|NECK|^D^necks0=Normal ROM&^D^ntend^^=Cervical spine non-tender
20070709125215:2542:|4|PHYSICAL EXAM|RESPIRATORY/CHEST|^D^ChestNTa=Chest is non-tender&^D^BSNa=Breath sounds normal&^D^NoRDa=No respiratory distress
20070709125215:2542:|4|PHYSICAL EXAM|CARDIOVASCULAR|^D^CARDIO2=Heart sounds normal&^D^CARDIO3=No extremity edema
20070709125215:2542:|4|PHYSICAL EXAM|ABDOMEN|^D^abdomentender^^=Abdomen is non-tender&^D^ABD2=No masses&^D^ABD3=Bowel sounds normal&^D^ABD4=No distension&^D^peritoneal^^=No peritoneal signs
20070709125215:2542:|4|PHYSICAL EXAM|BACK|^D^neck7t=There is no CVA Tenderness&^D^norminsp=Normal inspection
20070709125215:2542:|4|PHYSICAL EXAM|UPPER EXTREMITY|^D^Inspect=Inspection normal&^D^CCE=No cyanosis/clubbing/edema&^D^uenormrom=Normal range of motion
20070709125215:2542:|4|PHYSICAL EXAM|LOWER EXTREMITY|^D^leInspect=Inspection normal&^D^leCCE=No cyanosis/clubbing/edema&^D^leCCE2=No calf tenderness&^D^leROMb=Normal range of motion
20070709125215:2542:|4|PHYSICAL EXAM|SKIN|^D^Palp2=Skin is warm and dry&^D^Palp3=No rash or induration
20070709125215:2542:|4|PHYSICAL EXAM|PSYCHIATRIC|^D^Naffect=Normal affect
20070709125215:2542:|202|DOCTOR NOTES|TEXT|^U=Clinical impression: Influenza.<LF>The patient will be treated with antiviral medications, as it is within the appropriate time window for treatment and the patient has no contraindications.  The patient is nontoxic, in no respiratory distress, and I can find no indication for admission.
20070709125501:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709125501:2542:|2|ROS|CONSTITUTIONAL|^D^Chillspos=Historian reports chills^^U
20070709125501:2542:|2|ROS|CARDIOVASCULAR|^D^Chestpainneg=No chest pain
20070709125501:2542:|2|ROS|RESPIRATORY|^D^Sputumneg=No sputum^^U
20070709125501:2542:|2|ROS|GI|^D^Abdominalpainneg=No abdominal pain
20070709125501:2542:|2|ROS|GENITOURINARY FEMALE|^D^UTISymptomsneg=No UTI symptoms
20070709125501:2542:|2|ROS|MUSCULOSKELETAL|^D^Fallneg=No fall&^D^Injuryneg=No injury
20070709125501:2542:|2|ROS|SKIN|^D^Rashneg=No rash
20070709125501:2542:|2|ROS|NEUROLOGIC|^D^aHeadacheneg=No headache
20070709125501:2542:|2|ROS|ALL SYSTEMS NEGATIVE|^n^2rt=All relevant systems reviewed and all negative except for the above
20070709125501:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709125501:2542:|4|PHYSICAL EXAM|CONSTITUTIONAL|^D^Review3=Vital signs reviewed&^D^AO33=Alert and oriented X 3&^D=Patient appears uncomfortable^^U
20070709125501:2542:|4|PHYSICAL EXAM|HEAD|^D^head1=Atraumatic&^D^head2=Normocephalic
20070709125501:2542:|4|PHYSICAL EXAM|EYES|^D^eye002=No discharge from eye&^D^Sclera2=Sclera normal&^D^Conjunct2=Conjunctiva are normal
20070709125501:2542:|4|PHYSICAL EXAM|ENT|^D^ent01=Ears normal to inspection&^D^ent02=Nose examination normal&^D^ent04=Mucous membranes pink, moist, normal in color
20070709125501:2542:|4|PHYSICAL EXAM|NECK|^D^necks0=Normal ROM&^D^ntend^^=Cervical spine non-tender
20070709125501:2542:|4|PHYSICAL EXAM|RESPIRATORY/CHEST|^D^ChestNTa=Chest is non-tender&^D^BSNa=Breath sounds normal&^D^NoRDa=No respiratory distress
20070709125501:2542:|4|PHYSICAL EXAM|CARDIOVASCULAR|^D^CARDIO2=Heart sounds normal&^D^CARDIO3=No extremity edema
20070709125501:2542:|4|PHYSICAL EXAM|ABDOMEN|^D^abdomentender^^=Abdomen is non-tender&^D^ABD2=No masses&^D^ABD3=Bowel sounds normal&^D^ABD4=No distension&^D^peritoneal^^=No peritoneal signs
20070709125501:2542:|4|PHYSICAL EXAM|BACK|^D^neck7t=There is no CVA Tenderness&^D^norminsp=Normal inspection
20070709125501:2542:|4|PHYSICAL EXAM|UPPER EXTREMITY|^D^Inspect=Inspection normal&^D^CCE=No cyanosis/clubbing/edema&^D^uenormrom=Normal range of motion
20070709125501:2542:|4|PHYSICAL EXAM|LOWER EXTREMITY|^D^leInspect=Inspection normal&^D^leCCE=No cyanosis/clubbing/edema&^D^leCCE2=No calf tenderness&^D^leROMb=Normal range of motion
20070709125501:2542:|4|PHYSICAL EXAM|SKIN|^D^Palp2=Skin is warm and dry&^D^Palp3=No rash or induration
20070709125501:2542:|4|PHYSICAL EXAM|PSYCHIATRIC|^D^Naffect=Normal affect
20070709125501:2542:|202|DOCTOR NOTES|TEXT|^U=Clinical impression: Influenza.<LF>The patient will be treated with antiviral medications, as it is within the appropriate time window for treatment and the patient has no contraindications.  The patient is nontoxic, in no respiratory distress, and I can find no indication for admission.
20070709125623:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709125623:2542:|2|ROS|CONSTITUTIONAL|^D^Chillspos=Historian reports chills^^U
20070709125623:2542:|2|ROS|CARDIOVASCULAR|^D^Chestpainneg=No chest pain
20070709125623:2542:|2|ROS|RESPIRATORY|^D^Sputumneg=No sputum^^U
20070709125623:2542:|2|ROS|GI|^D^Abdominalpainneg=No abdominal pain
20070709125623:2542:|2|ROS|GENITOURINARY FEMALE|^D^UTISymptomsneg=No UTI symptoms
20070709125623:2542:|2|ROS|MUSCULOSKELETAL|^D^Fallneg=No fall&^D^Injuryneg=No injury
20070709125623:2542:|2|ROS|SKIN|^D^Rashneg=No rash
20070709125623:2542:|2|ROS|NEUROLOGIC|^D^aHeadacheneg=No headache
20070709125623:2542:|2|ROS|ALL SYSTEMS NEGATIVE|^n^2rt=All relevant systems reviewed and all negative except for the above
20070709125623:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709125623:2542:|4|PHYSICAL EXAM|CONSTITUTIONAL|^D^Review3=Vital signs reviewed&^D^AO33=Alert and oriented X 3&^D=Patient appears uncomfortable^^U
20070709125623:2542:|4|PHYSICAL EXAM|HEAD|^D^head1=Atraumatic&^D^head2=Normocephalic
20070709125623:2542:|4|PHYSICAL EXAM|EYES|^D^eye002=No discharge from eye&^D^Sclera2=Sclera normal&^D^Conjunct2=Conjunctiva are normal
20070709125623:2542:|4|PHYSICAL EXAM|ENT|^D^ent01=Ears normal to inspection&^D^ent02=Nose examination normal&^D^ent04=Mucous membranes pink, moist, normal in color
20070709125623:2542:|4|PHYSICAL EXAM|NECK|^D^necks0=Normal ROM&^D^ntend^^=Cervical spine non-tender
20070709125623:2542:|4|PHYSICAL EXAM|RESPIRATORY/CHEST|^D^ChestNTa=Chest is non-tender&^D^BSNa=Breath sounds normal&^D^NoRDa=No respiratory distress
20070709125623:2542:|4|PHYSICAL EXAM|CARDIOVASCULAR|^D^CARDIO2=Heart sounds normal&^D^CARDIO3=No extremity edema
20070709125623:2542:|4|PHYSICAL EXAM|ABDOMEN|^D^abdomentender^^=Abdomen is non-tender&^D^ABD2=No masses&^D^ABD3=Bowel sounds normal&^D^ABD4=No distension&^D^peritoneal^^=No peritoneal signs
20070709125623:2542:|4|PHYSICAL EXAM|BACK|^D^neck7t=There is no CVA Tenderness&^D^norminsp=Normal inspection
20070709125623:2542:|4|PHYSICAL EXAM|UPPER EXTREMITY|^D^Inspect=Inspection normal&^D^CCE=No cyanosis/clubbing/edema&^D^uenormrom=Normal range of motion
20070709125623:2542:|4|PHYSICAL EXAM|LOWER EXTREMITY|^D^leInspect=Inspection normal&^D^leCCE=No cyanosis/clubbing/edema&^D^leCCE2=No calf tenderness&^D^leROMb=Normal range of motion
20070709125623:2542:|4|PHYSICAL EXAM|SKIN|^D^Palp2=Skin is warm and dry&^D^Palp3=No rash or induration
20070709125623:2542:|4|PHYSICAL EXAM|PSYCHIATRIC|^D^Naffect=Normal affect
20070709125623:2542:|202|DOCTOR NOTES|TEXT|^U=Clinical impression: Influenza.<LF>The patient will be treated with antiviral medications, as it is within the appropriate time window for treatment and the patient has no contraindications.  The patient is nontoxic, in no respiratory distress, and I can find no indication for admission.
20070709132526:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709132526:2542:|2|ROS|CONSTITUTIONAL|^D^Chillspos=Historian reports chills^^U
20070709132526:2542:|2|ROS|CARDIOVASCULAR|^D^Chestpainneg=No chest pain
20070709132526:2542:|2|ROS|RESPIRATORY|^D^Sputumneg=No sputum^^U
20070709132526:2542:|2|ROS|GI|^D^Abdominalpainneg=No abdominal pain
20070709132526:2542:|2|ROS|GENITOURINARY FEMALE|^D^UTISymptomsneg=No UTI symptoms
20070709132526:2542:|2|ROS|MUSCULOSKELETAL|^D^Fallneg=No fall&^D^Injuryneg=No injury
20070709132526:2542:|2|ROS|SKIN|^D^Rashneg=No rash
20070709132526:2542:|2|ROS|NEUROLOGIC|^D^aHeadacheneg=No headache
20070709132526:2542:|2|ROS|ALL SYSTEMS NEGATIVE|^n^2rt=All relevant systems reviewed and all negative except for the above
20070709132526:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709132526:2542:|4|PHYSICAL EXAM|CONSTITUTIONAL|^D^Review3=Vital signs reviewed&^D^AO33=Alert and oriented X 3&^D=Patient appears uncomfortable^^U
20070709132526:2542:|4|PHYSICAL EXAM|HEAD|^D^head1=Atraumatic&^D^head2=Normocephalic
20070709132526:2542:|4|PHYSICAL EXAM|EYES|^D^eye002=No discharge from eye&^D^Sclera2=Sclera normal&^D^Conjunct2=Conjunctiva are normal
20070709132526:2542:|4|PHYSICAL EXAM|ENT|^D^ent01=Ears normal to inspection&^D^ent02=Nose examination normal&^D^ent04=Mucous membranes pink, moist, normal in color
20070709132526:2542:|4|PHYSICAL EXAM|NECK|^D^necks0=Normal ROM&^D^ntend^^=Cervical spine non-tender
20070709132526:2542:|4|PHYSICAL EXAM|RESPIRATORY/CHEST|^D^ChestNTa=Chest is non-tender&^D^BSNa=Breath sounds normal&^D^NoRDa=No respiratory distress
20070709132526:2542:|4|PHYSICAL EXAM|CARDIOVASCULAR|^D^CARDIO2=Heart sounds normal&^D^CARDIO3=No extremity edema
20070709132526:2542:|4|PHYSICAL EXAM|ABDOMEN|^D^abdomentender^^=Abdomen is non-tender&^D^ABD2=No masses&^D^ABD3=Bowel sounds normal&^D^ABD4=No distension&^D^peritoneal^^=No peritoneal signs
20070709132526:2542:|4|PHYSICAL EXAM|BACK|^D^neck7t=There is no CVA Tenderness&^D^norminsp=Normal inspection
20070709132526:2542:|4|PHYSICAL EXAM|UPPER EXTREMITY|^D^Inspect=Inspection normal&^D^CCE=No cyanosis/clubbing/edema&^D^uenormrom=Normal range of motion
20070709132526:2542:|4|PHYSICAL EXAM|LOWER EXTREMITY|^D^leInspect=Inspection normal&^D^leCCE=No cyanosis/clubbing/edema&^D^leCCE2=No calf tenderness&^D^leROMb=Normal range of motion
20070709132526:2542:|4|PHYSICAL EXAM|SKIN|^D^Palp2=Skin is warm and dry&^D^Palp3=No rash or induration
20070709132526:2542:|4|PHYSICAL EXAM|PSYCHIATRIC|^D^Naffect=Normal affect
20070709132526:2542:|202|DOCTOR NOTES|TEXT|^U=Clinical impression: Influenza.<LF>The patient will be treated with antiviral medications, as it is within the appropriate time window for treatment and the patient has no contraindications.  The patient is nontoxic, in no respiratory distress, and I can find no indication for admission.
20070709144106:2542:|1133|VITAL SIGNS|VITAL SIGNS|^CBP:^VVEBPS=1&^C/^VVEBPD=1&^CPulse:^VVEPulse=1&^CResp:^VVEResp=1&^CTemp:^VVETemp=1&^CPain:^VVEPain=1&^CO2 sat:^VVEO21=1&^C^VVEO22=1
20070709144106:2542:|1133|VITAL SIGNS|VITAL SIGNS|^CBP:^VVEBPS=1&^C/^VVEBPD=1&^CPulse:^VVEPulse=1&^CResp:^VVEResp=1&^CTemp:^VVETemp=1&^CPain:^VVEPain=1&^CO2 sat:^VVEO21=1&^C^VVEO22=1
20070709144106:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709144106:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709144106:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709144106:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709144106:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709144106:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709144106:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709144106:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records
20070709144106:2542:|415|HPI BLANK|CHIEF COMPLAINT|^U=This patient presents to the emergency department complaining of cough and fever with generalized body aches.  The patient denies any chest pain, diarrhea, or any other complaints.  The symptoms have been approximately 48 hours in duration.  The patient has no other associated symptoms, and there have been no other exacerbating or relieving factors.
20070709144106:2542:|3|PAST MEDICAL HISTORY|NOTES|^D=Nursing records reviewed&^D=Agree with nursing records