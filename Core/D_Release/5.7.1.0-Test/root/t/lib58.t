####################################################################
#                                                                  #
#                             lib58.t                              #
#                                                                  #
#   This program uses the Test::More module to test functionality  #
#   contained in lib58.  This library is used to handle presenting #
#   problems (display, search, repopulate, save, etc.)             #
#                                                                  #
#   R. Rarey  01/24/2008                                           #
#                                                                  #
####################################################################

use Test::More 'no_plan';
use strict;
use warnings;
use TestMethods;

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::MasterPage');
use_ok('IBEX::Utils');
use_ok('lib58');
use_ok('Data::Dumper');

require_ok('lib34.ibx');

my $SITE = 1;
my $USER = 1;

use_ok('Win32::ODBC');
my $DB = new Win32::ODBC('ibex');
ok($DB,"got database");

my $IDB = IBEX::DB->create();

chdir(get_root_root());

# Test presenting problem pulls/filtering

# Make sure the lynx_problem table has a 'status' column, and end the tests if
# it does not.
unless (like($IDB->select_row('SELECT top 1 status FROM lynx_problem')->{'status'}, qr/\S/, "Status column exists")) {
  diag("Status column in lynx_problem table does not exist.  Cannot continue");
  exit;
}

# Make sure creation works even without a database handle
my $obj = IBEX::LYNX::PROBLEM->new();
ok(ref($obj) eq 'IBEX::LYNX::PROBLEM', "Object creation worked without database handle");

# Make sure creation works with a Win32::ODBC database handle
$obj = IBEX::LYNX::PROBLEM->new($DB);
ok(ref($obj->{'db'}) eq 'IBEX::DB', 'Object creation worked with an invalid DB handle - created it properly');

# Make sure creation fails when IBEX::DB->create does not work
{
  local *IBEX::DB::create = sub { 
    return undef;
  };
  ok(!IBEX::LYNX::PROBLEM->new(), 'Object creation failed without IBEX:DB->create() working properly');
}

# Make sure creation works without a database handle, but with args.
$obj = IBEX::LYNX::PROBLEM->new(undef, {'ibex' => '20081231235959'});
ok(ref($obj->{'db'}) eq 'IBEX::DB' && $obj->{'ibex'} =~ /\S/, 'Object creation worked without DB handle but with args');

# Make sure we don't set ibex if it's not valid.
$obj = IBEX::LYNX::PROBLEM->new($DB, {'ibex' => 'askdfjhakldf'});
ok(!exists $obj->{'ibex'}, 'Patient ibex number was not set when ibex number is invalid');

$IBEX::AUTH::USER_SITE = $SITE;

# Make sure gender setting works
$obj = IBEX::LYNX::PROBLEM->new($DB, {'gender' => 'M'});
is($obj->{'gender'}, 'M', 'Gender setting works');

# Make sure override gender (for unknown/other mapping) was set correctly
my $map_gender = $IDB->select_row('SELECT substring(opts,94,1) AS gender_map FROM org WHERE site=?', $SITE)->{'gender_map'};
is($obj->{'override_gender'}, $map_gender, 'Gender mapping set correctly');

$obj = IBEX::LYNX::PROBLEM->new();

# Initial visit level count when no filter is used
my $initial_count = count_levels($obj->get_tree());
ok($initial_count > 0, "Tree dump has results when no criteria is specified");

# Tree dump has categories
my $dump = $obj->get_tree(); # Returns an array ref of the problem categories
ok(scalar(@{$dump}) > 0, "Tree dump has at least one root category");

# Tree dump does not have child visit levels in categories when the filter is
# something that doesn't match anything
my $filter = 'ZZZZZZZZZZZZZZ';
my ($vl_count, $all_descriptions_match) = count_levels($obj->get_tree({'filter' => $filter}), $filter);
ok(!$vl_count, "Tree dump has no child visit levels when invalid filter is used");
ok($all_descriptions_match, "Returned valid parent groups and no children");

