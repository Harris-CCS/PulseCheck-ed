# Automated tests for IBEX::Escape
#
# R. Rarey 08/20/2009

use strict;
use Test::More 'no_plan';

use_ok('IBEX::Escape');
use_ok('XML::Simple');

my (%chart_encode, %html_encode, %js_encode, %js_html_encode, %xml_encode);
foreach(@{IBEX::Escape::CHART_ESCAPE()}) {
  $chart_encode{$_->[0]} = $_->[1];
}
foreach(@{IBEX::Escape::HTML_ESCAPE()}) {
  $html_encode{$_->[0]} = $_->[1];
}
foreach(@{IBEX::Escape::JS_ESCAPE()}) {
  $js_encode{$_->[0]} = $_->[1];
}
foreach(@{IBEX::Escape::JS_HTML_ESCAPE()}) {
  $js_html_encode{$_->[0]} = $_->[1];
}
foreach(@{IBEX::Escape::XML_ESCAPE()}) {
  $xml_encode{$_->[0]} = $_->[1];
}

# Test stripping of invalid characters
my %exceptions = ("\t", 1, "\n", 1, "\r", 1);

foreach(0 .. IBEX::Escape::MAX_CHAR_CODE()) {
  my $c = chr($_);
  my $strip = IBEX::Escape::strip_invalid_characters($c);
  if (IBEX::Escape::_not_valid_encoding($_) || $_ == 127) {
    is($strip, '', "Character $_ ($c) was stripped");
  } else {
    is($strip, $c, "Allowable control/extended-ASCII character $_ ($c) was not stripped");
  }
}

# Test XML::Simple and decimal/hex entity handling in IBEX::Escape::xml_escape
my $xml_string = '<?xml version = "1.0" encoding="ISO-8859-1"?><data>%s</data>';
our $failures;
foreach my $c (0..65535) {
  my $decimal_string = '&#' . $c . ';';
  my $hex_string = sprintf('&#x%02X;', $c);

  my $escaped_decimal = IBEX::Escape::xml_escape($decimal_string);
  my $escaped_hexadecimal = IBEX::Escape::xml_escape($hex_string);

  my $expected_escaped_decimal = $decimal_string;
     $expected_escaped_decimal =~ s/^&/&amp;/;
  my $expected_escaped_hexadecimal = $hex_string;
     $expected_escaped_hexadecimal =~ s/^&/&amp;/;

  my $decimal_xml = sprintf($xml_string, $decimal_string);
  my $decimal_xml_escaped = sprintf($xml_string, $escaped_decimal);
  my $hex_xml = sprintf($xml_string, $hex_string);
  my $hex_xml_escaped = sprintf($xml_string, $escaped_hexadecimal);

  my $no_encoding_xml = sprintf($xml_string, IBEX::Escape::xml_escape(chr($c)));
  check_xml($no_encoding_xml, '', '');

  if (IBEX::Escape::_not_valid_encoding($c)) {
    is($escaped_decimal, $expected_escaped_decimal, "Invalid ISO-8859-1 decimal entity $decimal_string was escaped");
    is($escaped_hexadecimal, $expected_escaped_hexadecimal, "Invalid ISO-8859-1 hexadecimal entity $hex_string was escaped");
    check_xml($decimal_xml_escaped, $decimal_string, 'decimal');
    check_xml($hex_xml_escaped, $hex_string, 'hexadecimal');
  } else {
    is($escaped_decimal, $decimal_string, "Valid ISO-8859-1 decimal entity $decimal_string was not escaped");
    is($escaped_hexadecimal, $hex_string, "Valid ISO-8859-1 hexadecimal entity $hex_string was not escaped");
    check_xml($decimal_xml, chr($c), 'decimal');
    check_xml($hex_xml, chr($c), 'hexadecimal');
  }

  if ($failures > 5) {
    diag("These tests are failing repeatedly. Stopping tests now.");
    last;
  }
}

