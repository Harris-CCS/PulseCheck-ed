# Automated tests for lib07 (Medication info display for the right side of med services)


use Test::More 'no_plan';

require_ok('lib07.ibx');

# Test replace_bold
my @replace_bold_tests = (
  ['&lt;b&gt;', '<B>'],
  ['&lt;B&gt;', '<B>'],
  ['&lt;/b&gt;', '</B>'],
  ['&lt;/B&gt;', '</B>'],
  ['&lt;B&gt;Foo&lt;/b&gt;', '<B>Foo</B>'],
);
foreach(@replace_bold_tests) {
  is(replace_bold($_->[0]), $_->[1], "replace_bold(" . $_->[0] . ") returned expected result");
}

# Test stt
my $ret = stt('given', 'name', {}, {});
is_deeply($ret, {}, "Empty return from stt when type is missing");

my $ret = stt('given', 'name', {'given' => {1 => 1}}, {});
is($ret->{'stat_title'}, 'name', 'Got expected stat_title');
is($ret->{'stat_date'}, '', 'No stat_date without provided date/time');
is($ret->{'stat_usr'}, undef, 'No stat_usr without provided user number');

my $ret = stt('given', 'name', {'given' => {'user' => 1}}, {});
is($ret->{'stat_usr'}, undef, 'No stat_usr without provided drs information');

my $ret = stt('given', 'name', {'given' => {'user' => 1}}, {1 => 'Foobar'});
is($ret->{'stat_usr'}, 'Foobar', 'Got expected stat_usr with drs num and information');

my $give = '20101228115959';
my $ret = stt('given', 'name', {'given' => {'user' => 1, 'date' => $give}}, {1 => 'Foobar'});
is($ret->{'stat_usr'}, 'Foobar', 'Got expected stat_usr with drs num and information');
is($ret->{'stat_date'}, IBEX::Time::date2str($give), 'Got expected stat_date with date/time information');
