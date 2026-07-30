# Tests methods in IBEX::CHARTING

use strict;
use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Permission');
use_ok('IBEX::Time');
use_ok('TestMethods');
require_ok('lib34.ibx');

my $DB = IBEX::DB->create();

# Test formdata subroutine.
# @results contains expected results from a given param string
my @PCS = qw(H D d N n C E B L S s);
my @results = ([ "  <BR>\n123\n a dj kfh, \n gjy, \n <BR>\nyup\n",                                                                                                                                  "" ],
               [ "  <BR>\n123\n a dj kfh, \n gjy, \n <BR>\nyup\n",                                                                                                                                  "" ],
               [ "  <BR>\n123\n <HR> \n <HR> \n <BR>\nyup\n",                                                                                                                                       "" ],
               [ "  <BR>\n123\n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n <BR>\nyup\n",                                                                "" ],
               [ "  <BR>\n123\n  a dj kfh, \n  gjy, \n <BR>\nyup\n",                                                                                                                                "" ],
               [ "  <BR>\n123\n  a dj kfh  \n  gjy  \n <BR>\nyup\n",                                                                                                                                "" ],
               [ "  <BR>\n123\n a dj kfh, \n gjy, \n <BR>\nyup\n",                                                                                                                                  "" ],
               [ "  <BR>\n123\n a dj kfh, \n gjy, \n <BR>\nyup\n",                                                                                                                                  "" ],
               [ "  <BR>\n123\n a dj kfh, \n gjy, \n <BR>\nyup\n",                                                                                                                                  "" ],
               [ "  <BR>\n123\n a dj kfh, \n gjy, \n <BR>\nyup\n",                                                                                                                                  "" ],
               [ "  <BR>\n123\n <BR>\na dj kfh\n <BR>\ngjy\n <BR>\nyup\n",                                                                                                                          "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <HR> \n <HR> \n yup, \n",                                                                                                                                                  "" ],
               [ "  123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n yup, \n",                                                                           "" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <BR>\na dj kfh\n <BR>\ngjy\n yup, \n",                                                                                                                                     "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <HR> \n <HR> \n yup, \n",                                                                                                                                                  "" ],
               [ "  123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n yup, \n",                                                                           "" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <BR>\na dj kfh\n <BR>\ngjy\n yup, \n",                                                                                                                                     "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <HR> \n <HR> \n yup, \n",                                                                                                                                                  "" ],
               [ "  123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n yup, \n",                                                                           "" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <BR>\na dj kfh\n <BR>\ngjy\n yup, \n",                                                                                                                                     "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <HR> \n <HR> \n yup, \n",                                                                                                                                                  "" ],
               [ "  123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n yup, \n",                                                                           "" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <BR>\na dj kfh\n <BR>\ngjy\n yup, \n",                                                                                                                                     "" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "" ],
               [ "   123  \n <HR> \n <HR> \n  yup  \n",                                                                                                                                                 "" ],
               [ "   123  \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n  yup  \n",                                                                          "" ],
               [ "   123  \n  a dj kfh, \n  gjy, \n  yup  \n",                                                                                                                                          "" ],
               [ "   123  \n  a dj kfh  \n  gjy  \n  yup  \n",                                                                                                                                          "" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "" ],
               [ "   123  \n <BR>\na dj kfh\n <BR>\ngjy\n  yup  \n",                                                                                                                                    "" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "" ],
               [ "   123, \n <HR> \n <HR> \n  yup, \n",                                                                                                                                                 "" ],
               [ "   123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n  yup, \n",                                                                          "" ],
               [ "   123, \n  a dj kfh, \n  gjy, \n  yup, \n",                                                                                                                                          "" ],
               [ "   123, \n  a dj kfh  \n  gjy  \n  yup, \n",                                                                                                                                          "" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "" ],
               [ "   123, \n <BR>\na dj kfh\n <BR>\ngjy\n  yup, \n",                                                                                                                                    "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n a dj kfh, \n gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                   "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n a dj kfh, \n gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                   "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n <HR> \n <HR> \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                        "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n <SPAN CLASS=\"title_info\">yup</SPAN> \n", "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n  a dj kfh, \n  gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                 "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n  a dj kfh  \n  gjy  \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                 "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n a dj kfh, \n gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                   "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n a dj kfh, \n gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                   "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n a dj kfh, \n gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                   "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n a dj kfh, \n gjy, \n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                                   "" ],
               [ "  <SPAN CLASS=\"title_info\">123</SPAN> \n <BR>\na dj kfh\n <BR>\ngjy\n <SPAN CLASS=\"title_info\">yup</SPAN> \n",                                                           "" ],
               [ "  <HR> \n a dj kfh, \n gjy, \n <HR> \n",                                                                                                                                     "" ],
               [ "  <HR> \n a dj kfh, \n gjy, \n <HR> \n",                                                                                                                                     "" ],
               [ "  <HR> \n <HR> \n <HR> \n <HR> \n",                                                                                                                                          "" ],
               [ "  <HR> \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n <HR> \n",                                                                   "" ],
               [ "  <HR> \n  a dj kfh, \n  gjy, \n <HR> \n",                                                                                                                                   "" ],
               [ "  <HR> \n  a dj kfh  \n  gjy  \n <HR> \n",                                                                                                                                   "" ],
               [ "  <HR> \n a dj kfh, \n gjy, \n <HR> \n",                                                                                                                                     "" ],
               [ "  <HR> \n a dj kfh, \n gjy, \n <HR> \n",                                                                                                                                     "" ],
               [ "  <HR> \n a dj kfh, \n gjy, \n <HR> \n",                                                                                                                                     "" ],
               [ "  <HR> \n a dj kfh, \n gjy, \n <HR> \n",                                                                                                                                     "" ],
               [ "  <HR> \n <BR>\na dj kfh\n <BR>\ngjy\n <HR> \n",                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <HR> \n <HR> \n yup, \n",                                                                                                                                                  "" ],
               [ "  123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n yup, \n",                                                                           "" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <BR>\na dj kfh\n <BR>\ngjy\n yup, \n",                                                                                                                                     "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <HR> \n <HR> \n yup, \n",                                                                                                                                                  "" ],
               [ "  123, \n <SPAN CLASS=\"title_info\">a dj kfh</SPAN> \n <SPAN CLASS=\"title_info\">gjy</SPAN> \n yup, \n",                                                                           "" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "" ],
               [ "  123, \n <BR>\na dj kfh\n <BR>\ngjy\n yup, \n",                                                                                                                                     "" ],
               [ " 123\n a dj kfh, \n gjy, \nyup\n",                                                                                                                                                "0" ],
               [ " 123\n a dj kfh, \n gjy, \nyup\n",                                                                                                                                                "0" ],
               [ " 123\nyup\n",                                                                                                                                                                     "0" ],
               [ " 123\nyup\n",                                                                                                                                                                     "0" ],
               [ " 123\n  a dj kfh, \n  gjy, \nyup\n",                                                                                                                                              "0" ],
               [ " 123\n  a dj kfh  \n  gjy  \nyup\n",                                                                                                                                              "0" ],
               [ " 123\n a dj kfh, \n gjy, \nyup\n",                                                                                                                                                "0" ],
               [ " 123\n a dj kfh, \n gjy, \nyup\n",                                                                                                                                                "0" ],
               [ " 123\n a dj kfh, \n gjy, \nyup\n",                                                                                                                                                "0" ],
               [ " 123\n a dj kfh, \n gjy, \nyup\n",                                                                                                                                                "0" ],
               [ " 123\na dj kfh\ngjy\nyup\n",                                                                                                                                                      "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \na dj kfh\ngjy\n yup, \n",                                                                                                                                                   "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \na dj kfh\ngjy\n yup, \n",                                                                                                                                                   "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \na dj kfh\ngjy\n yup, \n",                                                                                                                                                   "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \na dj kfh\ngjy\n yup, \n",                                                                                                                                                   "0" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "0" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "0" ],
               [ "   123  \n  yup  \n",                                                                                                                                                                 "0" ],
               [ "   123  \n  yup  \n",                                                                                                                                                                 "0" ],
               [ "   123  \n  a dj kfh, \n  gjy, \n  yup  \n",                                                                                                                                          "0" ],
               [ "   123  \n  a dj kfh  \n  gjy  \n  yup  \n",                                                                                                                                          "0" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "0" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "0" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "0" ],
               [ "   123  \n a dj kfh, \n gjy, \n  yup  \n",                                                                                                                                            "0" ],
               [ "   123  \na dj kfh\ngjy\n  yup  \n",                                                                                                                                                  "0" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "0" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "0" ],
               [ "   123, \n  yup, \n",                                                                                                                                                                 "0" ],
               [ "   123, \n  yup, \n",                                                                                                                                                                 "0" ],
               [ "   123, \n  a dj kfh, \n  gjy, \n  yup, \n",                                                                                                                                          "0" ],
               [ "   123, \n  a dj kfh  \n  gjy  \n  yup, \n",                                                                                                                                          "0" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "0" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "0" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "0" ],
               [ "   123, \n a dj kfh, \n gjy, \n  yup, \n",                                                                                                                                            "0" ],
               [ "   123, \na dj kfh\ngjy\n  yup, \n",                                                                                                                                                  "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ " ",                                                                                                                                                                          "0" ],
               [ " ",                                                                                                                                                                          "0" ],
               [ "   a dj kfh, \n  gjy, \n",                                                                                                                                                   "0" ],
               [ "   a dj kfh  \n  gjy  \n",                                                                                                                                                   "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ " a dj kfh\ngjy\n",                                                                                                                                                           "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ " ",                                                                                                                                                                          "0" ],
               [ " ",                                                                                                                                                                          "0" ],
               [ "   a dj kfh, \n  gjy, \n",                                                                                                                                                   "0" ],
               [ "   a dj kfh  \n  gjy  \n",                                                                                                                                                   "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ "  a dj kfh, \n gjy, \n",                                                                                                                                                     "0" ],
               [ " a dj kfh\ngjy\n",                                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \na dj kfh\ngjy\n yup, \n",                                                                                                                                                   "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n yup, \n",                                                                                                                                                                  "0" ],
               [ "  123, \n  a dj kfh, \n  gjy, \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n  a dj kfh  \n  gjy  \n yup, \n",                                                                                                                                           "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \n a dj kfh, \n gjy, \n yup, \n",                                                                                                                                             "0" ],
               [ "  123, \na dj kfh\ngjy\n yup, \n",                                                                                                                                                   "0" ]
);
my $pos = 0;
foreach my $type (qw(html xml)) {
  foreach my $PC (@PCS) {
    foreach my $PC2 (reverse(@PCS)) {
      my $parm = "^$PC=123&^$PC2=a%20dj%20kfh&^$PC2=gjy&^$PC=yup";
      my ($str, $abnorm) = IBEX::CHARTING::formdata($parm, $type);
      my ($test_str, $test_abnorm) = ($results[$pos]->[0], $results[$pos]->[1]);
      unless (ok((($test_str eq $str) && ($test_abnorm eq $abnorm)), "Test strings and actual strings match")) {
        diag("Test parms: '$parm'");
        diag("Type: $type");
        diag("\$PC: $PC");
        diag("\$PC2: $PC2");
      }
      $pos++;
    }
  }
}

# Test chart_lock
my $res = IBEX::CHARTING::chart_lock();
is($res, undef, "Undefined chart lock period without proper parameters");
my $exitdate = IBEX::Time::subtract_days(100);
$res = IBEX::CHARTING::chart_lock(10, $exitdate);
is($res, 1, "Chart is locked");
$res = IBEX::CHARTING::chart_lock(101, $exitdate);
is($res, 0, "Chart is not locked");

# Test menu
my $ROOT = get_root();
my $USER = 1;
my $DRS = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
my $SITE = $DRS->{'site'};
$IBEX::AUTH::USER_SITE = $SITE;
my $patient = get_test_patient();
my $IBEX = $patient->get_field('ibex');
my $ACCTNUM = '8asdidf8sdf';
$DB->execute('UPDATE pat SET acctnum=? WHERE ibex=?', $ACCTNUM, $IBEX);
my $perm = ('W' x 120);
my $GRD = IBEX::Permission->new($perm);
my $PAT = $patient->get_all_fields();
$PAT->{'acctnum'} = $ACCTNUM;
$PAT->{'readmit'} = 'N';
my $ORG = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);
substr($ORG->{'opts'}, 214, 1, 'Z');
my $EXPCOL = 0;

# Have to change directories to get template files
chdir($ROOT . '\\root');

my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/ibex4b.mpex?w=[ADCP]/, 'No Assess/Doctor/HPI/Procedure links without permission');
like($out, qr/\Qibex5b.mpex?w=F/, 'Found score link');

$GRD = IBEX::Permission->new('W' x 120);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex4b.mpex?w=A/, 'Found Assess link with permission');
like($out, qr/\Qibex4b.mpex?w=D/, 'Found Doctor link with permission');
like($out, qr/\Qibex4b.mpex?w=C/, 'Found HPI link with permission');
like($out, qr/\Qibex4b.mpex?w=P/, 'Found Procedure link with permission');
like($out, qr/\Qibex5a.mpex?w=m/, 'Found Macro link with permission');
like($out, qr/\Qibex5b.mpex?w=F/, 'Found score link');

substr($ORG->{'opts'}, 43, 1, 'N');
substr($ORG->{'opts'}, 44, 1, 'N');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\Qibex4b.mpex?w=A/, 'Did not find Assess link when turned off');
unlike($out, qr/\Qibex4b.mpex?w=D/, 'Did not find Doctor link when turned off');
unlike($out, qr/\Qibex4b.mpex?w=C/, 'Did not find HPI link when turned off');
unlike($out, qr/\Qibex4b.mpex?w=P/, 'Did not find Procedure link when turned off');

my %rule = (
  'ibex'     => $IBEX, 
  'site'     => $SITE,
  'ruleid'   => '4406ad454ed2',
  'rulename' => 'Test Rule',
  'trxdate'  => IBEX::Time::timestamp_no_seconds(),
  'attview'  => 1,
  'exitflag' => 'N',
  'type'     => 'P',
  'status'   => 'A',
  'rnview'   => 1,
  'medflag'  => '',
  'rxflag'   => '',
);
table_insert('rul', \%rule); 

substr($ORG->{'opts'}, 43, 1, 'Y');
substr($ORG->{'opts'}, 44, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex4b.mpex?w=A/, 'Found Assess link when turned on');
like($out, qr/\Qibex4b.mpex?w=D/, 'Found Doctor link when turned on');
like($out, qr/\Qibex4b.mpex?w=C/, 'Found HPI link when turned on');
like($out, qr/\Qibex4b.mpex?w=P/, 'Found Procedure link when turned on');
unlike($out, qr/\Qibex5b.mpex?w=r/, 'No Rules link when patient has ibex..rul entry but Rules are off');

substr($ORG->{'opts'}, 214, 1, 'A');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex4b.mpex?w=A/, 'Found Assess link when turned on');
like($out, qr/\Qibex4b.mpex?w=D/, 'Found find Doctor link when turned on');
like($out, qr/\Qibex4b.mpex?w=C/, 'Found find HPI link when turned on');
like($out, qr/\Qibex4b.mpex?w=P/, 'Found find Procedure link when turned on');
like($out, qr/\Qibex5b.mpex?w=r/, 'Found Rules link when patient has ibex..rul entry and Rules are on');
unlike($out, qr/\Qibex76.ibx?&w=v/, 'Did not find Visits link when patient is not a readmit');

$EXPCOL = 1;
my $original_shw = $DRS->{'shw'};
substr($DRS->{'shw'}, 2, 1, '1');
my $shw_sql = 'UPDATE drs SET shw=? WHERE num=?';
$DB->execute($shw_sql, $DRS->{'shw'}, $USER);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/Collapse All/, 'Expand/collapse in correct initial state (expanded)');

my $results_file = $ROOT . '\\link\\ord\\' . $SITE . '-' . $PAT->{'acctnum'} . '.txt';
unlink $results_file;

substr($DRS->{'shw'}, 2, 1, '2');
$DB->execute($shw_sql, $DRS->{'shw'}, $USER);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
$DB->execute($shw_sql, $original_shw, $USER);
like($out, qr/Expand All/, 'Expand/collapse in correct initial state (collapsed)');

substr($ORG->{'opts'}, 186, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/ibex7g|ibex5r|site06/, "No results link without results file");

open my $f, '>', $results_file;
close $f;
substr($ORG->{'opts'}, 186, 1, 'N');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/ibex7g|ibex5r|site06/, "Found results link");
unlike($out, qr/\Q&frm=1/, "Results form target is not set");

substr($ORG->{'opts'}, 186, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/ibex7g|ibex5r|site06/, "Found results link");
like($out, qr/\Q&frm=1/, "Results form target is set");

substr($ORG->{'opts'}, 203, 1, 'N');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/site06/, "Found custom results link");

substr($ORG->{'opts'}, 203, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/ibex5r|ibex7g/, "Found core results link");

substr($ORG->{'opts'}, 21, 1, 'N');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/ibex5r/, "Found core flatfile results link");

