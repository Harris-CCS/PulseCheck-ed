## lib39 test program
##
## written: 6/1/07
##

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use strict;
use Test::More 'no_plan';
use Crypt::OpenSSL::DSA;
use Digest::SHA1('sha1','sha1_hex');
use Data::Dumper;

use_ok('IBEX::DB');
use_ok('IBEX::DrugDB');
use_ok('IBEX::EMR');
use_ok('IBEX::Escape');
use_ok('IBEX::Org');
use_ok('IBEX::Permission');
use_ok('IBEX::Utils');
use_ok('lib16');
use_ok('TestMethods');
require_ok('lib34.ibx');
require_ok('lib39.ibx');

my $SITE = 255;
my @delete_losecs;

set_field('org', "site=$SITE", 'nctcs', 1);


my $ORG = IBEX::Org->new($SITE);
# Requires a global $DB variable to use the database.
my $DB = IBEX::DB->create();
ok($DB,"got database");

my $ROOT = get_root();
ok($ROOT,"\$ROOT has value: $ROOT");
ok(-e $ROOT, '$ROOT exists');

my $sr = $ROOT.'sign\\report.prv';
my $ibex = '20060830101430';
my $privkey = Crypt::OpenSSL::DSA->read_priv_key($sr);
my $prams = 'trusted_signature='.$privkey->sign(sha1($ibex))."p=$ibex";
my $rs = 'the head'.chr(13) . chr(10) . chr(13) . chr(10).'the body <ibexml\><error type="a error"/';
my $obj = _ibex_stub_http_request->new($rs,200);

ok(ibex_stub::verify_trusted_signature($prams) == 20060830101430, "Success Trusted signature");
ok(ibex_stub::url_encode('http://localhost//') =~ /\%/g,"Success ibex_stub::url_encode");
ok(ref($obj),"Success _ibex_stub_http_request object set");
ok($obj->_get_data('body') == 'the body <ibexml\><error type="a error"/',"Success _get_data");
ok($obj->get_body() == 'the body <ibexml\><error type="a error"/',"Success _get_body");
ok($obj->get_status() == 200,"Success get_status");
ok($obj->get_all() == 'the body <ibexml\><error type="a error"/',"Success _get_all");
is($obj->get_headers(), undef, 'Success get_headers');

$rs = "Content-type:text/xml" . chr( 13 ) . chr( 10 ) . chr( 13 ) . chr( 10 ) . "Foo";
my $obj = _ibex_stub_http_request->new($rs,200);
is($obj->get_header_item('content-type'), 'text/xml', 'Success get_header_item');
is($obj->get_header_item('CONTENT-TYPE'), 'text/xml', 'Success get_header_item incorrect case');
is($obj->get_tag('foo'), undef, 'get_tag returns expected result without XML');

$rs = "Content-type:text/xml" . chr( 13 ) . chr( 10 ) . chr( 13 ) . chr( 10 ) . "<xml><foo>bar</foo></xml>";
my $obj = _ibex_stub_http_request->new($rs,200);
is($obj->get_tag('foo'), 'bar', 'get_tag returns expected result with XML');
is($obj->get_tag('bar'), undef, 'get_tag returns expected result with XML and invalid node');

$rs = "Content-type:text/plain" . chr( 13 ) . chr( 10 ) . chr( 13 ) . chr( 10 ) . "<xml><foo>bar</foo></xml>";
my $obj = _ibex_stub_http_request->new($rs,200);
is($obj->get_tag('foo'), undef, 'get_tag returns expected result with XML and incorrect content-type');

# get a 'USER'  from the database
my $USER = get_test_user($SITE);

my $current_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
my $drs_update_sql = 'UPDATE drs SET home=?, ibex=? WHERE num=?';

# Make sure user starts off with write permissions to medication services
update_med_perm(IBEX::Permission::WRITE_PERM());

# get an 'IBEX'  from the database
my $pat = get_test_patient({'site' => $SITE}, 1);
my $IBEX = $pat->get_field('ibex');

