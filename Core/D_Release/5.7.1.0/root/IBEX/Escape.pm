use strict;

# Package: IBEX::Escape
#
# Purpose: Provides a number of methods for escaping data to avoid special
#          character problems in the chart, a web page, JavaScript, XML, or a
#          URL.  Unescape methods are provided as well when appropriate.
#
# Methods: chart_escape
#          chart_unescape
#          html_escape
#          html_partial_escape
#          html_unescape
#          js_escape
#          js_html_escape
#          js_html_unescape
#          js_unescape
#          strip_invalid_characters
#          url_escape
#          url_unescape
#          xml_escape
#          xml_unescape
#          _not_valid_encoding
#          _perform_replacements
#
# Tests: IBEX_Escape.t
package IBEX::Escape;

use Memoize;
memoize('_perform_replacements');

# Lists of lists because order of replacements performed may be important,
# and we can easily reverse the ordering for unescaping.

# Escapes performed for data written to the chart
use constant CHART_ESCAPE => [
  [ '<',  '<LT>'    ],
  [ '&',  '<AMP>'   ],
  [ '|',  '<PIPE>'  ],
  [ '^',  '<CARET>' ],
  [ "\n", '<LF>'    ],
];

# Escapes performed on data to be displayed on the screen as HTML
use constant HTML_ESCAPE => [
  [ '&', '&amp;'  ],
  [ '"', '&quot;' ],
  [ '>', '&gt;'   ],
  [ '<', '&lt;'   ],
  [ "'", '&#39;'  ],
  [ '`', '&#96;'  ],
];

# Escapes performed on data to be used in JavaScript
use constant JS_ESCAPE => [
  [ "\\", "\\\\" ],
  [ "'",  "\\'"  ],
  [ '"',  '\\"'   ],
  [ "\n", "\\n"  ],
  [ "\r", "\\r"  ],
];

# Escapes performed on data to be used in a JavaScript function
# call that is within a double-quoted HTML attribute value
# (eg, onclick="foo('A parameter that should be escaped')"
use constant JS_HTML_ESCAPE => [
  @{JS_ESCAPE()},
  [ '\"', '&quot;' ],
];

# Escapes performed on data to be used in XML
use constant XML_ESCAPE => [
  [ '<', '&lt;'   ],
  [ '>', '&gt;'   ],
  [ "'", '&apos;' ],
  [ '"', '&quot;' ],
];

use constant {

  # Escape type constants
  CHART   => 'chart',
  HTML    => 'html',
  JS      => 'js',
  JS_HTML => 'js_html',
  URL     => 'url',
  XML     => 'xml',

  # Expression to match hex characters
  HEX_MATCH => qr/[A-F0-9]{2}/,

  # Character sequences that will be HTML escaped
  HTML_SEQUENCES => join('|', map { quotemeta($_->[0]) } @{HTML_ESCAPE()}),

  # Expression to match strings that will possibly need to be XML-escaped
  XML_ESCAPE_MATCH => qr/[^-=:\w.(),\/ ]/,

  # Note that the following two character classes are negated!

  # String defining a class of characters that have to be escaped in URLs
  URL_ESCAPE_CHARACTERS => '[^-a-zA-Z0-9_.]',

  # String defining a class of characters that have to be escaped in XML
  XML_ESCAPE_CHARACTERS => '[^-a-zA-Z0-9_. `~!@#$%^*()+={}|[\]\\;:,/?<>\'"&]',

  # Maximum character code (decimal) handled by XML and URL encoding/decoding
  MAX_CHAR_CODE => 255,
};

# Expression to match strings that will need to be HTML-escaped
use constant HTML_ESCAPE_MATCH => qr/(?:${\HTML_SEQUENCES()})/;

# URL and XML escape map caches, XML-exclusive lists, and the built
# exclusive list flag
our (%URL_ESCAPE_MAP, %XML_ESCAPE_MAP, @EXCLUSIVE_XML, @INVALID_ENCODING_LIST,
     $INVALID_STRIP_RE, $INVALID_PRINTING_STRIP_RE) = ();

# Method:  chart_escape
#
# Purpose: Perform a chart escape on a provided value
#
# Params:  0: Scalar to perform escape on
#
# Returns: The escaped value.
sub chart_escape {
  return _perform_replacements(shift, CHART_ESCAPE);
}

# Method:  chart_unescape
#
# Purpose: Unescape a value that was previously chart-escaped.
#
# Params:  0: Scalar to perform unescape on
#
# Returns: The unescaped value.
sub chart_unescape {
  return _perform_replacements(shift, CHART_ESCAPE, 1);
}

# Method:  html_escape
#
# Purpose: Perform an HTML escape on a provided value
#
# Params:  0: Scalar to perform escape on
#
# Returns: The escaped value.
sub html_escape {
  my $val = shift;
  return $val =~ HTML_ESCAPE_MATCH ? _restore_html_entities(_perform_replacements($val, HTML_ESCAPE)) : $val;
}

