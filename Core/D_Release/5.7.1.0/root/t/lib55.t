#################################################################
#                                                               #
#                        lib55.t                                #
#                                                               #
#   This program uses the Test::More module to test the         #
#   lib55_get_states module and the lib55_get_countries         #
#   module. Four main tests are performed.                      #
#   1. Test that use IBEX::DB was successful                    #
#   2. Test that use lib55 was successful                       # 
#   3. Test that call to get_states returned values             # 
#   4. Test that first retrieved state code is AK               # 
#   5. Test that call to get_countries returned values          # 
#   6. Test that first retrieved country code is US             # 
#                                                               #
#   Program Flow:                                               # 
#   Point to parent directory                                   #
#   Test use of lib40                                           #
#   Test use of lib55                                           #
#   Call to get_states module returning array ref of hash refs  #
#   Verify count of states returned                             #
#   Verify first state is AK                                    #
#   Call to get_countries module returning array ref of hash ref#
#   Verify count of countries returned                          #
#   Verify first country is US                                  #
#                                                               #
#   P. Milindawad  10/29/2007                                   #
#                                                               #
#################################################################
 
use Test::More tests => '6';
use_ok('IBEX::DB');
use_ok('lib55');

my $DB = IBEX::DB->create();
my $states_array_ref = IBEX::address::get_states($DB);
my @states_array = @$states_array_ref;
my $states_count = @states_array;
ok($states_count > 0, "Get States returned $states_count results");

my $state_code = $states_array_ref->[1]{'id'};
ok($state_code eq 'AK', "First state is AK");

my $country_array_ref = IBEX::address::get_countries($DB);
my @country_array = @$country_array_ref;
my $country_count = @country_array;
ok($country_count > 0, "Get Countries returned $country_count results");

my $country_code = $country_array_ref->[1]{'country_code'};
ok($country_code eq 'US', "First country is US");