foreach $filter ('A', 'Blood', 'Ulcer') {
  ($vl_count, $all_descriptions_match) = count_levels($obj->get_tree({'filter' => $filter}), $filter);
  ok($vl_count > 0, "Tree dump has child visit levels when valid filter is used");
  ok($all_descriptions_match, "Returned valid children matching specified filter");
}

foreach $filter ('/', '(', ')', '&', '-') {
  ($vl_count, $all_descriptions_match) = count_levels($obj->get_tree({'filter' => $filter}), $filter);
  ok($vl_count > 0, "Child visit levels when more specific valid filter is used");
  ok($all_descriptions_match, "Returned valid children matching 'special character' filter");
}

my $male_dump = $obj->get_tree({'gender' => 'M'});
my $male_count = count_levels($male_dump);

$obj = IBEX::LYNX::PROBLEM->new(undef, {'gender' => 'F'});
my $female_dump = $obj->get_tree({'gender' => 'F'});
my $female_count = count_levels($female_dump);

foreach my $gender ('O', 'U') {
  $obj = IBEX::LYNX::PROBLEM->new(undef, {'gender' => $gender});
  my $expected_mapped_count = ($map_gender eq 'M') ? $male_count : $female_count;
  my $mapped_dump = $obj->get_tree({'gender' => $gender});
  my $mapped_count = count_levels($mapped_dump);
  
  ok($male_count < $initial_count,  "Male gender has fewer results than gender '$gender'");
  ok($female_count < $initial_count, "Female gender has fewer results than gender '$gender'");
  ok($mapped_count < $initial_count, "Gender mapping has fewer results than gender '$gender'");
  ok($mapped_count == $expected_mapped_count, "Gender mapping seems to have used correct gender ($gender)");
}

$obj = IBEX::LYNX::PROBLEM->new();

# Should internally change over to 1 day old
my $zero_dump = $obj->get_tree({'days_old' => 0});
ok(count_levels($zero_dump) > 0, "0 days old has results");

my $one_dump = $obj->get_tree({'days_old' => 1});
ok(count_levels($zero_dump) == count_levels($one_dump), "0 days old and 1 day old have the same results");

my $all_dump = $obj->get_tree();
my $cur_age = $obj->{'days_old'};
$obj->{'days_old'} = 'A';
my $no_age_dump = $obj->get_tree();
is(count_levels($all_dump), count_levels($no_age_dump), 'Age is not used when it is non-numeric');
$obj->{'days_old'} = $cur_age;

my $newborn_dump = $obj->get_tree({'days_old' => 10});
ok(count_levels($newborn_dump) > 100, "10 days old has a good number of results");

my $toddler_dump = $obj->get_tree({'days_old' => 1000});
ok((count_levels($toddler_dump) > count_levels($newborn_dump)) && (count_levels($toddler_dump) > 160), "1,000 days old has more results");

# Test fail over to constructor days_old value when days_old
# value is not provided to get_tree.
$obj = IBEX::LYNX::PROBLEM->new(undef, {'days_old' => 5000});
my $teen_dump = $obj->get_tree();
ok(count_levels($teen_dump) > count_levels($toddler_dump), "5000 days old has a lot of results");

my $geezer_dump = $obj->get_tree({'days_old' => 21000});
ok((count_levels($geezer_dump) < count_levels($teen_dump)) && (count_levels($geezer_dump) > 150), "21,000 days old has fewer results, but still enough");

my $dead_dump = $obj->get_tree({'days_old' => 47000});
ok(!count_levels($dead_dump), "47,000 days old has no results...  Max age is 127 years!!");

like($obj->get_tree_dump(), qr/=>/, "Tree dump appears to be in Data::Dumper format");
unlike($obj->get_tree_dump({'json' => 1}), qr/=>/, "Tree dump appears to be in JSON format");


