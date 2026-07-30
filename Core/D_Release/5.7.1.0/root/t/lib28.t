# Tests for functionality in lib28
#
# R. Rarey 06/22/09

use Test::More 'no_plan';
use Test::Deep;
use_ok('strict');
use_ok('IBEX::DB');
use_ok('IBEX::Time');
use_ok('Time::Local');
use_ok('XML::Parser');
require_ok('lib28.ibx');

my $DB = IBEX::DB->create();

# Test main package methods

# Test unroll
my %UPEN;
my $ORG = $DB->select_row("SELECT * FROM org WHERE site=1");

# Create test pen files to be sure we have everything we need
my $test_xml  = $ORG->{'penroot'} . 'GHI_3_4_3.xml';
my $test_jpg  = $ORG->{'penroot'} . 'ABC_1_2_1.jpg';
my $test_jpg2 = $ORG->{'penroot'} . 'ABC_1_2_2.jpg';
my $test_foo  = $ORG->{'penroot'} . 'DEF_2_3_2.foo';

foreach($test_xml, $test_jpg, $test_jpg2, $test_foo) {
  open my $f, '>', $_;
  print $f 'TEST DATA';
  close $f;
}

opendir PEN, $ORG->{'penroot'};
my @PEN = grep !/^\./, readdir PEN;
closedir PEN;

unroll(\%UPEN, \@PEN, $ORG);
is($UPEN{'ABC_1_2'}->{'images'}->[0], 'ABC_1_2_1.jpg', 'unroll stored JPG file name correctly');
is($UPEN{'ABC_1_2'}->{'images'}->[1], 'ABC_1_2_2.jpg', 'unroll stored JPG file name correctly');
is($UPEN{'ABC_1_2'}->{'imagecount'}, 2, 'unroll set imagecount correctly');
is($UPEN{'GHI_3_4'}, undef, 'unroll deleted XML file unique key when parsing failed');
unlink($test_xml, $test_jpg, $test_jpg2, $test_foo);

# Now with valid XML
open my $f, '>', $test_xml;
print $f $_ while (<DATA>);
close $f;

opendir PEN, $ORG->{'penroot'};
my @PEN = grep !/^\./, readdir PEN;
closedir PEN;

unroll(\%UPEN, \@PEN, $ORG);

is($UPEN{'GHI_3_4'}->{'datfile'}, $test_xml, 'unroll stored XML file name correctly');
my $etime = timelocal('09', '15', '14', '25', '05', '109');
is($UPEN{'GHI_3_4'}->{'timestamp'}, $etime, 'unroll set timestamp correctly');
ok((grep { $_ eq 'checked_area'} (keys (%{$UPEN{'GHI_3_4'}->{'values'}}))), 'unroll set checked area correctly');
ok((grep { $_ eq 'unchecked_area' } (keys (%{$UPEN{'GHI_3_4'}->{'fvals'}}))), 'unroll set unchecked area correctly');
ok((!grep { $_ eq 'wtf_area' } (keys %{$UPEN{'GHI_3_4'}->{'values'}}, keys %{$UPEN{'GHI_3_4'}->{'fvals'}})), 'unroll did nothing with unfamiliar area');
my $name = $DB->select_row("SELECT name FROM idx WHERE type='AY' AND id='$pid' AND status='A' AND site=1")->{'name'};
is($UPEN{'GHI_3_4'}->{'title'}, $name, 'unroll set title correctly');
is($UPEN{'GHI_3_4'}->{'penid'}, 'abc', 'unroll set penid correctly');

unlink($test_xml);

# Test fmt_data
cmp_deeply([fmt_data('A_1_210.txt')],
           ['A_1_210',undef,'txt'],
           'fmt_data parsed string correctly'
          );

cmp_deeply([fmt_data('A_1_210_100.txt')],
           ['A_1_210','100','txt'],
           'fmt_data parsed string correctly'
          );

cmp_deeply([fmt_data('A_1_210_100.txta')],
           [undef, undef, undef],
           'fmt_data parsed string correctly - extension must be three characters'
          );

cmp_deeply([fmt_data('A_1_210_100.t')],
           [undef, undef, undef],
           'fmt_data parsed string correctly - extension must be three characters'
          );

cmp_deeply([fmt_data('A.txt')],
           [undef, undef, undef],
           'fmt_data parsed string correctly - invalid format'
          );

cmp_deeply([fmt_data('----_1_2_3.txt')],
           ['----_1_2', '3', 'txt'],
           'fmt_data parsed string correctly - unusual input'
          );

# Test pendata package methods
%pendata::PENDATA         = ('A' => 1);
%pendata::PENNAMEVAL      = ('B' => 2);
%pendata::PENFVAL         = ('C' => 3);
$pendata::CHAR            = 'D';
$pendata::IBEX_PAGE_ORDER = 'E';

# Test init
pendata::init();
ok(!keys(%pendata::PENDATA), '%PENDATA cleared by call to init()');
ok(!keys(%pendata::PENNAMEVAL), '%PENNAMEVAL cleared by call to init()');
ok(!keys(%pendata::PENFVAL), '%PENFVAL cleared by call to init()');
is($pendata::CHAR, '', '$CHAR cleared by call to init()');
is($pendata::IBEX_PAGE_ORDER, '', '$IBEX_PAGE_ORDER cleared by call to init()');

