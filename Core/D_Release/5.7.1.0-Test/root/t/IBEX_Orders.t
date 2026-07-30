use strict;
use Test::More 'no_plan';

use_ok('IBEX::DB');
use_ok('IBEX::Orders');
use_ok('IBEX::Patient');
use_ok('IBEX::Permission');
use_ok('IBEX::Time');
use_ok('TestMethods');

BEGIN {
  *CORE::GLOBAL::exit = sub { if ((caller())[1] =~ /\Q$0/) { exit } };
}

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $site            = 255;
my $order_code      = 'ST CULT';
my $user_last_name  = 'Test';
my $user_first_name = 'Orders';
my $department      = 'MIC';

my @mnemonics = qw(numtest texttest2);

my $db        = IBEX::DB->create();
my $orderdate = IBEX::Time::timestamp();

# Get org table information and patient information
set_field('org', "site=$site", 'svccs', $site);
my $ORG = $db->select_row('SELECT * FROM org WHERE site=?', $site);

unless (ok($ORG->{'site'}, "Found org table information")) {
  diag("Could not retrieve org table information for site $site.  Cannot continue.");
  exit;
}

my $pat_ibex = $db->select_row('SELECT TOP 1 ibex FROM pat WHERE site=?', $site)->{'ibex'};
my $PAT = IBEX::Patient->new($pat_ibex)->get_all_fields();
my $hst_ibex = $db->select_row('SELECT TOP 1 ibex FROM hst WHERE site=?', $site)->{'ibex'};
my $HSTPAT = IBEX::Patient->new($hst_ibex)->get_all_fields();

my $failed_ref = undef;
my $ord = IBEX::Orders->new();
ok(ref($ord) eq $failed_ref, 'Empty constructor call failed');

$ord = IBEX::Orders->new('a');
ok(ref($ord) eq $failed_ref, 'Constructor failed with incorrect parameters');

$ord = IBEX::Orders->new('a', 'b');
ok(ref($ord) eq $failed_ref, 'Constructor failed with incorrect parameters');

$ord = IBEX::Orders->new('a', 'b', 'c');
ok(ref($ord) eq $failed_ref, 'Constructor failed with incorrect parameters');

$ord = IBEX::Orders->new('a', 'b', 'c', 'd');
ok(ref($ord) eq $failed_ref, 'Constructor failed with incorrect parameters');

$ord = IBEX::Orders->new($db);
ok(ref($ord) ne $failed_ref, 'Constructor passed with $db only');

my $DRS = $db->select_row('SELECT * FROM drs WHERE site=? AND first=? AND last=?', $site, $user_first_name, $user_last_name);
my $user_number = $DRS->{'num'};
unless($user_number) {
  my $res = $db->select_row('SELECT TOP 1 * FROM drs');
  delete $res->{'num'};
  $res->{'status'} = 'A';
  $res->{'type'} = 'A';
  $res->{'first'} = $user_first_name;
  $res->{'last'} = $user_last_name;
  $res->{'site'} = $site;
  my $sql = 'INSERT INTO drs (' . join(',', keys(%{$res})) . ') VALUES (' . join(',',(('?') x keys(%{$res}))) . ')';
  $db->execute($sql, values %{$res});
}
set_field('drs', "site=$site AND first='$user_first_name' AND last='$user_last_name'", 'hospid', 'IOET');
my $DRS = $db->select_row('SELECT * FROM drs WHERE site=? AND first=? AND last=?', $site, $user_first_name, $user_last_name);
$user_number = $DRS->{'num'};
unless($user_number) {
  diag("Could not create test user. Quitting.");
  exit;
}

set_orders_permission(IBEX::Permission::WRITE_PERM());

my $ord_tbl = substr( $ORG->{'orderentry'}, 1, 1 ) eq 'Y' ? 'ord_info' : 'ord';
my $ibex = $PAT->{'ibex'};
$ord = IBEX::Orders->new($db, $user_number);
isa_ok($ord, "IBEX::Orders", 'Constructor call success');