# Test stripping of escapes from print strings
my $str = chr(27) . '(s1B';
is(IBEX::Escape::strip_invalid_characters($str, 1), $str, 'Bold markup was not changed when printing');
is(IBEX::Escape::strip_invalid_characters($str), '', 'Bold markup was removed when not printing');

my $str2 = chr(27) . '(s0B';
is(IBEX::Escape::strip_invalid_characters($str2, 1), $str2, 'Normal markup was not changed when printing');
is(IBEX::Escape::strip_invalid_characters($str2), '', 'Normal markup was removed when not printing');

my $str3 = $str . 'Stuff' . chr(27) . $str2;
my $expected_printing = $str . 'Stuff' . $str2;
my $expected_other = 'Stuff';
is(IBEX::Escape::strip_invalid_characters($str3, 1), $expected_printing, 'Expected string when printing');
is(IBEX::Escape::strip_invalid_characters($str3), $expected_other, 'Expected string when not printing');

foreach my $a (0 .. IBEX::Escape::MAX_CHAR_CODE()) {
  my $c = chr($a);
  foreach my $no_strip_flag (0, 1) {
    my $escaped = IBEX::Escape::xml_escape($c, $no_strip_flag);
    if (IBEX::Escape::_not_valid_encoding($a) || $c =~ /[\x00-\x08\x0B-\x0C\x0E-\x1A\x1C-\x1F\x7F]/) {
      is($escaped, '', 'Invalid character ' . $a . ' was stripped');
      next;
    }

    my $unescaped = IBEX::Escape::xml_unescape($escaped, $no_strip_flag);

    is($unescaped, $c, 'XML-unescaped ' . $escaped . ' (' . $a . ') is the same as input ' . $c);
  }
}

# A bunch of random tests...  Put together a random combination of characters
# to make a string of a random length, then go through each escape type, escape it,
# make sure all expected characters were escaped, unescape the result, and make
# sure it matches the original string.
foreach(1..100) {
  my $test_string;
  my $len = int(rand(500)) + 1;
  while (length($test_string) < $len) {
    my $num = int(rand(IBEX::Escape::MAX_CHAR_CODE()));
    my $c = chr($num);
    next if $c =~ /[\x00-\x08\x0B-\x0C\x0E-\x1A\x1C-\x1F\x7F]/;
    next if IBEX::Escape::_not_valid_encoding($num);
    $test_string .= $c unless ($c =~ /[nr]/ && substr($test_string, -1) eq '\\');
  }

  foreach(IBEX::Escape::URL(), IBEX::Escape::HTML(), IBEX::Escape::CHART(), IBEX::Escape::JS(), IBEX::Escape::JS_HTML(), IBEX::Escape::XML()) {
    my $encode_list = {};
    my $method;
    if ($_ eq IBEX::Escape::JS()) {
      $encode_list = \%js_encode;
      $method = 'js';
    } elsif ($_ eq IBEX::Escape::JS_HTML()) {
      $encode_list = \%js_html_encode;
      $method = 'js_html';
    } elsif ($_ eq IBEX::Escape::CHART()) {
      $encode_list = \%chart_encode;
      $method = 'chart';
    } elsif ($_ eq IBEX::Escape::URL()) {
      $encode_list = \%IBEX::Escape::URL_ESCAPE_MAP;
      $method = 'url';
    } elsif ($_ eq IBEX::Escape::XML()) {
      $encode_list = \%IBEX::Escape::XML_ESCAPE_MAP;
      $method = 'xml';
    } else {
      $encode_list = \%html_encode;
      $method = 'html';
    }

    my $escape_method = \&{"IBEX::Escape::$method" . '_escape'};
    my $unescape_method = \&{"IBEX::Escape::$method" . '_unescape'};

    if ($_ eq IBEX::Escape::XML()) {
      $test_string = IBEX::Escape::strip_invalid_characters($test_string);
    }
    if (($_ eq IBEX::Escape::XML() || $_ eq IBEX::Escape::URL()) &&
        (!keys(%{$encode_list}))) {
      my $build_map = $escape_method->('A');
    }

    my @key_list = keys(%{$encode_list});
    my $escape_list = '(' . join('|', map { quotemeta } @key_list) . ')';
    my $unescape_list = '(' . join('|', map { quotemeta $encode_list->{$_} } @key_list) . ')';

    my @escaped_characters_in_string = ($test_string =~ /$escape_list/g);
    my $escape_result = $escape_method->($test_string);

    my @unescaped_characters_in_string = ($escape_result =~ /$unescape_list/g);
    my $unescape_result = $unescape_method->($escape_result);

    is($unescape_result, $test_string, 'Original from unescaping known ' . $_ . '-escaped string');

    unless(ok(@escaped_characters_in_string == @unescaped_characters_in_string, $_ . '-escaped and unescaped lists are the same size')) {
      diag("Escaped: " . join(',', @escaped_characters_in_string));
      diag("Unescaped: " . join(',', @unescaped_characters_in_string));
    }
  }
}

