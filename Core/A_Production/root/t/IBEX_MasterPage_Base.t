use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::AUTH;
use File::Basename;
use IBEX::MasterPage::Constants;

my $db = IBEX::DB->create();

use_ok('IBEX::MasterPage::Base');

my $mp = test_object('IBEX::MasterPage::Base');

# test page
is( $mp->page(), 'IBEX_MasterPage_Base', 'page() can find the program name' );
$mp->{'page'} = '';
$IBEX::AUTH::GLPAGE = 'test';
is( $mp->page(), 'test', 'page() can retrieve $IBEX::AUTH::GLPAGE' );
is( $mp->page('test'), 'test', 'page(test) sets properly' );
is( $mp->page(), 'test', 'page(test) gets properly' );

# test idb
is( $mp->idb($db), $db, 'idb($db) sets properly' );
isa_ok( $mp->idb(), 'IBEX::DB', 'idb()' );

# test body_js
isa_ok( $mp->body_js(), ref {}, 'body_js()' );
$mp->unload('function()');
#is( $mp->body_js()->{'onbeforeunload'}, 'function()', 'body_js() returns data with onbeforeunload' );
$mp->keep_focus(1);
ok( $mp->body_js()->{'onblur'}, 'body_js() returns data with onblur' );

# test external_files_js
ok( my $files = $mp->external_files_js(), 'external_files_js() returns data' );
my @files = split /\n/, $files;
foreach my $file (@files) {
    like( $file, qr/(?:load|queue)(?:CSS|JS)/, $file.' is loadable' );
}

# test fontsize
is( $mp->fontsize(), IBEX::MasterPage::Constants::DEFAULT_FONTSIZE(), 'fontsize() returns default fontsize' );

# test head_js
is( $mp->head_js(), 3, 'head_js() returns 3 items' );

# test javascript
is( my @arrayref = $mp->javascript(['something1.js']), 2, 'javascript(arrayref) returns data' );
$mp->page('ibex4b');
is( my @hashref_load = $mp->javascript({'something2.js'=>'load'}), 3, 'javascript(hashref) returns data' );
is( my @array = $mp->javascript('something3.js','something4.js'), 5, 'javascript(array) returns data' );

# test loader_js
ok( $mp->loader_js, 'loader_js() returns data' );

# test no_cache
$mp->page('test');
ok( $mp->no_cache(), 'no_cache() returns true for test page' );
$ENV{'REQUEST_METHOD'} = 'POST';
ok( !$mp->no_cache(), 'no_cache() returns false for POST' );
$mp->page('ibex23');
ok( !$mp->no_cache(), 'no_cache() returns false for login page' );
ok( $mp->no_cache(1), 'no_cache(1) returns true' );

# test strip_bottom
ok( !$mp->strip_bottom('</div></body></html>'), 'strip_bottom() removes html tags' );

# test timeout_page
$mp->page('ibex70');
ok( !$mp->timeout_page(), 'timeout_page() returns false for ibex70' );
$mp->page('test');
ok( $mp->timeout_page(), 'timeout_page() returns true for test page' );

# test toolbar_links
ok( !$mp->toolbar_links(), 'toolbar_links() returns nothing' );
