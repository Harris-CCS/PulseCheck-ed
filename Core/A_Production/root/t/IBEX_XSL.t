use strict;

use Test::More qw/no_plan/;
use TestMethods;

my $obj = test_object('IBEX::XSL');
my $root = get_root();

my $fop_loc = $root . '\fop\fop';
unless(-e $fop_loc) {
  diag("FOP is not installed at $fop_loc. Cannot continue.");
  exit;
}
my $res = `java 2>&1`;
if ($res =~ /is not recognized as/i) {
  diag("Java is not installed on this system. Cannot continue.");
  exit;
}

my @slash_check = ('I have no backslashes', 'I \have \a \few');

my @slash_check_oo = @slash_check;
my @changed_slashes = $obj->_clean_dir_backslashes(@slash_check_oo);
is($slash_check_oo[0], $slash_check[0], 'string without backslashes was not changed in OO');
ok($slash_check_oo[1] !~ /\\/ && $slash_check_oo[1] =~ /\//, 'backslashes were replaced with slashes in OO');

my @slash_check_func = @slash_check;
my @changed_slashes = $obj->_clean_dir_backslashes(@slash_check_func);
is($slash_check_func[0], $slash_check[0], 'string without backslashes was not changed in function');
ok($slash_check_func[1] !~ /\\/ && $slash_check_func[1] =~ /\//, 'backslashes were replaced with slashes in function');

is_deeply(\@slash_check_oo, \@slash_check_func, 'Same resulting array from OO or function call');

$obj->{'has_rendered'} = 1;
$obj->_clear_render();
is($obj->{'has_rendered'}, undef, '_clear_render undefined the attribute');

my $fake_attrib = 5;
is($obj->_set_attrib('fake_attrib', $fake_attrib), $fake_attrib, 'single value properly set');
is($obj->_get_attrib('fake_attrib'), $fake_attrib, 'single value properly gotten');

my @fake_attrib = (25321, 67);
is_deeply($obj->_set_attrib('fake_attrib_array', \@fake_attrib), \@fake_attrib, 'array properly set');

my @additional_fake = ('b', 'werge');
my @total_fake = (@fake_attrib, @additional_fake);
is_deeply($obj->_append_attrib('fake_attrib_array', \@additional_fake), \@total_fake, 'attrib properly appended');

ok(!$obj->_append_attrib('fake_attrib_array', 14), 'appending non-array ref returns nothing');
is_deeply($obj->_get_attrib('fake_attrib_array', \@additional_fake), \@total_fake, 'appending non-array ref did not change attrib');

ok( $obj->_get_xsl_root(), 'can call $obj->_get_xsl_root() without params' );

ok( $obj->_layout_template(),
    'can call $obj->_layout_template() without params' );

ok( $obj->_make_xsl_root(), 'can call $obj->_make_xsl_root() without params' );

my @imports = qw(import1 import2 import3);
$obj->add_imports(@imports);
is((scalar @{$obj->_get_attrib('imports')}), (scalar @imports), 'imports have correct number');
is_deeply($obj->_get_attrib('imports'), \@imports, 'imports are properly set');
$obj->clear_imports();
is(scalar @{$obj->_get_attrib('imports')}, 0, 'imports properly cleared');

my @includes = qw(include1 include2 include3);
$obj->add_includes(@includes);
is((scalar @{$obj->_get_attrib('includes')}), (scalar @includes), 'includes have correct number');
is_deeply($obj->_get_attrib('includes'), \@includes, 'includes are properly set');
$obj->clear_includes();
is(scalar @{$obj->_get_attrib('includes')}, 0, 'includes properly cleared');

my @variables = qw(variable1 variable2 variable3);
$obj->add_variables(@variables);
is((scalar @{$obj->_get_attrib('variables')}), (scalar @variables), 'variables have correct number');
is_deeply($obj->_get_attrib('variables'), \@variables, 'variables are properly set');
$obj->clear_variables();
is(scalar @{$obj->_get_attrib('variables')}, 0, 'variables properly cleared');

ok(! $obj->render_xsl(), 'render fails without a file' );

my $file = 'IBEX_XSL_test.xsl';
open my $xsl, '>', $file;
print $xsl '<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="1.0" xmlns:fo="http://www.w3.org/1999/XSL/Format"><xsl:template match="/" name="layout"><fo:root><fo:layout-master-set><fo:simple-page-master page-width="21.0cm" margin="2cm" master-name="A4-portrait" page-height="29.7cm"><fo:region-body></fo:region-body></fo:simple-page-master></fo:layout-master-set><fo:page-sequence master-reference="A4-portrait"><fo:flow font-family="Arial" flow-name="xsl-region-body" font-size="14pt"><fo:block><xsl:apply-templates></xsl:apply-templates></fo:block></fo:flow></fo:page-sequence></fo:root></xsl:template></xsl:stylesheet>', "\n";
close $xsl;

$obj->file($file);
is($obj->file, $file, 'file properly set');
is($obj->_get_attrib('file'), $file, 'file is an attribute');

my $type = 'pdf';
$obj->type($type);
is($obj->type, $type, 'type properly set');
is($obj->_get_attrib('type'), $type, 'type is an attribute');

ok( $obj->_xsl_output(), 'can call $obj->_xsl_output() without params' );

my $site = get_test_site();

$IBEX::AUTH::USER_SITE = $site;
isa_ok( $obj->org(), 'IBEX::Org', 'org is an IBEX::Org object when no params are used' );

delete $obj->{'_attribs'}->{'org'};
isa_ok( $obj->org({'site' => $site}), 'IBEX::Org', 'org is an IBEX::Org object when a hash ref is sent' );

delete $obj->{'_attribs'}->{'org'};
isa_ok( $obj->org($site), 'IBEX::Org', 'org is an IBEX::Org object when a site number is sent' );

my $org = IBEX::Org->new($site);
isa_ok($obj->org($org), 'IBEX::Org', 'passing in an IBEX::Org object returns something that');
is_deeply($obj->org, $org, 'org is the passed-in object');
ok( $obj->render_xsl(), 'render passes after a file is set' );

my $output_file = 'IBEX_XSL_test.' . $type;

my $xml_input= 'IBEX_XSL_test.xml';
open my $test_file, '>', $xml_input;
print $test_file '<root_tag><child_tag /></root_tag>';
close $test_file;
is($obj->transform( $xml_input, $output_file ), undef, '$obj->transform() did not get a severe failure' );

## start over so we can properly test init()
$obj = IBEX::XSL->new();

$obj->init($file);
ok(!$obj->file, 'file was not set by init when it was not in a hash ref');
$obj->init({'file' => $file, 'type' => $type});
ok($obj->file && $obj->type, 'init works with only some values');
$obj->init({'file' => $file, 'type' => $type, 'org' => $site});
ok($obj->file && $obj->type && $obj->org, 'file, org, and type were set by init');

$obj->type('badfaketype');
ok($obj->transform($xml_input, $output_file), 'transform failed when a bad type was set');

unlink $file;
unlink $xml_input;
unlink $output_file;