substr($ORG->{'opts'}, 21, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/ibex7g/, "Found core database results link");

substr($perm, IBEX::Permission::ORDERS(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/ibex7g/, "No results link when user lacks permission");

$PAT->{'readmit'} = 'Y';
substr($perm, IBEX::Permission::ORDERS(), 1, 'W');
substr($perm, IBEX::Permission::VISIT_HISTORY(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\Qibex76.ibx?&w=v/, 'No Visits link when patient is a readmit and user lacks permission');

substr($perm, IBEX::Permission::VISIT_HISTORY(), 1, 'W');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex76.ibx?&w=v/, 'Found Visits link when patient is a readmit and user has permission');

substr($ORG->{'opts'}, 242, 1, 'N');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\QvisitCalc(/, 'Did not find E/Point calculator link when E/Point is off');

substr($ORG->{'opts'}, 242, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\QvisitCalc(/, 'Found E/Point calculator link when E/Point is on');

substr($perm, IBEX::Permission::CHART_CODING(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\QvisitCalc(/, 'No E/Point calc link when E/Point is on but user lacks permission');

substr($ORG->{'opts'}, 2, 1, 'N');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Did not find CareBridge link when CareBridge is off');

substr($ORG->{'opts'}, 2, 1, 'Y');
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Found CareBridge link when CareBridge is on');

substr($perm, IBEX::Permission::CAREBRIDGE(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Did not find CareBridge link when user lacks permission');

substr($perm, IBEX::Permission::CAREBRIDGE(), 1, 'W');
substr($perm, IBEX::Permission::PHYSICIAN_CHART(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Found CareBridge link when user lacks physician chart permission');

substr($perm, IBEX::Permission::PHYSICIAN_CHART(), 1, 'W');
substr($perm, IBEX::Permission::NURSE_CHART(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
like($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Found CareBridge link when user lacks nurse chart permission');

substr($perm, IBEX::Permission::PHYSICIAN_CHART(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Did not find CareBridge link when user lacks chart permissions');

substr($perm, IBEX::Permission::CAREBRIDGE(), 1, 'X');
$GRD = IBEX::Permission->new($perm);
my $out = IBEX::CHARTING::menu($ROOT, $USER, $SITE, $IBEX, $GRD, $PAT, $ORG, $EXPCOL);
unlike($out, qr/\Qibex7a.mpex?p=$IBEX/, 'Did not find CareBridge link when user lacks all permissions');