# Start testing patient stuff
my $test_site = 255;
my $ibex = 20080199999999;
my $rDRS = $IDB->select_row('SELECT * FROM drs WHERE num=?', $USER);

# Need to create a new patient with known values for testing.
my $h = $IDB->select_row("SELECT top 1 * FROM pat WHERE site=$SITE");
$h->{'medrec'} = $h->{'acctnum'} = $h->{'person'} = '';
$h->{'ibex'} = $ibex;
$h->{'site'} = $test_site;
$h->{'gender'} = '';
$h->{'age'} = 0;
$h->{'ageunits'} = '';
$h->{'present_prob_1'} = 0;
$h->{'present_prob_2'} = 0;
$h->{'present_prob_3'} = 0;
$h->{'present_prob_4'} = 0;
$h->{'present_prob_5'} = 0;

# In case the test previously failed before it finished, or someone else used
# my ibex number, clear out the desired ibex number patient from the pat table
$IDB->execute('DELETE FROM pat WHERE ibex=?', $ibex);
table_insert('pat', $h);

# Start read/write tests
$IBEX::AUTH::USER_SITE = $test_site;
$IBEX::AUTH::USER = $USER;

$IBEX::AUTH::MasterPage = IBEX::MasterPage->new();
$IBEX::AUTH::MasterPage->org($test_site);

my $selected_str = $obj->get_selected($ibex);
is($selected_str, "'','','','',''", "Scalar form of selected presenting problems looks correct");

my @selected_ary = $obj->get_selected($ibex);
ok(scalar(@selected_ary) == 5 && ((join('', map {$_->{'id'}} @selected_ary)) eq ''), "List form of selected presenting problems looks correct");

my @new_probs;
while (my $res = $IDB->select_rows("SELECT top 10 problem_id, description FROM lynx_problem WHERE description<>'' AND description NOT LIKE '%,%'")) {
  push(@new_probs, $res);
}

my $EMR = IBEX::EMR->new($test_site, $ibex, {'for_writing' => 1});
my $path = $EMR->{'emr_file'}; #IBEX::CHART::get_chart_file($test_site, $ibex);
my $dir = $path;
$dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($dir);

mkpath($dir) unless (-e $dir);

unless (-e $path) {
  open my $chart, '>', $path;
  close $chart;
}

my $initial_line = last_line($path);
ok($initial_line !~ /\S/, "No initial chart lines");

my @start_save = map { $_->{'problem_id'} } @new_probs[0..2];
my $save_obj = IBEX::LYNX::PROBLEM->new($IDB, {'ibex' => $ibex});

$save_obj->save_problems({'write_to_chart' => 1, 'problems' => \@start_save});
chomp(my $write1_line = last_line($path));

ok($write1_line =~ /\S/, "Problems written to chart");
my $lineh = $EMR->emr_line($write1_line);
is($lineh->{'nct'}, '221', "Correct NCT number written");
is($lineh->{'section'}, 'PRESENTING PROBLEM', "Correct section written");
is($lineh->{'part'}, '', "Correct part written");
like($lineh->{'data'}, qr/Presenting problems: .+\, .+\, .+/, "Problem list appears to have been written correctly");

my @problems = get_presenting_problems($ibex, $test_site);
is($problems[0], $new_probs[0]->{'problem_id'}, "First presenting problem saved in proper location to pat table");
is($problems[1], $new_probs[1]->{'problem_id'}, "Second presenting problem saved in proper location to pat table");
is($problems[2], $new_probs[2]->{'problem_id'}, "Third presenting problem saved in proper location to pat table");

my @second_save = map { $_->{'problem_id'} } $new_probs[0];
$save_obj->save_problems({'write_to_chart' => 1, 'problems' => \@second_save});
chomp(my $write2_line = last_line($path));
ok($write2_line ne $write1_line, "New line written to chart");