my $bad_num = 1000000;
my $out = redirect_stdout();
$ord = IBEX::Orders->new($db, $bad_num, 1);
like(${$out}, qr/unknown user/i, 'Unknown user reported to STDOUT for inbound order');

my $out = redirect_stdout();
$ord = IBEX::Orders->new($db, $bad_num);
like(${$out}, qr/ibex00.ibx?.*t=U/, 'User error redirect written to STDOUT for regular order');

my $out = redirect_stdout();
set_orders_permission(IBEX::Permission::READ_PERM());
$ord = IBEX::Orders->new($db, $user_number, 1);
like(${$out}, qr/does not have write permission/i, 'User lacking permission reported to STDOUT for inbound order');

my $out = redirect_stdout();
$ord = IBEX::Orders->new($db, $user_number);
like(${$out}, qr/ibex00.ibx?.*t=G/, 'Permission error redirect written to STDOUT for regular order');

set_orders_permission(IBEX::Permission::WRITE_PERM());

my $bad_pat = '19820301113600';
my $out = redirect_stdout();
$ord = IBEX::Orders->new($db, $user_number, 1);
$ord->set_pat();
$ord->set_pat($HSTPAT->{'ibex'});
$ord->set_pat();
is($ord->get_pat()->{'ibex'}, $HSTPAT->{'ibex'}, 'Previously-set patient used for set_pat() w/o arguments');

$ord->set_pat($bad_pat);
like(${$out}, qr/does not exist in system/i, 'Invalid patient error reported to STDOUT for inbound order');

my $out = redirect_stdout();
$ord = IBEX::Orders->new($db, $user_number);
$ord->set_pat($bad_pat);
like(${$out}, qr/ibex00.ibx?.*t=K/, 'Red penguin error redirect written to STDOUT for regular order');

my $INV_ORD_NUMBER;
ok(!$ord->set_order_number($INV_ORD_NUMBER), 'Called set_order_number');

my $input = "d=$bad_num";
ok($ord->parse_params( $input ) == undef, 'Called parse_params with invalid doctor');

like($ord->get_error(), qr/\S+/, 'Called get_error');

delete $ord->{'error'};
delete $ord->{'ord_doctor'};

$ord = IBEX::Orders->new($db, $user_number);
isa_ok($ord->get_print_rows(), ref [], 'Return from get_print_rows');
my $input_start = "p=$ibex&selall=D&S%7CCUSTOM%7Cname%7Ctextbox=&S%7C$order_code%7Cquantity%7Ccheckbox=1&S%7C$order_code%7CCOMMENT%7Ctext=Stool+sample+required&d=$user_number&d1=&enterbutton=Enter&cpw=19356";
unless(is($ord->parse_params($input_start), 1, 'Called parse_params')) {
  diag("Error set by parse_params: " . $ord->get_error());
}

ok(!$ord->set_pat($ord->get_param_value('p')), 'Called get_param_value');

ok(my $pat = $ord->get_pat(), 'Called get_pat');

ok(my $ordering_doc = $ord->get_ordering_doctor(), 'Called get_ordering_doctor');

ok(my $site = $ord->get_user_settings( 'site' ), 'Called get_user_settings');
isa_ok($ord->get_user_settings(), ref {}, 'Return from get_user_settings without a column');

my $TRXDATE = IBEX::Time::timestamp_no_seconds();
ok(!$ord->set_order_date( $TRXDATE ), 'Called set_order_date');

is($ord->get_site_settings('site'), $site, 'Called get_site_settings');
isa_ok($ord->get_site_settings(), ref {}, 'Return from get_site_settings without a column');

ok(!$ord->set_inbound(), 'Called set_inbound');
ok($ord->is_inbound(), 'Order marked as inbound');

my $input = $input_start . '&flag=' . IBEX::Orders::OUTBOUND();
my $outbound_order = IBEX::Orders->new($db, $user_number);
$outbound_order->parse_params($input);
ok(!$outbound_order->is_inbound(), 'Order marked as outbound with flag=' . IBEX::Orders::OUTBOUND());

