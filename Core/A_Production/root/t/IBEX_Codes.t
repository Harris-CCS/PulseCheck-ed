# Automated tests for IBEX::Codes
#
# R. Rarey 03/24/09

use strict;
use Test::More 'no_plan';
use_ok('IBEX::Codes');
use_ok('TestMethods');
use_ok('IBEX::DB');
use_ok('Data::Dumper');
use_ok('IBEX::AdmissionRequest');

my $DB = IBEX::DB->create();
my $SITE = 255;

# Get a current test patient
my $test_pat = get_test_patient({'site' => $SITE});

# Get org information
foreach(1..8) {
  set_field('org', "site=$SITE", 'anycs' . $_, $SITE);
  set_field('org', "site=$SITE", 'anyname' . $_, 'Custom Code ' . $_);
}
my $org = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);

# Get user information
my $drs = $DB->select_row("SELECT * FROM drs WHERE loginid='RR' AND site=$SITE");
our $USER = $IBEX::AUTH::USER = $drs->{'num'};

my %GRD;
my $num=0;
map{ $GRD{$num++} = $_; } split //, $drs->{'grid'};

my $GRID = IBEX::Permission->new($drs->{'grid'});

# Test constants
is(IBEX::Codes::ANYNAMES(), 'anyname1,anyname2,anyname3,anyname4,anyname5,anyname6,anyname7,anyname8', "ANYNAMES constant is correct");
is(IBEX::Codes::ANYSETS(), 'anycs1,anycs2,anycs3,anycs4,anycs5,anycs6,anycs7,anycs8', "ANYSETS constant is correct");
is(IBEX::Codes::ANYCODES(), 'anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,anycode7,anycode8', "ANYNAMES constant is correct");
is(IBEX::Codes::NONE_TEXT(), '(none)', 'NONE_TEXT constant is correct');

is_deeply(\@IBEX::Codes::ANY, ['AD', 'AE', 'AF', 'AG', 'AR', 'AS', 'AT', 'AU'], "Custom code types are correct");

# Test constructor
my $codes = IBEX::Codes->new($DB, $test_pat->get_all_fields(), $org, undef, $drs);
isa_ok($codes, 'IBEX::Codes', 'Created new IBEX::Codes object with params');

my $most_codes = $DB->select_row("SELECT type,count(type) AS cnt FROM idx WHERE site=1 AND status IN('A','D') GROUP BY type ORDER BY cnt desc")->{'type'};
my %all_codes;
my $sql = "SELECT type,id,status,name FROM idx WHERE site=1 AND status IN('A','D') AND type IN('" . join("','",@IBEX::Codes::ANY) . "')";
while(my $res = $DB->select_rows($sql)) {
  push(@{$all_codes{$res->{'type'}}}, $res);
}

# Set some defaults
my @made_default;
foreach(@IBEX::Codes::ANY) {
  next unless $all_codes{$_};
  my @codes = @{$all_codes{$_}};
  my $last_code = $codes[-1];

  unless ($last_code->{'status'} eq 'D') {
    push(@made_default, $last_code);
    $DB->execute("UPDATE idx SET status='D' WHERE type='$last_code->{type}' AND id='$last_code->{id}'");
  }
}

# Test IBEX::Codes::get_idx_codes
foreach my $type (@IBEX::Codes::ANY) {
  next unless $all_codes{$type};
  my @codes_list = @{$all_codes{$type}};
  my @return_values = $codes->get_idx_codes(undef, $type, 1);
  my $return_ref = $codes->get_idx_codes(undef, $type, 1);

  ok(@codes_list == @return_values, "Got expected number of results back");
  isa_ok($return_ref, ref [], "Able to request and receive list ref");

  my @defaults = grep { $_->{'status'} eq 'D' } @codes_list;
  foreach(@return_values) {
    if ($_->{'selected'}) {
      is($_->{'status'}, 'D', "Default code selected when desired code not passed in");
    } else {
      is($_->{'status'}, 'A', "Got active status code, and it is not selected");
    }
  }

  foreach my $code (@codes_list) {
    @return_values = $codes->get_idx_codes($code->{'id'}, $type, 1);
    foreach(@return_values) {
      if ($_->{'selected'}) {
        is($_->{'id'}, $code->{'id'}, "Selected correct code when desired code passed in");
      } else {
        ok(($_->{'status'} eq 'D' || $_->{'status'} eq 'A'), "Default and/or Active code not selected when desired code passed in");
      }
    }

    # Now let's try it without OO calls
    # DB passed in
    my @return_values_2 = IBEX::Codes::get_idx_codes($DB, $code->{'id'}, $type, 1);

    is_deeply(\@return_values_2, \@return_values, "Got expected results in standard call with DB");

    # No DB passed in
    my @return_values_3 = IBEX::Codes::get_idx_codes($code->{'id'}, $type, 1);
    is_deeply(\@return_values_3, \@return_values, "Got expected results in standard call without DB");
  }
}

