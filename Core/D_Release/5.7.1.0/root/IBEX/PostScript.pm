use strict;

## Package: IBEX::PostScript
##
## Purpose: Utility package for printing postscript font switching strings
##          also provides the postscript preamble that should be at the top of
##          all postscript output.
##
## Methods: new
##          escape
##          ps_font
##          ps_font_bold
##          ps_font_bold_italic
##          ps_font_italic
##          ps_start
##          _get_server_font
##          _ps_font
##
## Tests: IBEX_PostScript.t

package IBEX::PostScript;

# PostScript constants
use constant {
  PS_BASE_FONT          => 'Arial',
  PS_HEADER             => '%!PS-Adobe-3.0',
  PS_BOLD_SUFFIX        => '-Bold',
  PS_BOLD_ITALIC_SUFFIX => '-BoldItalic',
  PS_ITALIC_SUFFIX      => '-Italic',
  PS_ISO_SUFFIX         => '-ISO',
  PS_DEFAULT_FONT_SIZE  => 10,
  PS_FONT_SWITCH        => "/%s findfont %i scalefont setfont\n",
};

# Standard font information
our %standard_fonts = (
  'times' => {
     'face'             => 'Times-Roman',
     'face_bold'        => 'Times-Bold',
     'face_italic'      => 'Times-Italic',
     'face_bold_italic' => 'Times-BoldItalic',
   },
  'helvetica' => {
     'face'             => 'Helvetica',
     'face_bold'        => 'Helvetica-Bold',
     'face_italic'      => 'Helvetica-Oblique',
     'face_bold_italic' => 'Helvetica-BoldOblique',
   },
  'courier' => {
     'face'             => 'Courier',
     'face_bold'        => 'Courier-Bold',
     'face_italic'      => 'Courier-Oblique',
     'face_bold_italic' => 'Courier-BoldOblique'
   },
);
our $current_font = '';

## Method: new
##
## Purpose: Create a new IBEX::PostScript object
##
## Parameters: 0 - Optional font face. Must match a valid PS font face
##             1 - Optional flag to suppress latin1 encoding. VSI fax only
##                 supports postscript level 1, need at least level 2 for
##                 this to work.
##
## Returns: An IBEX::PostScript object
sub new {
    my( $class, $font_face, $suppress_encoding ) = @_;
    my $self = bless( {}, $class );
    $self->{'face'} = $font_face ||
      $current_font ||
      _get_server_font() ||
      PS_BASE_FONT;

    my $font_hash;
    if ( $self->{'face'} eq 'Times' ||
         $self->{'face'} eq 'Times-Roman' ) {
        $font_hash = $standard_fonts{'times'};
    }
    elsif ( $self->{'face'} eq 'Helvetica' ) {
        $font_hash = $standard_fonts{'helvetica'};
    }
    elsif ( $self->{'face'} eq 'Courier' ) {
        $font_hash = $standard_fonts{'courier'};
    }
    else {
        my $f = $self->{'face'};
        $self->{'non_standard_font'} = 1;
        $font_hash = {
                       face             => $f,
                       face_bold        => $f . PS_BOLD_SUFFIX,
                       face_italic      => $f . PS_ITALIC_SUFFIX,
                       face_bold_italic => $f . PS_BOLD_ITALIC_SUFFIX
                     };
    }

    my $iso = PS_ISO_SUFFIX;

    if ($suppress_encoding) {
        $self->{'suppress_encoding'} = 1;
        $iso = '';
    }

    map { $self->{ $_ . '_iso' } = $font_hash->{$_} . $iso; } map {
        $self->{$_} = $font_hash->{$_};
        $_;
    } ( 'face', 'face_bold', 'face_italic', 'face_bold_italic' );

    return $self;
}

## Method: escape
##
## Purpose: PS-escape an input string
##
## Parameters: 0 - Class or string
##             1 - String, if class used as parameter
##
## Returns: The escaped string
sub escape {
    if ( ref( $_[0] ) ) { shift; }

    my $input = shift;
    $input =~ s/\\/\\\\/g;
    $input =~ s/\(/\\\(/g;
    $input =~ s/\)/\\\)/g;

    return $input;
}