my $input = $input_start . '&flag=' . IBEX::Orders::INBOUND();
my $inbound_order = IBEX::Orders->new($db, $user_number);
$inbound_order->parse_params($input);
ok($inbound_order->is_inbound(), 'Order marked as inbound with flag=' . IBEX::Orders::INBOUND());

my $inbound_order = IBEX::Orders->new($db, $user_number, 1);
ok($inbound_order->is_inbound(), 'Order marked as inbound when constructor argument provided');

my $input = $input_start . '&updatestat=' . IBEX::Orders::OUTBOUND();
my $inbound_order = IBEX::Orders->new($db, $user_number, 1);
$inbound_order->parse_params($input);
is($inbound_order->{'ioestatus'}, IBEX::Orders::OUTBOUND(), 'ioestatus set from parse_params');

my $input = $input_start;
my $more_input = $input;
$more_input =~ s/^p=\d+//;
$input =~ s/^p=\d+//;
$input = 'p=a' . $more_input;
my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input);
ok(!$order->{'ibex'}, 'ibex number not set with invalid input');

$input = 'p=200910111204' . $more_input;
my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input);
ok(!$order->{'ibex'}, 'ibex number not set with invalid input');

$input = 'p=' . $PAT->{'ibex'} . $more_input;
my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input);
is($order->{'ibex'}, $PAT->{'ibex'}, 'ibex number set properly from input params');

my $input = $input_start;
$input =~ s/d.*?=\d+//g;
my $order = IBEX::Orders->new($db, $user_number);
ok(!$order->parse_params($input), 'parse_params failed with ordering doctor');
like($order->get_error(), qr/ordering physician is required/i, 'Found expected error message');

# get lab order status and outstanding task flag
my $res = $db->select_row('SELECT ord1,ord47 FROM pat WHERE site=? AND ibex=?', $site, $ibex);
my $ord1 = $res->{'ord1'};
my $ord47 = $res->{'ord47'};
my $ord_num = $db->select_row("SELECT MAX(order_number) AS 'order_number' FROM $ord_tbl")->{'order_number'} + 1;
ok(!$ord->set_order_number( $ord_num ), 'Called set_order_number');

$input = 'p=' . $PAT->{'ibex'} . $more_input;
my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input);

our ($added_svc, $added_default, $added_info);
ok($ord->get_order_queries(), 'Called get_order_queries');
my $order_queries = $ord->get_order_queries();
is($order_queries, $ord->{'ord_queries'}, 'ord_queries is properly extracted');
isa_ok($order_queries, ref {}, 'Get expected ord_queries');

# Set up service
my $original_service = $db->select_row('SELECT * FROM svc WHERE code=? AND site=?', $order_code, $ORG->{'svccs'});
unless($original_service->{'code'}) {
  my %svc = (
    'code'          => $order_code,
    'status'        => 'A',
    'site'          => $ORG->{'svccs'},
    'name'          => 'Stool Culture',
    'dateadd'       => IBEX::Time::timestamp_no_seconds(),
    'datechg'       => '',
    'usradd'        => 1,
    'usrchg'        => 0,
    'amt'           => '0.00',
    'svctype'       => '52',
    'chgcode'       => '27041003',
    'face'          => 'L',
    'apc'           => '',
    'cpt'           => '',
    'prompt'        => '',
    'promptreq'     => 'N',
    'lrreq'         => '',
    'billto'        => 'H',
    'maxqty'        => 1,
    'repeat'        => 'Y',
    'repeatby'      => 0,
    'specimens'     => '',
    'multi'         => 'N',
    'hcpcs'         => '',
    'blood'         => '',
    'micro'         => '',
    'timereq'       => '',
    'datereq'       => '',
    'task'          => 'Y',
    'lvlpts'        => 0,
    'lvlmin'        => 0,
    'department'    => $department,
    'timeout'       => 0,
    'checkde'       => 'N',
    'cptmods'       => '',
    'pervisit'      => 'N',
    'cmt'           => 'N',
    'Lynx_Category' => '54201',
    'searchable'    => 'Y',
  );

  $db->execute('INSERT INTO svc (' . join(',', keys(%svc)) . ') VALUES (' . join(',',(('?') x keys %svc)) . ')', values %svc);
  my $err = $db->error();
  if ($err) {
    diag("Could not insert $order_code into svc table: " . $err->text());
    exit;
  }
  $added_svc = 1;
}