my $nctnum       = '5';
my $subsection   = 'CHART TEST';
my $data         = 'added by lib39.t test';
my $abnormal     = 'N';

my $EMR = IBEX::EMR->new($SITE, $IBEX, {'for_writing' => 1});
my $PATFILE = $EMR->{'emr_file'}; #IBEX::CHART::get_chart_file($SITE, $IBEX);
my $PATDIR = $PATFILE;
$PATDIR =~ s/\d{14}\.txt//;

if ( ! -e $PATFILE ) {
  IBEX::Utils::create_directory($PATDIR);
	open my $FP, '>', $PATFILE;
	close $FP;
}
ok (-e $PATFILE, "Chart File exists");

my @chart = get_chart_content($PATFILE);
my @original_content = @chart;
my $count = scalar @chart;

my $r = $ROOT;
$ROOT = undef;
*IBEX::Utils::get_root = sub { return $ROOT };
is(ibex_stub::verify_trusted_signature($prams), 'no root', "Trusted signature fails without \$ROOT");

$ROOT = $r;
$prams = $privkey->sign(sha1($IBEX))."p=$IBEX";
is(ibex_stub::verify_trusted_signature($prams), 'no sig', "Trusted signature fails without signature");

$prams = 'trusted_signature='.$privkey->sign(sha1($IBEX))."p=$IBEX";
ok(ibex_stub::verify_trusted_signature($prams) == $IBEX, "Success Trusted signature");

my $set_home = 'index.mpex';
my $set_ibex = IBEX::Time::timestamp();
$DB->execute($drs_update_sql, $set_home, $set_ibex, $USER);
my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home set for testing');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex set for testing');

my $info = ibex_stub::post_to_chart($IBEX, $nctnum, $subsection, $data, $abnormal, $USER);
ok ($info == 1, "ibex='$IBEX', user=$USER, return from post_to_chart() is OK");
my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to post_to_chart()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to post_to_chart()');

@chart = get_chart_content($PATFILE);

ok (@chart == ($count+1), 'Chart is one entry larger');
my $line = IBEX::EMR::emr_line($chart[-1]);
is($line->{'nct'}, $nctnum, 'NCT number is correct');
is($line->{'section'}, 'ADMIN', "Part Name is loaded correctly");
is($line->{'part'}, $subsection, "Subsection '$subsection' is correct");
is($line->{'data'}, "^c=$data", "Tag and data loaded correctly");
is($line->{'user'}, $USER, 'Entry is attributed to correct user number');

$ENV{'HTTP_SOMETHING'} = 'Foo';

$info = ibex_stub::post_to_chart($IBEX, $nctnum, $subsection, $data, undef, $USER);
my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to post_to_chart()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to post_to_chart()');

@chart = get_chart_content($PATFILE);

ok (@chart == ($count+2), 'Chart is one entry larger');
my $line = IBEX::EMR::emr_line($chart[-1]);
is($line->{'nct'}, $nctnum, 'NCT number is correct');
is($line->{'section'}, 'ADMIN', "Part Name is loaded correctly");
is($line->{'part'}, $subsection, "Subsection '$subsection' is correct");
is($line->{'data'}, "^c=$data", "Tag and data loaded correctly");
is($line->{'user'}, $USER, 'Entry is attributed to correct user number');

# Test med_freetext
my $med_count_sql = "SELECT count(*) AS cnt FROM med WHERE ibex=? AND site=?";
my $med_count = $DB->select_row($med_count_sql, $IBEX, $SITE)->{'cnt'};
my $med_name = 'Freetext Med';
my $med_notes = 'Some text';
my $med_route = 'IV';

my $info = ibex_stub::med_freetext($IBEX, $med_name, $med_notes, undef, $med_route);
ok(!$info, "Return from med_freetext() is bad without user number");
$info = ibex_stub::med_freetext($IBEX, $med_name, $med_notes, $USER, $med_route);
ok($info, "Return from med_freetext() is OK with correct params");

my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to med_freetext()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to med_freetext()');