$lineh = $EMR->emr_line($write2_line);
is($lineh->{'nct'}, '221', "Correct NCT number written");
is($lineh->{'section'}, 'PRESENTING PROBLEM', "Correct section written");
is($lineh->{'part'}, '', "Correct part written");
like($lineh->{'data'}, qr/Presenting problems: [^,]+$/, "Problem list appears to have been written correctly");

@problems = get_presenting_problems($ibex, $test_site);
is($problems[0], $new_probs[0]->{'problem_id'}, "First presenting problem saved in proper location to pat table");
is($problems[1], '0', "Second presenting problem cleared from pat table");
is($problems[2], '0', "Third presenting problem is not in pat table");
is($problems[3], '0', "Fourth presenting problem is not in pat table");
is($problems[4], '0', "Fifth presenting problem is not in pat table");

$save_obj->save_problems({'write_to_chart' => 1, 'problems' => []});
chomp(my $write3_line = last_line($path));
ok($write3_line ne $write2_line, "New line written to chart");

$lineh = $EMR->emr_line($write3_line);
like($lineh->{'data'}, qr/Presenting problems: None$/, "Problem list (None) appears to have been written correctly");

@problems = get_presenting_problems($ibex, $test_site);
is($problems[0], '0', "First presenting problem cleared from pat table");
is($problems[1], '0', "Second presenting problem cleared from pat table");

# Save without "write to chart" (uses different section and breaks apart add/remove
my @fourth_save = map { $_->{'problem_id'} } @new_probs[3..6];
$save_obj->save_problems({'write_to_chart' => 0, 'problems' => \@fourth_save});
chomp(my $write4_line = last_line($path));
ok($write4_line ne $write3_line, "New line written to chart");

$lineh = $EMR->emr_line($write4_line);
is($lineh->{'nct'}, '222', "Correct NCT number written");
is($lineh->{'section'}, 'ADMIN', "Correct section written");
is($lineh->{'part'}, 'ADMINISTRATIVE CHANGE', "Correct part written");
like($lineh->{'data'}, qr/Presenting problems added: .+\, .+\, .+\, .+$/, "Problem list appears to have been written correctly");
unlike($lineh->{'data'}, qr/removed:/, "Problem list appears to have been written correctly");

@problems = get_presenting_problems($ibex, $test_site);
is($problems[0], $new_probs[3]->{'problem_id'}, "First presenting problem saved in proper location to pat table");
is($problems[1], $new_probs[4]->{'problem_id'}, "Second presenting problem saved in proper location to pat table");
is($problems[2], $new_probs[5]->{'problem_id'}, "Third presenting problem saved in proper location to pat table");
is($problems[3], $new_probs[6]->{'problem_id'}, "Fourth presenting problem saved in proper location to pat table");
is($problems[4], '0', "Fifth presenting problem is not in pat table");

my @fifth_save = map { $_->{'problem_id'} } @new_probs[3..4];
$save_obj->save_problems({'write_to_chart' => 0, 'problems' => \@fifth_save});
chomp(my $write5_line = last_line($path));
ok($write5_line ne $write4_line, "New line written to chart");

$lineh = $EMR->emr_line($write5_line);
is($lineh->{'nct'}, '222', "Correct NCT number written");
is($lineh->{'section'}, 'ADMIN', "Correct section written");
is($lineh->{'part'}, 'ADMINISTRATIVE CHANGE', "Correct part written");
like($lineh->{'data'}, qr/Presenting problems removed: .+\, .+$/, "Problem list appears to have been written correctly");
unlike($lineh->{'data'}, qr/added:/, "Problem list appears to have been written correctly");

@problems = get_presenting_problems($ibex, $test_site);
is($problems[0], $new_probs[3]->{'problem_id'}, "First presenting problem saved in proper location to pat table");
is($problems[1], $new_probs[4]->{'problem_id'}, "Second presenting problem saved in proper location to pat table");
is($problems[2], '0', "Third presenting problem is not in pat table");
is($problems[3], '0', "Fourth presenting problem is not in pat table");
is($problems[4], '0', "Fifth presenting problem is not in pat table");