# Make sure service has the right starting values
set_field('svc', "code='$order_code' AND site=$ORG->{'svccs'}", 'status', 'A');
set_field('svc', "code='$order_code' AND site=$ORG->{'svccs'}", 'department', $department);

# Set up query defaults
my $original_default = $db->select_row('SELECT * FROM query_defaults WHERE svccode=? AND site=?', $order_code, $ORG->{'svccs'});
unless ($original_default->{'svccode'}) {
  my %default = (
    'site'             => $ORG->{'svccs'},
    'svccode'          => $order_code,
    'defvalue'         => 0,
    'req'              => 'N',
    'maledefault'      => '',
    'femaledefault'    => '',
    'display_on_chart' => 'N',
  );

  foreach my $mnemonic (@mnemonics) {
    $default{'mnemonic'} = $mnemonic;

    $db->execute('INSERT INTO query_defaults (' . join(',', keys(%default)) . ') VALUES (' . join(',',(('?') x keys %default)) . ')', values %default);
    my $err = $db->error();
    if ($err) {
      diag("Could not insert $order_code into query_defaults table: " . $err->text());
      exit;
    }
  }
  $added_default = 1;
}

# Make sure query defaults have the right starting values
set_field('query_defaults', "svccode='$order_code' AND site=$ORG->{'svccs'}", 'req', 'N');
set_field('query_defaults', "svccode='$order_code' AND site=$ORG->{'svccs'}", 'display_on_chart', 'N');

# Set up query mnemonics
my %original_mnemonics;
foreach my $query_mnemonic (@mnemonics) {
  $original_mnemonics{$query_mnemonic} = $db->select_row('SELECT * FROM query_info WHERE mnemonic=? AND site=?', $query_mnemonic, $ORG->{'svccs'});
  unless($original_mnemonics{$query_mnemonic}->{'mnemonic'}) {
    my %mnemonic = (
      'site'                => $ORG->{'svccs'},
      'mnemonic'            => $query_mnemonic,
      'description'         => $query_mnemonic . ' description',
      'maxlength'           => 100,
      'displaytype'         => 'number',
      'position'            => 100,
      'orderspage'          => 'N',
      'ordersonce'          => '',
      'genderdefaults'      => '',
      'codeset'             => '',
      'instruction'         => '',
      'ord_or_adreq'        => 'O',
      'adreq_default'       => '',
      'adreq_maledefault'   => '',
      'adreq_femaledefault' => '',
      'req'                 => 'N',
      'status'              => 'A',
      'display_on_chart'    => 'N',
    );

    $db->execute('INSERT INTO query_info (' . join(',', keys(%mnemonic)) . ') VALUES (' . join(',',(('?') x keys %mnemonic)) . ')', values %mnemonic);
    my $err = $db->error();
    if ($err) {
      diag("Could not insert $query_mnemonic into query_info table: " . $err->text());
      exit;
    }

    $added_info = 1;
  }
}

# Make sure queries have the right starting values
$db->execute('UPDATE query_info SET req=?, status=?, display_on_chart=? WHERE mnemonic IN(' . join(',', (('?') x @mnemonics)) . ') AND site=?', 'N', 'A', 'N', @mnemonics);

# place an order
unless(ok($ord->place_orders(), 'Called place_orders')) {
  diag($ord->get_error());
}

ok(my $losecs = $ord->get_losecs(), 'Called get_losecs');
my $trx = $db->select_row('SELECT * FROM trx WHERE ibex=? AND site=? AND losecs=?', $ibex, $site, $losecs);
my $ord_details = $db->select_row("SELECT * FROM $ord_tbl WHERE ibex=? AND site=? AND losecs=?", $ibex, $site, $losecs);
is($trx->{'type'}, 'Q', 'trx entry created for order');
ok($ord_details->{'losecs'}, $ord_tbl . ' entry created for order');
my $ord_queries = $db->select_row('SELECT count(*) AS cnt FROM ord_queries WHERE ibex=? AND site=? AND losecs=?', $ibex, $site, $losecs);