my $new_med_count = $DB->select_row($med_count_sql, $IBEX, $SITE)->{'cnt'};
my $new_med = $DB->select_row("SELECT TOP 1 * FROM med WHERE ibex=? AND site=? ORDER BY order_date DESC", $IBEX, $SITE);
push(@delete_losecs, $new_med->{'losecs'});
is($new_med_count, ($med_count+1), "New FT med added to patient");
is($new_med->{'status'}, IBEX::Medication::ACTIVE(), 'New FT med has correct active status');
is($new_med->{'type'}, 'M', 'New FT med has correct type');
is($new_med->{'name'}, $med_name, 'New FT med has correct name');
is($new_med->{'route'}, $med_route, 'New FT med has correct route');
is($new_med->{'med_notes'}, $med_notes, 'New FT med has correct notes');
is(substr($new_med->{'order_date'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'New FT med has an order date that makes sense');
is($new_med->{'order_for_usr'}, $USER, 'New FT med has correct order_for_usr');
is($new_med->{'order_usr'}, 0, 'New FT med has correct order_usr');
my $details_count = $DB->select_row("SELECT count(*) AS cnt FROM med_details WHERE ibex=? AND site=? AND losecs=?", $IBEX, $SITE, $new_med->{'losecs'})->{'cnt'};
ok(!$details_count, 'med_details entry not created for free text medication');

my $user_name = $DB->select_row("SELECT first + ' ' + last AS name FROM drs WHERE num=?", $USER)->{'name'};
$user_name = quotemeta(IBEX::Escape::chart_escape($user_name));
@chart = get_chart_content($PATFILE);
ok(@chart == ($count+3), 'Chart is three entries larger');
my $line = IBEX::EMR::emr_line($chart[-1]);
is($line->{'nct'}, IBEX::EMR::NCT_MED_SVC(), 'NCT number is correct');
is($line->{'losecs'}, $new_med->{'losecs'}, 'Losecs is correct');
is($line->{'section'}, 'MEDICATION SERVICE', 'Section is correct');
is($line->{'user'}, $USER, 'Entry is attributed to correct user number');
is($line->{'part'}, $med_name, 'Entry part is set to med name');
like($line->{'data'}, qr/Free text order: \Q$med_name : $med_notes/i, 'Med name and notes present in entry data');
like($line->{'data'}, qr/Entered by: Interface/, 'Order is marked as entered by interface');
like($line->{'data'}, qr/Ordered by: $user_name/, 'Order is marked as ordered by correct user');

# Test med_change_status
my $output;
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, 0, 'ack');
ok(!$info, 'Return from med_change_status is bad without entry user');
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'badstat');
ok(!$info, 'Return from med_change_status is bad without valid new status');
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'badstat', undef, \$output);
ok(!$info, 'Return from med_change_status is bad without valid new status');
like($output, qr/Invalid status passed/i, 'Error output set when reference provided');
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'hold', undef, \$output);

my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to med_change_status()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to med_change_status()');