my @sixth_save = map { $_->{'problem_id'} } $new_probs[2];
$save_obj->save_problems({'write_to_chart' => 0, 'problems' => \@sixth_save});
chomp(my $write6_line = last_line($path));
ok($write6_line ne $write5_line, "New line written to chart");

$lineh = $EMR->emr_line($write6_line);
like($lineh->{'data'}, qr/Presenting problem added: .+\.\s+Presenting problems removed: .+\, .+$/, "Problem list appears to have been written correctly");
@problems = get_presenting_problems($ibex, $test_site);
is($problems[0], $new_probs[2]->{'problem_id'}, "First presenting problem saved in proper location to pat table");
is($problems[1], '0', "Second presenting problem is not in pat table");
is($problems[2], '0', "Third presenting problem is not in pat table");
is($problems[3], '0', "Fourth presenting problem is not in pat table");
is($problems[4], '0', "Fifth presenting problem is not in pat table");

$save_obj->save_problems({'write_to_chart' => 0, 'problems' => []});
chomp(my $write7_line = last_line($path));
ok($write7_line ne $write6_line, "New line written to chart");

$lineh = $EMR->emr_line($write7_line);
like($lineh->{'data'}, qr/Presenting problem removed: .+$/, "Problem list appears to have been written correctly");
unlike($lineh->{'data'}, qr/added:/, "Problem list appears to have been written correctly");
@problems = get_presenting_problems($ibex, $test_site);
is($problems[0], '0', "First presenting problem saved is not in pat table");
is($problems[1], '0', "Second presenting problem is not in pat table");
is($problems[2], '0', "Third presenting problem is not in pat table");
is($problems[3], '0', "Fourth presenting problem is not in pat table");
is($problems[4], '0', "Fifth presenting problem is not in pat table");

# Check template output
my $tmpl_output = $save_obj->get_picker(0);
like($tmpl_output, qr/'g':''/, "No gender in params");
like($tmpl_output, qr/'a':''/, "No age in params");
like($tmpl_output, qr/\[''\s*\,\s*''\s*\,\s*''\s*\,\s*''\s*\,\s*''\]/, "No presenting problems in params");
like($tmpl_output, qr/_updateGUIDs\(\);/, "Appears to have loaded inline-mode code");
unlike($tmpl_output, qr/closeWin/, "Appears to have loaded inline-mode code");