# Method:  html_partial_escape
#
# Purpose: Perform an HTML escape on a provided value, but leave certain
#          "supported" HTML tags untouched.
#
# Params:  0: Scalar to perform escape on
#
# Returns: The escaped value.
sub html_partial_escape {
  my $str = _perform_replacements(shift, HTML_ESCAPE);

  # Take care of start/end <b> and <i> tags, as well as the various forms of <br>
  $str =~ s/&lt;(\/?b|br\s*\/?|\/?i)&gt;/<$1>/gi;

  # Now take care of font tags
  # Font tags should have attributes, and we'll need to unescape those
  if ($str =~ /&lt;font(.*?)&gt;/i) {
    my $attribs = $1;
    my $good_attribs = html_unescape($attribs);
    $str =~ s/&lt;font\Q$attribs&gt;/<font$good_attribs>/;
    $str =~ s/&lt;\/font&gt;/<\/font>/gi;
  }

  return $str;
}

# Method:  html_unescape
#
# Purpose: Unescape a value that was previously HTML-escaped.
#
# Params:  0: Scalar to perform unescape on
#
# Returns: The unescaped value.
sub html_unescape {
  return _perform_replacements(shift, HTML_ESCAPE, 1);
}

# Method:  js_escape
#
# Purpose: Perform a JS escape on a provided value
#
# Params:  0: Scalar to perform escape on
#
# Returns: The escaped value.
sub js_escape {
  return _perform_replacements(shift, JS_ESCAPE);
}

# Method:  js_escape
#
# Purpose: Perform a JS HTML escape on a provided value
#
# Params:  0: Scalar to perform escape on
#
# Returns: The escaped value.
sub js_html_escape {
  return _perform_replacements(shift, JS_HTML_ESCAPE);
}

# Method:  js_html_unescape
#
# Purpose: Unescape a value that was previously JS HTML-escaped.
#
# Params:  0: Scalar to perform unescape on
#
# Returns: The unescaped value.
sub js_html_unescape {
  return _perform_replacements(shift, JS_HTML_ESCAPE, 1);
}

# Method:  js_unescape
#
# Purpose: Unescape a value that was previously JS-escaped.
#
# Params:  0: Scalar to perform unescape on
#
# Returns: The unescaped value.
sub js_unescape {
  return _perform_replacements(shift, JS_ESCAPE, 1);
}