# Set old status back
foreach(@made_default) {
  $DB->execute("UPDATE idx SET status='A' WHERE type='$_->{type}' AND id='$_->{id}'");
}

# Test IBEX::Codes::get_code_name
my $c = 1;
foreach my $type (@IBEX::Codes::ANY) {
  next unless $all_codes{$type};
  my @codes_list = @{$all_codes{$type}};
  push(@codes_list, {'id' => 'THISDOESNOTEXIST'});

  my $default = ($c < 4) ? "This is the default" : undef;
  foreach(@codes_list) {
    my $name = $codes->get_code_name(1, $c, $_->{'id'}, $default);
    if ($default =~ /\S/) {
      if ($_->{'status'}) {
        is($name, $_->{'name'}, "Got expected value back when default provided but code name exists");
      } else {
        is($name, $default, "Got correct default value back when value not found");
      }
    } else {
      if ($_->{'status'}) {
        is($name, $_->{'name'}, "Expected value when default not provided and code name exists");
      } else {
        is($name, IBEX::Codes::NONE_TEXT(), "Got none back when value not found and default not provided");
      }
    }

    # Now let's try it without OO calls
    # DB passed in
    my $name_2 = IBEX::Codes::get_code_name($DB, 1, $c, $_->{'id'}, $default);

    is($name_2, $name, "Got expected results in standard call with DB");

    # No DB passed in
    my $name_3 = IBEX::Codes::get_code_name(1, $c, $_->{'id'}, $default);
    is($name_3, $name, "Got expected results in standard call without DB");
  }
  $c++;
}

# Test IBEX::Codes::get_custom_codes
my @items_array = split //, $org->{ 'data_items' };
my %data_items = map {
  $_ => $items_array[ $IBEX::AdmissionRequest::data_item_names{ $_ } ]
} keys %IBEX::AdmissionRequest::data_item_names;

my $codes = IBEX::Codes->new($DB, $test_pat->get_all_fields(), $org, \%data_items, $drs);
eval { $codes->get_custom_codes() };
ok(!$@, "get_custom_codes() call works without params");
$codes->{'data_items'} = undef;
eval { $codes->get_custom_codes() };
like($@, qr/Necessary items \(data_items\) have.* set for.*get_custom_codes/, "OO call to get_custom_codes failed with missing object attributes");
$codes->{'org'} = undef;
eval { $codes->get_custom_codes() };
like($@, qr/Necessary items \(data_items\s*,\s*org\) have.* set for.*get_custom_codes/, "OO call to get_custom_codes failed with missing object attributes");
$codes->{'drs'} = undef;
eval { $codes->get_custom_codes() };
like($@, qr/Necessary items \(data_items\s*,\s*org\s*,\s*drs\) have.* set for.*get_custom_codes/, "OO call to get_custom_codes failed with missing object attributes");
my $codes = IBEX::Codes->new(undef, $test_pat->get_all_fields(), $org, \%data_items, $drs);
$codes->get_custom_codes();
isa_ok($codes->{'db'}, 'IBEX::DB', 'IBEX::DB allocated when not provided in OO call');
my $test_ref = {'data_items' => $codes->{'data_items'},
                'org'        => $codes->{'org'},
                'drs'        => $codes->{'drs'},
               };