# Test html_partial_escape
my @tests = (
  [ '<b>',                 '<b>' ],
  [ '</b>',                '</b>'],
  [ '< /b>',               '&lt; /b&gt;' ],
  [ '<br >',               '<br >'  ],
  [ '<br />',              '<br />' ],
  [ '<br>',                '<br>'   ],
  [ '<br / >',             '&lt;br / &gt;' ],
  [ '<BR>',                '<BR>' ],
  [ 'A"B',                 'A&quot;B'],
  [ 'A<B',                 'A&lt;B'  ],
  [ 'A&B',                 'A&amp;B' ],
  [ '<i>Test</i>',         '<i>Test</i>' ],
  [ '< i>Test</II>',       '&lt; i&gt;Test&lt;/II&gt;'],
  [ '<I>Test< /i>',        '<I>Test&lt; /i&gt;' ],
  [ '< b >Test< / b >',    '&lt; b &gt;Test&lt; / b &gt;' ],
  [ '<font>WTF</font>',    '<font>WTF</font>' ],
  [ '<b>This is fine</b>', '<b>This is fine</b>' ],
  [ '<b >This is not</b>', '&lt;b &gt;This is not</b>' ],
  [
    '< b >This is not</b/>',
    '&lt; b &gt;This is not&lt;/b/&gt;',
  ], [
    '<font size="100" color="purple">',
    '<font size="100" color="purple">'
  ], [
    '<font size="100" color="purple"><b>',
    '<font size="100" color="purple"><b>'
  ], [
    '<font size="100" color="purple"><b>Test</b>',
    '<font size="100" color="purple"><b>Test</b>'
  ], [
    '<font size="100" color="purple"><b>Test</b></font>',
    '<font size="100" color="purple"><b>Test</b></font>'
  ], [
    '<span style="border:1px"><b><I>Test</b></i></span>',
    '&lt;span style=&quot;border:1px&quot;&gt;<b><I>Test</b></i>&lt;/span&gt;'
  ], [
    '<b>This is a <goofy> one&WTF',
    '<b>This is a &lt;goofy&gt; one&amp;WTF'
  ], [
    '<b>This is a <goofy> \'one&WTF\'',
    '<b>This is a &lt;goofy&gt; &#39;one&amp;WTF&#39;'
  ], [
    '<b>This is a <goofy></goofy></b> \'one&WTF\'',
    '<b>This is a &lt;goofy&gt;&lt;/goofy&gt;</b> &#39;one&amp;WTF&#39;'
  ],
);

foreach(@tests) {
  is(IBEX::Escape::html_partial_escape($_->[0]), $_->[1], 'html_partial_escape preserved approved tags');
}

sub check_xml {
  my ($input_xml, $expected_value, $type) = @_;

  my $new_xml;
  eval {
    $new_xml = XMLin($input_xml);
  };
  unless(ok(!$@, "XML::Simple did not fail after encoding invalid $type entity")) {
    $failures++;
  } else {
    if ($expected_value =~ /\S/ && $expected_value ne chr(160)) {
      is($new_xml, $expected_value, "Value retrieved from XML matches expected");
    }
  }
}