my $med_sql = "SELECT * FROM med WHERE ibex=? AND site=? AND losecs=?";
my $updated_med = $DB->select_row($med_sql, $IBEX, $SITE, $new_med->{'losecs'});
is($updated_med->{'status'}, $new_med->{'status'}, 'Updated FT med has correct active status');
is($updated_med->{'type'}, $new_med->{'type'}, 'Updated FT med has correct type');
is($updated_med->{'name'}, $new_med->{'name'}, 'Updated FT med has correct name');
is($updated_med->{'route'}, $new_med->{'route'}, 'Updated FT med has correct route');
is($updated_med->{'med_notes'}, $new_med->{'med_notes'}, 'Updated FT med has correct notes');
is(substr($updated_med->{'order_date'}, 0, 8), substr($new_med->{'order_date'}, 0, 8), 'Updated FT med has an order date that makes sense');
is(substr($updated_med->{'hold_date'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Updated FT med has a hold date that makes sense');
is(substr($updated_med->{'hold_sysdate'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Updated FT med has a hold sysdate that makes sense');
is($updated_med->{'hold_usr'}, $USER, 'Updated FT med has been held by provided user number');
is($updated_med->{'order_for_usr'}, $new_med->{'order_for_usr'}, 'Updated FT med has correct order_for_usr');
is($updated_med->{'order_usr'}, $new_med->{'order_usr'}, 'Updated FT med has correct order_usr');
ok(!$updated_med->{'unhold_sysdate'}, 'No FT med give sysdate');
ok(!$updated_med->{'give_sysdate'}, 'No FT med give sysdate');
ok(!$updated_med->{'stop_sysdate'}, 'No FT med stop sysdate');
ok(!$updated_med->{'discontinue_sysdate'}, 'No FT med discontinue sysdate');
ok(!$updated_med->{'discontinued_sysdate'}, 'No FT med discontinued sysdate');
ok(!$updated_med->{'cancel_sysdate'}, 'No FT med cancel sysdate');
my $details_count = $DB->select_row("SELECT count(*) AS cnt FROM med_details WHERE ibex=? AND site=? AND losecs=?", $IBEX, $SITE, $new_med->{'losecs'})->{'cnt'};
ok(!$details_count, 'med_details entry not created for free text medication');

@chart = get_chart_content($PATFILE);
ok(@chart == ($count+5), 'Chart is five entries larger');
my $line = IBEX::EMR::emr_line($chart[-1]);
is($line->{'nct'}, -1, 'Inactivation line written');
$line = IBEX::EMR::emr_line($chart[-2]);
is($line->{'nct'}, IBEX::EMR::NCT_MED_SVC(), 'NCT number is correct');
is($line->{'losecs'}, $new_med->{'losecs'}, 'Losecs is correct');
is($line->{'section'}, 'MEDICATION SERVICE', 'Section is correct');
is($line->{'user'}, $USER, 'Entry is attributed to correct user number');
is($line->{'part'}, $med_name, 'Entry part is set to med name');
like($line->{'data'}, qr/Free text order: \Q$med_name : $med_notes/i, 'Med name and notes present in entry data');
like($line->{'data'}, qr/Entered by: Interface/, 'Order is marked as entered by interface');
like($line->{'data'}, qr/Ordered by: $user_name/, 'Order is marked as ordered by correct user');
like($line->{'data'}, qr/Held by: $user_name/, 'Order is marked as held by correct user');
like($line->{'data'}, qr/Reason: Not specified/i, "Order failed over to 'Not specified' hold reason");

my $unhold_reason = 'Test Unhold Reason';
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'unhold', $unhold_reason, \$output);
$updated_med = $DB->select_row($med_sql, $IBEX, $SITE, $new_med->{'losecs'});
is($updated_med->{'hold_usr'}, 0, 'Updated FT med hold_usr has been cleared out after unhold');
is($updated_med->{'unhold_usr'}, $USER, 'Updated FT med has been unheld by provided user number');
is(substr($updated_med->{'unhold_date'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Updated FT med has an unhold date that makes sense');
is(substr($updated_med->{'unhold_sysdate'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Updated FT med has an unhold sysdate that makes sense');


my $discontinued_reason = 'Bad Discontinued Reason';
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'discontinued', $discontinued_reason, \$output);
$updated_med = $DB->select_row($med_sql, $IBEX, $SITE, $new_med->{'losecs'});
ok(!$updated_med->{'discontinue_usr'}, 'No FT med discontinue_usr after discontinued');
ok(!$updated_med->{'discontinued_usr'}, 'No FT med discontinued_usr without a discontinue first');
my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to med_change_status()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to med_change_status()');

my $discontinue_reason = 'Test Discontinue Reason';
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'discontinue', $discontinue_reason, \$output);
$updated_med = $DB->select_row($med_sql, $IBEX, $SITE, $new_med->{'losecs'});
is($updated_med->{'discontinue_usr'}, $USER, 'Updated FT med discontinue_usr');
is($updated_med->{'discontinued_usr'}, 0, 'No FT med discontinued_usr');
is(substr($updated_med->{'discontinue_date'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Updated FT med has an discontinued date that makes sense');
is(substr($updated_med->{'discontinue_sysdate'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Updated FT med has an discontinued sysdate that makes sense');
my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to med_change_status()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to med_change_status()');

$discontinued_reason = 'Test Discontinued Reason';
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'discontinued', $discontinued_reason, \$output);
$updated_med = $DB->select_row($med_sql, $IBEX, $SITE, $new_med->{'losecs'});
ok(!$updated_med->{'discontinue_usr'}, 'No FT med discontinue_usr after discontinued');
is($updated_med->{'discontinued_usr'}, $USER, 'Updated FT med discontinued_usr');
my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to med_change_status()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to med_change_status()');

@chart = get_chart_content($PATFILE);
ok(@chart == ($count+11), 'Chart is eleven entries larger');
my $line = IBEX::EMR::emr_line($chart[-1]);
is($line->{'nct'}, -1, 'Inactivation line written');
$line = IBEX::EMR::emr_line($chart[-2]);

like($line->{'data'}, qr/Held by: $user_name/, 'Order is marked as held by correct user');
like($line->{'data'}, qr/Reason: Not specified/i, "Order failed over to 'Not specified' hold reason");
like($line->{'data'}, qr/Hold canceled by: $user_name/, 'Order is marked as held by correct user');
like($line->{'data'}, qr/Reason: \Q$unhold_reason/i, "Order used provided unhold reason in chart");

like($line->{'data'}, qr/Discontinue by: $user_name/, 'Order is marked as discontinue by correct user');
like($line->{'data'}, qr/Reason: Not specified/i, "Order failed over to 'Not specified' discontinue reason");
like($line->{'data'}, qr/Discontinued by: $user_name/, 'Order is marked as discontinue by correct user');
like($line->{'data'}, qr/Reason: \Q$discontinued_reason/i, "Order used provided discontinued reason in chart");

$output = '';
$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'unhold', $unhold_reason, \$output);
ok(!$info, 'Bad response from attempt to unhold med that is not on hold');
like($output, qr/Cannot cancel hold of an order that was not on hold/i, "Bad response set XML with message");

$info = ibex_stub::med_change_status($IBEX, $new_med->{'losecs'}, $USER, $USER, 'unhold', $unhold_reason);
ok(!$info, 'Bad response from attempt to unhold med that is not on hold');
like($output, qr/Cannot cancel hold of an order that was not on hold/i, "Output unchanged");

# Test med_ndc
my $med_time = IBEX::Time::timestamp();
$info = ibex_stub::med_ndc($IBEX, 'a', $USER, 'IV', 1, 'mg', $med_time, 'None');
ok(!$info, "med_ndc had bad return without valid ndc");

my $drug_info = IBEX::DrugDB->new($ORG, $DB)->get_drug_info_by_brand('tylenol')->[0];
my $ndc = $drug_info->{'ndc'};
$info = ibex_stub::med_ndc($IBEX, $ndc, 0, 'IV', 1, 'mg', $med_time, 'None');
ok(!$info, "med_ndc had bad return without a user number");

$info = ibex_stub::med_ndc($IBEX, $ndc, 0, 'IVKLASDJHFALKSDHFAKSLDFHLKAJSHD', 1, 'mg', $med_time, 'None');
ok(!$info, "med_ndc had bad return without a valid route");

$info = ibex_stub::med_ndc($IBEX, $ndc, $USER, 'IV', 1, 'mg', $med_time, 'None');
ok($info, "med_ndc had good return with valid parameters");
push(@delete_losecs, $info);

my $new_drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
is($new_drs->{'home'}, $set_home, 'drs.home unchanged by call to med_ndc()');
is($new_drs->{'ibex'}, $set_ibex, 'drs.ibex unchanged by call to med_ndc()');

my $new_med = $DB->select_row($med_sql, $IBEX, $SITE, $info);
my $new_med_details = $DB->select_row("SELECT * FROM med_details WHERE ibex=? AND site=? AND losecs=?", $IBEX, $SITE, $info);

is($new_med->{'order_for_usr'}, $USER, 'New med has correct order_for_usr');
is($new_med->{'order_usr'}, 0, 'New med has correct order_usr');
is($new_med->{'route'}, 'IV', 'New med has correct route');
is(substr($new_med->{'order_date'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'New med has an order date that makes sense');
is($new_med->{'type'}, 'M', 'New med has correct type');
is($new_med->{'status'}, IBEX::Medication::ACTIVE(), 'New med has correct active status');
is($new_med->{'unit'}, 'mg', 'New med has correct unit');
is(substr($new_med->{'med_time'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'New med has a med_time that makes sense');
is($new_med_details->{'brand_name'}, $drug_info->{'brand'}, 'New med has correct brand');
is($new_med_details->{'drug_route'}, $drug_info->{'route'}, 'New med has correct route');
is($new_med_details->{'drug_form'}, $drug_info->{'dose_form'}, 'New med has correct dose');
is($new_med_details->{'active_id'}, $drug_info->{'drug'}, 'New med has correct dnum');
is($new_med_details->{'drug_category_id'}, $drug_info->{'drugcat'}, 'New med has correct drug category');
is($new_med_details->{'active_name'}, $drug_info->{'active'}, 'New med has correct active name');

@chart = get_chart_content($PATFILE);
ok(@chart == ($count+12), 'Chart is twelve entries larger');
my $line = IBEX::EMR::emr_line($chart[-1]);
is($line->{'losecs'}, $info, 'New chart line has correct losecs');
is(substr($line->{'sys_time'},0,8), substr(IBEX::Time::timestamp(),0,8), 'New line has a system time that makes sense');
is(substr($line->{'user_time'},0,8), substr(IBEX::Time::timestamp(),0,8), 'New line has a user time that makes sense');
is($line->{'user'}, $USER, 'New line has correct user number');
is($line->{'section'}, 'MEDICATION SERVICE', 'New line has correct section');
is($line->{'part'}, $new_med_details->{'brand_name'}, 'New line has correct part');
is($line->{'nct'}, IBEX::EMR::NCT_MED_SVC(), 'New line has correct NCT');
like($line->{'data'}, qr/Order: \Q$line->{'part'}/i, 'Chart data has correct order information');
like($line->{'data'}, qr/Ordered by: $user_name/i, 'Chart data has correct ordering user');
like($line->{'data'}, qr/Entered by: Interface/, 'Chart data has correct entry user');

# Test permission issues

# User with read permission to med services should not be able to order meds or
# change a med status, and we should get an error response back.
my $fatal = $ROOT . '\\root\\fatal.log';
my $fatal_backup = $fatal . '.bak';
unlink $fatal_backup if (-e $fatal_backup);
rename($fatal, $fatal_backup) if (-e $fatal);

$output = '';
update_med_perm(IBEX::Permission::READ_PERM());

my $ret = ibex_stub::med_change_status($IBEX, $info, $USER, $USER, 'ack', undef, \$output);
is($ret, 0, 'med_change_status had bad return without write permission');
like($output, qr/Not authorized/i, 'Got expected error message added to provided scalar');

$ret = ibex_stub::med_ndc($IBEX, $ndc, $USER, 'IV', 1, 'mg', $med_time, 'None', undef, \$output);
ok(!$ret, 'Got bad return from med_ndc w/o write permission');
like($output, qr/Not authorized/i, 'Expected error message was set');

$output = '';
$ret = ibex_stub::med_ndc($IBEX, $ndc, 293487239457, 'IV', 1, 'mg', $med_time, 'None', undef, \$output);
ok(!$ret, 'Got bad return from med_ndc w/o valid user');
like($output, qr/\S/, 'Error message was set');

$output = '';
$ret = ibex_stub::med_freetext($IBEX, $med_name, $med_notes, $USER, $med_route, \$output);
ok(!$ret, 'Got bad return from med_freetext w/o write permission');
like($output, qr/Not authorized/i, 'Expected error message was set');

$output = '';
$ret = ibex_stub::med_freetext($IBEX, $med_name, $med_notes, 293487239457, $med_route, \$output);
ok(!$ret, 'Got bad return from med_freetext w/o valid user');
like($output, qr/\S/, 'Error message was set');

$ret = ibex_stub::med_freetext($IBEX, $med_name, $med_notes, 293487239457, $med_route);
ok(!$ret, 'Got bad return from med_freetext w/o valid user');

my $orig_output = $output;
my $ret = ibex_stub::med_change_status($IBEX, $info, $USER, $USER, 'ack');
is($ret, 0, 'med_change_status had bad return without write permission');
is($output, $orig_output, 'Output was not changed when not provided');

# Change user back to write permission and it should work
update_med_perm(IBEX::Permission::WRITE_PERM());
my $ret = ibex_stub::med_change_status($IBEX, $info, $USER, $USER, 'ack');
ok($ret, 'med_change_status had good return with write permission');
push(@delete_losecs, $ret);

$ret = ibex_stub::med_ndc($IBEX, $ndc, $USER, 'IV', 1, 'mg', $med_time, 'None');
like($ret, qr/^\d+$/, 'med_ndc had good return with write permission');
push(@delete_losecs, $ret);

$ret = ibex_stub::med_freetext($IBEX, $med_name, $med_notes, $USER, $med_route);
like($ret, qr/^\d+$/, 'med_freetext had good return with write permission');
push(@delete_losecs, $ret);

my $d = '';
ibex_stub::_add_user_to_param(0, $d);
is($d, '', 'User not added when user number is not valid');
ibex_stub::_add_user_to_param(1, $d);
like($d, qr/lib39.+=1/, 'User added when user number is valid');

my $losecs = ibex_stub::_losecs_return('<ibexml losecs="10"></ibexml>');
is($losecs, 10, 'Got correct losecs back');
my $bad_xml = '<ibexml losecs=10"></ibexml>';
$losecs = ibex_stub::_losecs_return($bad_xml);
is($losecs, $bad_xml, 'Got XML back when XML is invalid');

my $data = _ibex_stub_http_request::_get_data({'a' => '<ibexml><error type="F"'}, 'a');
is($data, 'F', 'Got error type back');
$data = _ibex_stub_http_request::_get_data({'a' => 'Foo'}, 'a');
is($data, 'Foo', 'Got complete string back when error type not present');

my @header_tests = (
  ['A:B', ['a','B']],
  ['AB',  ['AB']],
  ['Content-type:  text/plain  ', ['content-type', 'text/plain']],
);

foreach(@header_tests) {
  my @result = (_ibex_stub_http_request::parse_headers($_->[0]));
  is_deeply(\@result, $_->[1], 'Expected and actual returns for parse_headers() match');
}

sub cleanup {
  if ($PATFILE && @original_content) {
    open my $chart, '>', $PATFILE;
    print $chart @original_content;
    close $chart;
  }
  foreach(@delete_losecs) {
    $DB->execute("DELETE FROM med WHERE ibex=? AND site=? AND losecs=?", $IBEX, $SITE, $_);
    $DB->execute("DELETE FROM med_details WHERE ibex=? AND site=? AND losecs=?", $IBEX, $SITE, $_);
  }

  $DB->execute("DELETE FROM logg WHERE ref='ibex4q' AND usr=0 AND status='G'");
  if ($current_drs) {
    $DB->execute($drs_update_sql, $current_drs->{'home'}, $current_drs->{'ibex'}, $USER);
  }

  if ($fatal) {
    unlink $fatal if (-e $fatal);
    rename($fatal_backup, $fatal) if (-e $fatal_backup);
  }
}

sub get_chart_content {
  my $chart_file = shift;

  open my $FP, $chart_file;
  my @chart = <$FP>;
  close $FP;

  return @chart;
}

sub update_med_perm {
  my $new_perm = shift;
  set_field('drs', "num=$USER", 'grid', $new_perm, IBEX::Permission::MEDICATION_SVC());
}