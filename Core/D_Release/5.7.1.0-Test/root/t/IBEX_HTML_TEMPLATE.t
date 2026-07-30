# Automated tests for IBEX::HTML::TEMPLATE
#
# R. Rarey 03/25/2009

use strict;
use Test::More tests => 10;

use lib '..';
chdir ('..');

use_ok('IBEX::HTML::TEMPLATE');

my $mp_start = $ENV{'MOD_PERL'};

ok(IBEX::HTML::TEMPLATE::create('simple_message.tmpl'),"Success IBEX::HTML::TEMPLATE::create");

my $str = "'~!@#\$%^&*()_+-=[]{};':\",./<>?\|\n\nABCDEFGHJIJKLMNOPQRSTUVWXYZ\n\rabcdefg";
my %expected_results = ('url'  => '%27%7E%21%40%23%24%25%5E%26%2A%28%29_%2B-%3D%5B%5D%7B%7D%3B%27%3A%22%2C.%2F%3C%3E%3F%7C%0A%0AABCDEFGHJIJKLMNOPQRSTUVWXYZ%0A%0Dabcdefg',
                        'js'   => '\\\'~!@#$%^&*()_+-=[]{};\\\':\",./<>?|\n\nABCDEFGHJIJKLMNOPQRSTUVWXYZ\n\rabcdefg',
                        'html' => "&#39;~!@#\$%^&amp;*()_+-=[]{};&#39;:&quot;,./&lt;&gt;?|\n\nABCDEFGHJIJKLMNOPQRSTUVWXYZ\n\rabcdefg",
                        ''     => "&#39;~!@#\$%^&amp;*()_+-=[]{};&#39;:&quot;,./&lt;&gt;?|\n\nABCDEFGHJIJKLMNOPQRSTUVWXYZ\n\rabcdefg");
foreach ('url','js','html','') {
  my $tmpl = IBEX::HTML::TEMPLATE::create('simple_message.tmpl',$_);
  ok(($tmpl->{'options'}->{'default_escape'} eq uc($_)), "Default escape type set");
}

my $tmpl = IBEX::HTML::TEMPLATE::create('simple_message.tmpl','blah');
ok(($tmpl->{'options'}->{'default_escape'} == undef), "Default escape was not set for invalid escape type");
ok(($tmpl->{'options'}->{'cache'} != 1), "Template caching is disabled when mod_perl is disabled");

$ENV{'MOD_PERL'} = 1;
$tmpl = IBEX::HTML::TEMPLATE::create('simple_message.tmpl');
ok(($tmpl->{'options'}->{'cache'} == 1), "Template caching is enabled when mod_perl is enabled");

$ENV{'MOD_PERL'} = undef;
$tmpl = IBEX::HTML::TEMPLATE::create('simple_message.tmpl');
ok(($tmpl->{'options'}->{'cache'} != 1), "Template caching is disabled when mod_perl is disabled");

# Restore MOD_PERL environment variable, just in case.
$ENV{'MOD_PERL'} = $mp_start;