my $order_info = $ord->get_orders();
ok(exists $order_info->{$losecs}, 'Found order info in result from get_orders()');
foreach my $order (values %{$order_info}) {
  is($order->{'ibex'}, $ibex, 'Order is associated with correct patient');
}
ok(!$ord_queries->{'cnt'}, 'No queries saved with order');

# place an order again
unless(ok($ord->place_orders(), 'Called place_orders')) {
  diag($ord->get_error());
}
my @losecs_list = $ord->get_losecs();
is(@losecs_list, 2, 'Received all losecs values when using get_losecs() with wantarray');

isa_ok($ord->get_print_rows(), ref [], 'Return from get_print_rows');

ok($ord->get_service_info(), 'Called get_service_info');

ok(!$ord->set_task_indicator(), 'Called set_task_indicator');

ok(!$ord->get_comment(), 'Called get_comment');

ok(!$ord->get_reason(), 'Called get_reason');

# After changing queries and defaults, redo order. Should get queries this time.
set_field('query_defaults', "svccode='$order_code' AND site=$ORG->{'svccs'}", 'req', 'Y');
$db->execute('UPDATE query_info SET req=? WHERE mnemonic IN(' . join(',', (('?') x @mnemonics)) . ') AND site=?', 'Y', @mnemonics, $ORG->{'svccs'});
$ord = IBEX::Orders->new($db, $user_number);
$ord->parse_params($input_start);
$ord->set_pat($ord->get_param_value('p'));

# place an order
unless(ok($ord->place_orders(), 'Called place_orders')) {
  diag($ord->get_error());
}

push(@losecs_list, $ord->get_losecs());
my $losecs = $ord->get_losecs();
my $trx = $db->select_row('SELECT * FROM trx WHERE ibex=? AND site=? AND losecs=?', $ibex, $site, $losecs);
my $ord_details = $db->select_row("SELECT * FROM $ord_tbl WHERE ibex=? AND site=? AND losecs=?", $ibex, $site, $losecs);
is($trx->{'type'}, 'Q', 'trx entry created for order');
ok($ord_details->{'losecs'}, $ord_tbl . ' entry created for order');
my $ord_queries = $db->select_row('SELECT count(*) AS cnt FROM ord_queries WHERE ibex=? AND site=? AND losecs=?', $ibex, $site, $losecs);

is($ord_queries->{'cnt'}, scalar(@mnemonics), 'Correct number of queries saved with order');

my $order_queries = $ord->get_order_queries();
my $order_query = $ord->get_order_query($losecs);

foreach my $ord_query (@$order_query) {
  my $my_mnemonic = $ord_query->get_mnemonic();
  ok(grep($my_mnemonic, @mnemonics), $my_mnemonic . ' is returned from IBEX::Query::get_mnemonics');
  ok($ord_query->is_active(), 'is_active() called, query is active as expected');
}

ok(exists $order_queries->{$losecs}, 'get_order_queries extracted the losecs of the newly placed order');