$tmpl_output = $save_obj->get_picker(1);
like($tmpl_output, qr/function _updateGUIDs\(\) {\s+return;/, "Appears to have loaded popup-mode code");
like($tmpl_output, qr/closeWin/, "Appears to have loaded popup-mode code");

test_query_load(\@fifth_save);
test_query_load(\@second_save);
test_query_load(\@start_save);

$save_obj->save_problems({'write_to_chart' => 1, 'problems' => \@fourth_save});
$tmpl_output = $save_obj->get_picker(0);
my $str = join('\s*\,\s*', map { "'$_'" } @fourth_save);
like($tmpl_output, qr/runDefaultQuery\(\[$str\s*\,\s*''\]/, "Presenting problems loaded in defaultQuery correctly when not provided");

$save_obj = IBEX::LYNX::PROBLEM->new($IDB, {'ibex' => $ibex, 'gender' => 'F'});
$tmpl_output = $save_obj->get_picker(0);
like($tmpl_output, qr/'g':'F'/, "Correct gender in params");

$save_obj = IBEX::LYNX::PROBLEM->new($IDB, {'ibex' => $ibex, 'gender' => 'F', 'days_old' => 10});
$tmpl_output = $save_obj->get_picker(0);
like($tmpl_output, qr/'a':'10'\s*\,\s*'g':'F'/, "Correct age and gender in params");

my $ret = eval { $save_obj->save_problems({'problems' => ''}) };
ok($@, "save_problems routine died when problems not passed correctly");

$ret = eval { $save_obj->save_problems({'problems' => \@fourth_save}) };
ok(!$@, "save_problems routine did not die");

# Test _get_table (internal, but it can be called in two ways)
is($save_obj->_get_table(), 'pat', '_get_table returns correct table for patient');
is($save_obj->_get_table($ibex), 'pat', '_get_table returns correct table for patient when provided with ibex number for patient in pat');
my $hst_pat = get_test_patient({'site' => $IBEX::AUTH::USER_SITE}, 1);
is($save_obj->_get_table($hst_pat->get_field('ibex')), 'hst', '_get_table returns correct table for patient when provided with ibex number for patient in hst');
$IDB->execute('DELETE FROM hst WHERE ibex=? AND site=?', $hst_pat->get_field('ibex'), $IBEX::AUTH::USER_SITE);

# Test get_tree inclusion of inactive presenting problems
my $probs = $IDB->select_row("SELECT present_prob_1, present_prob_2, present_prob_3, present_prob_4, present_prob_5 FROM pat WHERE site=$test_site AND ibex='$ibex'");
foreach (values(%{$probs})) {
  next unless $_;

  my $obj;

  # Activate PP and make sure it shows up
  set_field('lynx_problem', "problem_id=$_", 'status', 'A');
  $obj = IBEX::LYNX::PROBLEM->new($IDB, {'ibex' => $ibex});
  my $dump = Dumper($obj->get_tree());
  like($dump, qr/'$_'\s*=\s*>/, 'Active presenting problem is present in tree');

  # Inactivate PP and make sure it still shows up
  set_field('lynx_problem', "problem_id=$_", 'status', 'I');
  $obj = IBEX::LYNX::PROBLEM->new($IDB, {'ibex' => $ibex});
  $dump = Dumper($obj->get_tree());
  like($dump, qr/'$_'\s*=\s*>/, 'Inactive presenting problem is present in tree');
}

# Get rid of test patient in pat table, and delete their chart
sub cleanup {
  $IDB->execute('DELETE FROM pat WHERE site=? AND ibex=?', $test_site, $ibex) if $IDB;
  unlink $path;
}

sub count_levels {
  my $dump = shift; # Array Ref
  my $filter = shift;
  my $vl_count;
  my $all_descriptions_match = 1;
  foreach my $problemCategory (@{$dump}) {
    my $children = $problemCategory->{'c'};
    foreach my $ck (keys(%{$children})) {
      $vl_count++;
      if ($filter && $children->{$ck}->{'_t'} !~ /\Q$filter/i) {
        $all_descriptions_match = 0;
      }
    }
  }
  return (wantarray) ? ($vl_count, $all_descriptions_match) : $vl_count;
}

sub get_presenting_problems {
  my ($ibex, $site) = @_;
  
  my @cols = map { "present_prob_$_" } (1..5);
  my $res = $IDB->select_row('SELECT ' . join(',', @cols) . ' FROM pat WHERE site=? AND ibex=?', $site, $ibex);
  
  return @{$res}{@cols};
}

sub last_line {
  my $path = shift;
  open my $file, '<', $path;
  my @lines = <$file>;
  close($file);

  # Ignore inactivated line
  if (@lines) {
    if ($lines[-1] =~ /\-1/) {
      return $lines[-2];
    } else {
      return $lines[-1];
    }
  } else {
  	return '';
  }
}

sub test_query_load {
  my @list = @{$_[0]};
  $tmpl_output = $save_obj->get_picker(0,1,@list);
  my $str = join("'\\s*\\,\\s*'", @list);
  like($tmpl_output, qr/runDefaultQuery\(\['$str'\]/, "Presenting problems loaded in defaultQuery correctly");
}