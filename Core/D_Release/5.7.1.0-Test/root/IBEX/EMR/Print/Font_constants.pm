## Package: IBEX::EMR::Print::Font_constants
##
## Purpose: Sets up font constants needed for printing
##
## Methods: escape_ps
##          set_postscript_fonts
##
## Tests:
package IBEX::EMR::Print::Font_constants;
use strict;
use IBEX::PostScript;

use constant {
  PS_NORM_FONTSIZE  => '10',
  PS_SMALL_FONTSIZE => '6',
  PS_LINE_LENGTH    => '178',
  PS_ITALIC_MARKUP  => '~I',
  PS_SMALL_MARKUP   => '~S',
  PS_NORM_MARKUP    => '~N',
  PS_BOLD_MARKUP    => '~B',
  PCL_LINE_LENGTH   => '78',

  ESC => chr( 27 ),
  FF  => chr( 12 ),
             };

use constant {
               BOLD => ESC() . '(s1B',
               NORM => ESC() . '(s0B',
             };

our (
      $PS_ITALIC_RE,  $PS_SMALL_RE,  $PS_NORM_RE,
      $PS_BOLD_RE,    $PS_FONT_BOLD, $PS_FONT_ITALIC,
      $PS_FONT_SMALL, $PS_FONT
    ) = ();

## Method: escape_ps
##
## Purpose: Escapes font tags to properly work with postscript
##
## Parameters: the string you want escaped
##
## Returns: The passed-in string, escaped
sub escape_ps {
  my $x = IBEX::PostScript::escape( $_[0] );

  #inline bolding
  $x =~ s/$PS_BOLD_RE/\) show\n $PS_FONT_BOLD \(/g;
  $x =~ s/$PS_NORM_RE/\) show\n $PS_FONT \(/g;

  #inline smaller font changes
  $x =~ s/$PS_SMALL_RE/\) show\n $PS_FONT_SMALL \(/g;

  #inline italic
  $x =~ s/$PS_ITALIC_RE/\) show\n $PS_FONT_ITALIC \(/g;
  return $x;
}

## Method: set_postscript_fonts
##
## Purpose: Set the packages font variables and create an IBEX::POSTSCRIPT
##            objet with the fonts set
##
## Parameters: none
##
## Returns: an IBEX::PostScript object with the fonts set
sub set_postscript_fonts {
  $PS_ITALIC_RE = qr/${\PS_ITALIC_MARKUP()}/;
  $PS_SMALL_RE  = qr/${\PS_SMALL_MARKUP()}/;
  $PS_NORM_RE   = qr/${\PS_NORM_MARKUP()}/;
  $PS_BOLD_RE   = qr/${\PS_BOLD_MARKUP()}/;

  #set global postscript font variables
  my $fo = IBEX::PostScript->new();
  $PS_FONT        = $fo->ps_font( PS_NORM_FONTSIZE() );
  $PS_FONT_BOLD   = $fo->ps_font_bold( PS_NORM_FONTSIZE );
  $PS_FONT_ITALIC = $fo->ps_font_italic( PS_NORM_FONTSIZE );
  $PS_FONT_SMALL  = $fo->ps_font( PS_SMALL_FONTSIZE );
  return $fo;
}

1;