# Check time/date entry fields, make sure their values are stored in the DB
# if the values are valid. Make sure queries in general are not saved when
# inactive or if the 'req' attribute is empty.
my %types = (
  'time'     => {'yy' => '2011', 'mm' => '05', 'dd' => '26', 'hh' => '10', 'min' => '40'},
  'timeonly' => {'hour' => '10', 'minute' => '40'},
  'dateonly' => {'yy' => '2011', 'mm' => '05', 'dd' => '26', }
);
foreach my $type (keys %types) {
  my $expected_val = join('', @{$types{$type}}{'yy', 'mm', 'dd', 'hh', 'min', 'hour', 'minute'});
  $db->execute('UPDATE query_info SET displaytype=? WHERE mnemonic=? AND site=?', $type, $mnemonics[0], $ORG->{'svccs'});

  my $input = $input_start;
  foreach my $f (keys(%{$types{$type}})) {
    $input .= "&S%7C$order_code%7C$mnemonics[0]%7C$type|$f=$types{$type}->{$f}";
  }

  foreach my $add ('', '1') {
    $ord = IBEX::Orders->new($db, $user_number);
    my $qinput = $input . $add;
    $ord->parse_params($qinput);
    $ord->set_pat($ord->get_param_value('p'));
    unless(ok($ord->place_orders(), 'Called place_orders')) {
      diag($ord->get_error());
    }
    push(@losecs_list, $ord->get_losecs());
    my $losecs = $ord->get_losecs();
    while(my $res = $db->select_rows('SELECT * FROM ord_queries WHERE mnemonic=? AND ibex=? AND site=? AND losecs=?', $mnemonics[0], $ibex, $site, $losecs)) {
      if ($add) {
        unlike($res->{'value'}, qr/\S/, 'Input not stored when format incorrect');
        unlike($res->{'display_value'}, qr/\S/, 'Display value not set when format incorrect');
      } else {
        is($res->{'value'}, $expected_val, 'Input stored correctly when format correct');
        like($res->{'display_value'}, qr/\S/, 'Display value has content when format correct');
        isnt($res->{'display_value'}, $res->{'value'}, 'Value and display value differ');
      }
    }
  }

  # Inactive queries should not be saved
  $db->execute('UPDATE query_info SET status=? WHERE mnemonic=? AND site=?', 'I', $mnemonics[0], $ORG->{'svccs'});
  $ord = IBEX::Orders->new($db, $user_number);
  $ord->parse_params($input);
  $ord->set_pat($ord->get_param_value('p'));
  unless(ok($ord->place_orders(), 'Called place_orders')) {
    diag($ord->get_error());
  }
  push(@losecs_list, $ord->get_losecs());
  my $losecs = $ord->get_losecs();
  my $count = $db->select_row('SELECT count(*) AS cnt FROM ord_queries WHERE mnemonic=? AND ibex=? AND site=? AND losecs=?', $mnemonics[0], $ibex, $site, $losecs)->{'cnt'};
  ok(!$count, 'Queries were not saved when inactive');
  $db->execute('UPDATE query_info SET status=? WHERE mnemonic=? AND site=?', 'A', $mnemonics[0], $ORG->{'svccs'});

  my $order_queries = $ord->get_order_queries();
  ok(grep(/$losecs/, keys %$order_queries), 'get_order_queries extracted the losecs inactive');

  # Queries that do not have a required attribute should not be saved
  set_field('query_defaults', "svccode='$order_code' AND site=$ORG->{'svccs'}", 'req', '');
  $ord = IBEX::Orders->new($db, $user_number);
  $ord->parse_params($input);
  $ord->set_pat($ord->get_param_value('p'));
  unless(ok($ord->place_orders(), 'Called place_orders')) {
    diag($ord->get_error());
  }
  push(@losecs_list, $ord->get_losecs());
  my $losecs = $ord->get_losecs();
  my $count = $db->select_row('SELECT count(*) AS cnt FROM ord_queries WHERE mnemonic=? AND ibex=? AND site=? AND losecs=?', $mnemonics[0], $ibex, $site, $losecs)->{'cnt'};
  ok(!$count, 'Queries were not saved when req is empty');
  set_field('query_defaults', "svccode='$order_code' AND site=$ORG->{'svccs'}", 'req', 'N');
}