my $test_ref_2 = {'db' => []};
my $ret = IBEX::Codes::get_custom_codes($test_ref_2);
isa_ok($test_ref_2->{'db'}, 'IBEX::DB', 'DBH allocated if given non-IBEX::DB in standard call');
$test_ref_2->{'db'} = $DB;
$ret = IBEX::Codes::get_custom_codes($test_ref_2);
isa_ok($test_ref_2->{'db'}, 'IBEX::DB', 'DBH set correctly when provided in standard call');
$ret = IBEX::Codes::get_custom_codes($test_ref);
isa_ok($test_ref->{'db'}, 'IBEX::DB', 'DBH allocated if not provided in standard call');
my $c = 1;
foreach my $type (@IBEX::Codes::ANY) {
  next unless $all_codes{$type};
  is($ret->[$c-1]->{'custom_txt'}, $org->{'anyname' . $c}, "Got correct custom code name for anyname$c");
  $c++;
}

my %new_data_items = (
  'anycode1' => 'P',
  'anycode2' => 'P',
  'anycode3' => 'P',
  'anycode4' => 'P',
  'anycode5' => 'P',
  'anycode6' => 'P',
  'anycode7' => 'P',
  'anycode8' => 'P',
);

# Default all data items to present for these tests, then run them through
# required, absent, and back to present to continue the next tests in a known
# state.
foreach my $data_item (keys(%new_data_items)) {
  my $num = substr($data_item, 7, 1);
  my $type = $IBEX::Codes::ANY[$num-1];
  my ($id, $name);
  if ($type) {
    my $res = $DB->select_row("SELECT id,name FROM idx WHERE type='$type' AND site=$codes->{'org'}->{'anycs' . $num} AND status<>'I' ORDER BY name");
    $id = $res->{'id'};
    $name = $res->{'name'};
    $codes->{'pat'}->{'anycode' . $num} = $id;
  }
  foreach my $val ('R', 'A', 'P') {
    $new_data_items{$data_item} = $val;
    $codes->set_data_items(\%new_data_items);
    my ($ret, $required) = $codes->get_custom_codes();
    my @required_list = @{$required} > 0 ? @{$required} : ('');

    # Get code entry form as HTML
    # Check bolded/not bolded names
    foreach my $bold (0, 1) {

      # Check each "Change Patient" permission setting
      foreach my $change ('W','R','X') {
        my $grid = 'WWWWW' . $change;
        $codes->set_drs({'grid' => $grid});
        my $ret = $codes->get_custom_codes(1, $bold);
        my $test_ref = {'drs' => $codes->{'drs'},
                        'data_items' => $codes->{'data_items'},
                        'org' => $codes->{'org'},
                        'pat' => $codes->{'pat'},
                       };
        my $ret_2 = IBEX::Codes::get_custom_codes($test_ref, 1, $bold);
        is_deeply($ret, $ret_2, 'OO and standard calls return the same result');

        my $class = ($bold) ? 'title_info' : '';
        $class .= ' label';
        if ($val =~ /[AP]/) {
          ok((!grep { $_ eq $data_item } @required_list), "Absent/present data item $data_item not present in required list");
          if ($val eq 'A') {
            unlike($ret, qr/$data_item/, "Code entry not found in HTML output when set to absent");
          } else {
            like($ret, qr/$data_item/, "Code entry found in HTML output when set to present");
            like($ret, qr/"${data_item}_label"\s+class="$class"/, "Code entry style set correctly");
          }
        } else {
          ok((grep { $_ eq $data_item } @required_list), "Required data item $data_item is present in required list");
          like($ret, qr/$data_item/, "Code entry found in HTML output when set to required");
          like($ret, qr/"${data_item}_label"\s+class="required_field\s*$class"/, "Code entry looks required when set to required, style set correctly");
        }
        unless ($val eq 'A') {
          if ($change eq 'W') {
            like($ret, qr/<select name="$data_item" class="fixed_select">/, "User can choose custom codes with write permission");
            if ($id =~ /\S/) {
              like($ret, qr/\Q<option value="$id" selected>/, 'Correct item selected for user');
            }
          } else {
            like($ret, qr/<input type="hidden" name="$data_item"/, "User cannot choose custom codes with read/exclude permission");
          }
        }
      }
    }
  }
}