## Method: ps_font
##
## Purpose: Generate a postscript font-switching statement line of the
##          specified size
##
## Parameters: 0 - PS face code
##             1 - Optional size - PS_DEFAULT_FONT_SIZE is used if not provided
##
## Returns: The postscript font-switching statement
sub ps_font {
    my $self = shift;

    return $self->_ps_font( 'face_iso', @_ );
}

## Method: ps_font_bold
##
## Purpose: Generate a postscript bold font-switching statement line of the
##          specified size
##
## Parameters: 0 - PS face code
##             1 - Optional size - PS_DEFAULT_FONT_SIZE is used if not provided
##
## Returns: The postscript bold font-switching statement
sub ps_font_bold {
    my $self = shift;

    return $self->_ps_font( 'face_bold_iso', @_ );
}

## Method: ps_font_bold_italic
##
## Purpose: Generate a postscript bold italic font-switching statement line of
##          the specified size
##
## Parameters: 0 - PS face code
##             1 - Optional size - PS_DEFAULT_FONT_SIZE is used if not provided
##
## Returns: The postscript bold italic font-switching statement
sub ps_font_bold_italic {
    my $self = shift;

    return $self->_ps_font( 'face_bold_italic_iso', @_ );
}

## Method: ps_font_italic
##
## Purpose: Generate a postscript italic font-switching statement line of
##          the specified size
##
## Parameters: 0 - PS face code
##             1 - Optional size - PS_DEFAULT_FONT_SIZE is used if not provided
##
## Returns: The postscript italic font-switching statement
sub ps_font_italic {
    my $self = shift;

    return $self->_ps_font( 'face_italic_iso', @_ );
}

sub ps_underline {
  my $self = shift;
  return 'ulshow';
}

## Method: ps_start
##
## Purpose: Generate the start of all postscript output
##
## Parameters: None
##
## Returns: String containing the universal start of all postscript output
sub ps_start {
    my $self = shift;
    if ( $self->{'suppress_encoding'} ) {
        return PS_HEADER . "\n";
    }
    else {
        my $iso    = 'ISOLatin1Encoding /%s' . PS_ISO_SUFFIX . " /%s NE\n";
        my $header = PS_HEADER . "
    /NE { %def
       findfont begin
          currentdict dup length dict begin
             { %forall
                1 index/FID ne {def} {pop pop} ifelse
             } forall
             /FontName exch def
             /Encoding exch def
             currentdict dup
          end
       end
       /FontName get exch definefont pop
    } bind def
    /ulshow { dup show stringwidth pop neg
       gsave 0 currentfont dup
          /FontInfo get /UnderlineThickness get exch
          /FontMatrix get dtransform setlinewidth 0 currentfont dup
          /FontInfo get /UnderlinePosition get exch
          /FontMatrix get dtransform rmoveto rlineto stroke
       grestore
    } def
";
        foreach my $afont ( values(%standard_fonts) ) {
            foreach my $astyle ( values( %{$afont} ) ) {
                $header .= sprintf( $iso, $astyle, $astyle );
            }
        }
        if ( $self->{'non_standard_font'} ) {
            foreach my $astyle ( 'face', 'face_bold', 'face_italic', 'face_bold_italic' ) {
                $header .= sprintf( $iso, $self->{$astyle}, $self->{$astyle} );
            }
        }
        return $header;
    }
}

## Method: _get_server_font
##
## Purpose: Retrive default PS font
##
## Parameters: None
##
## Returns: The default PS font string
sub _get_server_font {
    require IBEX::DB;

    my $db   = IBEX::DB->create();
    my $font = $db->select_row('SELECT psfont FROM org WHERE site=1')->{'psfont'};    #this, of course needs to be a valid postscript font
    $db->close();
    $current_font = $font;

    return $font;
}

## Method: _ps_font
##
## Purpose: Generate PS font switching strings of varying types and sizes
##
## Parameters: 0 - PS face code
##             1 - Optional size - PS_DEFAULT_FONT_SIZE is used if not provided
##
## Returns: The font switching statement string
sub _ps_font {
    my $self = shift;
    my( $face_code, $size ) = @_;

    return sprintf( PS_FONT_SWITCH, $self->{$face_code}, ( $size or PS_DEFAULT_FONT_SIZE ) );
}

1;