# Test other, code, email, instruction, and alpha pager queries
#
# TODO: Have test create code sets and test them
foreach my $type ('other', 'code', 'email', 'instruction', 'email') {
  $db->execute('UPDATE query_info SET displaytype=? WHERE mnemonic=? AND site=?', $type, $mnemonics[0], $ORG->{'svccs'});
  $ord = IBEX::Orders->new($db, $user_number);

  my $value = 'testvalue';
  my $input = $input_start . "&S%7C$order_code%7C$mnemonics[0]%7C$type=$value";
  $ord->parse_params($input);
  $ord->set_pat($ord->get_param_value('p'));
  unless(ok($ord->place_orders(), 'Called place_orders')) {
    diag($ord->get_error());
  }

  push(@losecs_list, $ord->get_losecs());
  my $losecs = $ord->get_losecs();

  while(my $res = $db->select_rows("SELECT * FROM $ord_tbl,ord_queries WHERE mnemonic=? AND $ord_tbl.ibex=? AND $ord_tbl.site=? AND $ord_tbl.losecs=? AND ord_queries.losecs=$ord_tbl.losecs AND ord_queries.site=$ord_tbl.site AND ord_queries.ibex=$ord_tbl.ibex", $mnemonics[0], $ibex, $site, $losecs)) {
#    if ($type eq 'email') {
#      like($res->{'error'}, qr/\S/, 'Error message set for alpha pager query');
#    }
    is($res->{'value'}, $value, 'Value stored properly for query');
  }
}

# Check message queueing
my $path;
foreach my $path_part ($ORG->{'root'}, 'link', 'snd') {
  $path .= $path_part . '\\';
  mkdir $path unless (-d $path);
}

my $queue_file = $path . $ibex;
unlink $queue_file;
ok(!-e $queue_file, "Queue file does not yet exist");
$ord->queue_messages();
ok(-e $queue_file, "Queue file exists after queue_messages()");
unlink $queue_file;

# More input parameter parsing tests
my $reason = 'Canceling';
my $input = $input_start . '&global:REASON=' . $reason;
my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input);
is($order->get_reason(), $reason, 'Reason parsed and set by parse_params()');

my $comment = 'The patient needs this';
my $input = $input_start . '&global:COMMENT=' . $comment;
my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input);

my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input_start . '&global:COMMENT=');

my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input_start . '&global:DDOROTHER:Option1');

my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input_start . '&global:DDOROTHER:other:Random user input');

my $order = IBEX::Orders->new($db, $user_number);
$order->parse_params($input_start . '&local:DDOROTHER:other:Random user input');

# clean up data
sub cleanup {
  if ($db) {
    # restore the pat order fields
    $db->execute('UPDATE pat set ord1=?,ord47=? WHERE ibex=? AND site=?', $ord1, $ord47, $ibex, $site);

    # delete the transaction and orders
    foreach my $table ('trx', $ord_tbl, 'ord_queries') {
      $db->execute('DELETE FROM ' . $table . ' WHERE site=? AND ibex=? AND losecs IN(' .join(',', (('?') x @losecs_list)) . ')', $site, $ibex, @losecs_list);
    }

    # remove svc if added, or restore it
    if ($added_svc) {
      $db->execute('DELETE FROM svc WHERE code=? AND site=?', $order_code, $ORG->{'svccs'});
    }

    # remove query defaults if added, or restore it
    if ($added_default) {
      $db->execute('DELETE FROM query_defaults WHERE svccode=? AND site=?', $order_code, $ORG->{'svccs'});
    }

    # remove query mnemonics if added, or restore them
    if ($added_info) {
      $db->execute('DELETE FROM query_info WHERE mnemonic IN(' . join(',', (('?') x @mnemonics)) . ') AND site=?', @mnemonics, $ORG->{'svccs'});
    } else {
      foreach my $query_mnemonic (@mnemonics) {
        $db->execute('UPDATE query_info SET displaytype=?, req=?, status=?, display_on_chart=? WHERE mnemonic=? AND site=?', @{$original_mnemonics{$query_mnemonic}}{'displaytype','req','status','display_on_chart'}, $query_mnemonic, $ORG->{'svccs'});
      }
    }

    # give user their original orders permission
    set_orders_permission(substr($DRS->{'grid'}, IBEX::Permission::ORDERS(), 1));

    $db->close();
  }
}

sub set_orders_permission {
  my $perm = shift;

  my $grid = $DRS->{'grid'};
  substr($grid, IBEX::Permission::ORDERS(), 1, $perm);
  $db->execute('UPDATE drs SET grid=? WHERE num=?', $grid, $DRS->{'num'});
}