# Method:  strip_invalid_characters
#
# Purpose: Control characters and extended-ASCII characters are completely
#          stripped from output when escaping if desired.  This routine
#          handles the removal of those characters.
#
# Params:  0: Scalar to strip characters from
#          1: Printing flag.  Used to specify that this stripping is being
#             performed for printing output, so bold/normal markup is not
#             removed.
#
# Returns: Value with control and extended-ASCII characters removed.
sub strip_invalid_characters {
  my ($value, $printing) = @_;

  # Strip invalid control character(s) not handled by _not_valid_encoding
  $value =~ tr/\x7F//d;

  # When printing, strip any escapes that are not part of bold/normal markup,
  # leaving bold/normal markup intact.
  if ($printing) {
    $value =~ s/\x1B(?!\(s[01]B)//g;

  # For all other calls, strip the markup and the escape character.
  } else {
    $value =~ s/\x1B(?:\(s[01]B)?//g;
  }

  unless(@INVALID_ENCODING_LIST) {
    foreach(0 .. MAX_CHAR_CODE) {
      if (_not_valid_encoding($_)) {
        push(@INVALID_ENCODING_LIST, sprintf('%02X', $_));
      }
    }
  }

  if ($printing) {
    unless ($INVALID_PRINTING_STRIP_RE) {
      my $characters = join('|', map { "\\x$_" } grep { $_ ne '1B' } @INVALID_ENCODING_LIST);
      $INVALID_PRINTING_STRIP_RE = qr/$characters/;
    }
    $value =~ s/$INVALID_PRINTING_STRIP_RE//g;    
  } 
  else {
    unless ($INVALID_STRIP_RE) {
      my $characters = join('|', map { "\\x$_" } @INVALID_ENCODING_LIST);
      $INVALID_STRIP_RE = qr/$characters/;
    }
    $value =~ s/$INVALID_STRIP_RE//g;
  }


  return $value;
}

# Method:  url_escape
#
# Purpose: Perform a URL escape on a provided value
#
# Params:  0: Scalar to perform escape on
#
# Returns: The escaped value.
sub url_escape {
  my $value = shift;

  # Build a char->hex map for URL escapes if one isn't already available
  unless (exists($URL_ESCAPE_MAP{ chr(1) })) {
    for (0 .. MAX_CHAR_CODE) {
      my $c = chr($_);
      next unless $c =~ /${\URL_ESCAPE_CHARACTERS}/;
      $URL_ESCAPE_MAP{$c} = sprintf('%%%02X', $_);
    }
  }

  # do the translation (RFC 2396 ^uric)
  $value =~ s/(${\URL_ESCAPE_CHARACTERS})/$URL_ESCAPE_MAP{$1}/eg;

  return $value;
}

# Method:  url_unescape
#
# Purpose: Unescape a value that was previously URL-escaped.
#
# Params:  0: Scalar to perform unescape on
#
# Returns: The unescaped value.
sub url_unescape {
  my $value = shift;

  $value =~ s/%(${\HEX_MATCH})/pack("C",hex($1))/egi;

  return $value;
}

# Method:  xml_escape
#
# Purpose: Perform an XML escape on a provided value
#
# Params:  0: Scalar to perform escape on
#          1: Flag telling this routine not to encode some special characters
#
# Returns: The escaped value.
sub xml_escape {
  my ($value, $no_encode) = @_;

  if(length($value) && $value =~ XML_ESCAPE_MATCH) {

    $value = strip_invalid_characters($value);

    # Replace '&' with '&amp;' unless the '&' appears to be the start of an
    # entity that has already been encoded.
    $value =~ s/&                 # Start with finding ampersands
      (?!                         # Using negative lookahead
        (                         # Group the alternation
          \#\d+ |                 # This could be a decimal numeric entity
          \#x${\HEX_MATCH} |      # Or a hex numeric entity (which is a # followed by
                                  #   an 'x' and 2 [A-F0-9]s)
          (amp|lt|gt|apos|quot)   # Or one of the 5 standard XML entities
                                  #   amp  => &
                                  #   lt   => <
                                  #   gt   => >
                                  #   apos => '
                                  #   quot => "
        )                         # End grouping of alternation
        ;                         # Entities always end with a ';'
      )                           # End negative lookahead
      /&amp;/gix;    # Complete the replacement with '&amp';
                     #   Do it globally, case-insensitive, and put in the 'x' so
                     #   that these great comments and whitespace can be included!

    # Encode encoded hex/decimal entities that appear valid but are not part of
    # the current character encoding set
    while ($value =~ /&#(x?(${\HEX_MATCH}|\d+));/g) {
      my $match = $1;
      my $entity_value = $2;
      my $decimal_value = ($match =~ /^x/i) ? hex($entity_value) : int($entity_value);

      if (_not_valid_encoding($decimal_value)) {
        $value =~ s/&#$match;/&amp;#$match;/g;
      }
    }

    # Encode characters that are not yet encoded
    unless ($no_encode) {

      # Build a char->hex map for XML escapes if one isn't already available
      unless (exists($XML_ESCAPE_MAP{ chr(1) })) {
        for (0 .. MAX_CHAR_CODE) {
          my $c = chr($_);
          next unless $c =~ /${\XML_ESCAPE_CHARACTERS}/;
          $XML_ESCAPE_MAP{$c} = sprintf('&#x%02X;', $_);
        }
      }

      $value =~ s/(${\XML_ESCAPE_CHARACTERS})/$XML_ESCAPE_MAP{$1}/eg;
    }
  }

  return _perform_replacements($value, XML_ESCAPE);
}

# Method:  xml_unescape
#
# Purpose: Unescape a value that was previously XML-escaped.
#
# Params:  0: Scalar to perform unescape on
#
# Returns: The unescaped value.
sub xml_unescape {
  my $value = shift;

  $value = _perform_replacements($value, XML_ESCAPE, 1);
  $value =~ s/(&\#x(${\HEX_MATCH});)/chr(hex($2))/egi;
  $value =~ s/&amp;/&/gi;

  return $value;
}

# Method:  _restore_html_entities
#
# Purpose: If a string being escaped contains an html entity (like "&#956;", the symbol for "micro"), then html_escape will replace this
#          with "&amp;#956;" breaking the display of the string.  This routine, to be applied after _perform_replacements in html_escape,
#          searches for patterns like "&amp;#nnn;" and replaces the initial "&amp;" with a literal "&", restoring the entity.
#
# Params:  0: The string in which to restore entities
#
# Returns: The string with html entities restored.
sub _restore_html_entities {
  my $value = shift;

  $value =~ s/&amp;(#\d+;)/&$1/g;

  return $value;
}

# Method:  _not_valid_encoding
#
# Purpose: Return true if a decimal value corresponding to a character is not
#          part of the encoding character set currently used for our XML
#          output.  At the time of writing, this was ISO-8859-1.
#
# Params:  0: Character decimal value
#
# Returns: True/false
sub _not_valid_encoding {
  my $value = shift;

  return (
          ($value < 9) ||
          ($value > 10 && $value < 13) ||
          ($value > 13 && $value < 32) ||
          ($value > 127 && $value < 160) ||
          ($value > MAX_CHAR_CODE)
         );
}

# Method:  _perform_replacements
#
# Purpose: Handle the string replacements necessary for escape and unescape
#          routines.
#
# Params:  0: Scalar to perform unescape on
#          1: Reference to the list of lists of string replacements to perform
#          2: Flag to perform unescape instead of escape.  Default is escape.
#
# Returns: The escaped or unescaped value.
sub _perform_replacements {
  my ($value, $replacements, $unescape) = @_;

  if ($unescape) {
    foreach (reverse(@{$replacements})) {
      my ($replace, $find) = @{$_};
      $value =~ s/\Q$find/$replace/g;
    }
  } else {
    foreach (@{$replacements}) {
      my ($find, $replace) = @{$_};
      $value =~ s/\Q$find/$replace/g;
    }
  }

  return $value;
}

1;