# Test ibex_page_order
# TODO: Possible bug here.  Should $IBEX_PAGE_ORDER be cleared on invalid params?
pendata::ibex_page_order(undef, undef, 'A', '1');
is($pendata::IBEX_PAGE_ORDER, undef, 'ibex_page_order with invalid params didn\'t set $IBEX_PAGE_ORDER');

pendata::ibex_page_order(undef, undef, 'order', '10');
is($pendata::IBEX_PAGE_ORDER, '10', 'ibex_page_order with valid params set $IBEX_PAGE_ORDER');

# Test ibex_area_ and char
$pendata::PENDATA = ();

foreach('A','Z','1','A','1',0) {
  $pendata::CHAR = $_;
  pendata::ibex_area_();
  is(@{$pendata::PENDATA{'ibex_area'}}[-1], $_, 'Call to ibex_area_ set pushed $CHAR value');

  pendata::char(undef, $_);
  is($pendata::CHAR, $_, 'Call to char set $CHAR value correctly');
}

# Test page
%pendata::PENDATA = ();
pendata::page(undef, undef, 'address', 'A');
is($pendata::PENDATA{'paperid'}, 'A', 'Call to page set $PENDATA{\'paperid\'} correctly');

pendata::page(undef, undef, 'address', 'B');
is($pendata::PENDATA{'paperid'}, 'A,B', 'Call to page appended to $PENDATA{\'paperid\'} correctly');

# Test ibex_book
%pendata::PENDATA         = ('A' => 1);
%pendata::PENNAMEVAL      = ('B' => 2);
%pendata::PENFVAL         = ('C' => 3);
$pendata::CHAR            = 'D';
$pendata::IBEX_PAGE_ORDER = 'E';

pendata::ibex_book();
ok(!keys(%pendata::PENNAMEVAL), 'Call to ibex_book cleared out %PENNAMEVAL');
ok(!keys(%pendata::PENFVAL), 'Call to ibex_book cleared out %PENFVAL');
is($pendata::CHAR, '', 'Call to ibex_book cleared out $CHAR');
is($pendata::PENDATA{'paperid'}, undef, 'Call to ibex_book cleared out %PENDATA');
is($pendata::PENDATA{'timestamp'}, undef, 'Call to ibex_book without params did not set $PENDATA{\'timestamp\'}');

my $now = timelocal(localtime);
my $ts = IBEX::Time::timestamp();

pendata::ibex_book(undef, undef, 'timestamp', $ts);
ok(((($pendata::PENDATA{'timestamp'} - $now) <= 0) &&
    (($pendata::PENDATA{'timestamp'} - $now) >= -75)),
   'ibex_book set $PENDATA{\'timestamp\'} correctly'
);

# Test area
%pendata::PENNAMEVAL = ();
%pendata::PENFVAL = ();
pendata::area(undef, undef, 'checked', 'true', 'name', 'name');
is($pendata::PENNAMEVAL{'name'}, 1, 'Call to area set $PENNAMEVAL{\'name\'} correctly');
is($pendata::PENFVAL{'name'}, undef, 'Call to area did not set $PENFVAL{\'name\'}');

pendata::area(undef, undef, 'checked', 'false', 'name', 'other name');
is($pendata::PENFVAL{'other name'}, 1, 'Call to area set $PENFVAL{\'name\'} correctly');
is($pendata::PENNAMEVAL{'other name'}, undef, 'Call to area did not set $PENNAMEVAL{\'name\'}');

# Test book
%pendata::PENDATA = ();
pendata::book(undef, undef, 'finishTime', '06/23/2009 02:05:00 PM');
my $etime = timelocal('00', '05', '14', '23', '05', '109');
is($pendata::PENDATA{'timestamp'}, $etime, 'book set $PENDATA{\'timestamp\'} correctly - PM, no penid');

pendata::book(undef, undef, 'finishTime', '06/25/2009 02:15:09 PM', 'penSerial', 'ABC_DEF');
my $etime = timelocal('09', '15', '14', '25', '05', '109');
is($pendata::PENDATA{'timestamp'}, $etime, 'book set $PENDATA{\'timestamp\'} correctly - PM');
is($pendata::PENDATA{'penid'}, 'abc', 'book set $PENDATA{\'penid\'} correctly - Uppercase, underscores');

pendata::book(undef, undef, 'finishTime', '06/25/2009 02:15:09', 'penSerial', 'DEF');
my $etime = timelocal('09', '15', '02', '25', '05', '109');
is($pendata::PENDATA{'timestamp'}, $etime, 'book set $PENDATA{\'timestamp\'} correctly - AM');
is($pendata::PENDATA{'penid'}, 'def', 'book set $PENDATA{\'penid\'} correctly - Uppercase, no underscores');

pendata::book(undef, undef, 'finishTime', '06/25/2009 14:15:09 PM');
my $etime = timelocal('09', '15', '14', '25', '05', '109');
is($pendata::PENDATA{'timestamp'}, $etime, 'book set $PENDATA{\'timestamp\'} correctly - PM w/ > 12 hour');

__DATA__
<ibexml>
  <book finishTime="06/25/2009 14:15:09 PM" penSerial="ABC_123">
    <ibex_page_order order="1">
    </ibex_page_order>
    <page address="1">
      <area name="checked_area" checked="true">
      </area>
    </page>
    <page address="2">
      <area name="unchecked_area" checked="false">
      </area>
    </page>
    <page address="3">
      <area name="wtf_area" checked="wtf">
      </area>
    </page>
  </book>
</ibexml>