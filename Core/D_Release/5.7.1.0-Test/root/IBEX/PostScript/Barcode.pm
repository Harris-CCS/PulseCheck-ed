use strict;

## Package: IBEX::PostScript::Barcode
##
## Purpose: Print barcodes
##
## Methods: b392ps
##          barcode39
##          code39
##
## Tests: IBEX_PostScript_Barcode.t
package IBEX::PostScript::Barcode;

## Method: b392ps
##
## Purpose: Create a PostScript representation of a barcode
##
## Parameters: 0 - Reference to a list of barcode values
##             1 - Reference to horizontal position scalar
##             2 - Vertical position scalar
##             3 - Some other scalar used for adding
##             4 - Some scalar used in output
##             5 - Flag to rotate barcode 90 degrees counter-clockwise
##
## Returns: Generated PostScript for barcode
sub b392ps {
  my ($bar, $rh, $v, $i, $ch, $r) = @_;

  my (%tl, $out);
  my $tall    = -25;
  my $talld   = abs($tall);
  my @rlineto = $r ? ($tall, 0) : (0, $tall);

  return unless $_[0];

  my $b = join "", @{$bar};

  for (0 .. 8) {
    my $type;
    my $t = $bar->[$_] eq 'w' ? 2 : 1;

    if ($_ == 0 || $_ == 2 || $_ == 4 || $_ == 6 || $_ == 8) {
      $out .= "\n0.0 setgray";
      $type = 'bar';
    } else {
      $out .= "\n1.0 setgray";
      $type = 'space';
    }
    $out .= "   %$_ $type   $t   $b   $ch\n";
    for (1 .. $t) {
      ${$rh} += $i;
      my @moveto = $r ? ($v, ${$rh}) : (${$rh}, $v);
      $out .= "$moveto[0] $moveto[1] moveto\n";
      $out .= "$rlineto[0] $rlineto[1] rlineto\n";
      $out .= "stroke\n";
    }
  }
  $out .= "1.0 setgray   %character gap\n";

  for (1 .. 3) {
    ${$rh} += $i;
    my @moveto = $r ? ($v, ${$rh}) : (${$rh}, $v);
    $out .= "$moveto[0] $moveto[1] moveto\n";
    $out .= "$rlineto[0] $rlineto[1] rlineto\n";
    $out .= "stroke\n";
  }

  return $out;
}

## Method: barcode39
##
## Purpose: Create a PostScript representation of a barcode
##
## Parameters: 0 - Horizontal position scalar
##             1 - Vertical position scalar
##             2 - Scalar to print as barcode
##             3 - Flag to rotate barcode 90 degrees counter-clockwise
##             4 - Flag to print barcode value beneath the barcode
##
## Returns: Generated PostScript for barcode
sub barcode39 {
  my ($h, $v, $s, $rotate, $print_value) = @_;

  #&barcode(horizontal position, vertical position, string to print as barcode, rotate barcode 90 degrees counter clockwise ,print barcode value underneath barcode or not);
  my %t39;
  if ($rotate) {
    ($v, $h) = ($h, $v);
  }
  my ($oh, $ov) = ($h, $v);
  my $lowerlimit = length $s > 15 ? 0.75 : 1;

  code39(\%t39);

  my $psbar =
    '% VALUE: ' . $s . "*\n"
    . "$h $v moveto\n"
    . $lowerlimit . ' setlinewidth'. "\n";
  
  foreach my $tin ( '*', split ( //, uc( $s ) ), '*' ) {
    $psbar .= &b392ps( $t39{ $tin }, \$h, $v, $lowerlimit, $tin, $rotate ) . "\n";
  }
  
  $psbar .= "0.0 setgray\n";
  if ($print_value) {
    require IBEX::PostScript;
    $psbar .= IBEX::PostScript->new()->ps_font(8);
    $psbar .= "$oh " . ($v - 35) . " moveto\n";
    $psbar .= "($s) show stroke\n";
  }
  $psbar .= "$h $v moveto\n";

  return $psbar;
}

## Method: code39
##
## Purpose: Set barcode values for various characters
##
## Parameters: 0 - Reference to a hash to populate with values, which are
##                 array references
##
## Returns: None. Modifies provided hash directly.
sub code39 {
  my ($rCode39) = @_;

  return unless $rCode39;

  $rCode39->{0}   = [ 'n', 'n', 'n', 'w', 'w', 'n', 'w', 'n', 'n' ];    #0
  $rCode39->{1}   = [ 'w', 'n', 'n', 'w', 'n', 'n', 'n', 'n', 'w' ];    #1
  $rCode39->{2}   = [ 'n', 'n', 'w', 'w', 'n', 'n', 'n', 'n', 'w' ];    #2
  $rCode39->{3}   = [ 'w', 'n', 'w', 'w', 'n', 'n', 'n', 'n', 'n' ];    #3
  $rCode39->{4}   = [ 'n', 'n', 'n', 'w', 'w', 'n', 'n', 'n', 'w' ];    #4
  $rCode39->{5}   = [ 'w', 'n', 'n', 'w', 'w', 'n', 'n', 'n', 'n' ];    #5
  $rCode39->{6}   = [ 'n', 'n', 'w', 'w', 'w', 'n', 'n', 'n', 'n' ];    #6
  $rCode39->{7}   = [ 'n', 'n', 'n', 'w', 'n', 'n', 'w', 'n', 'w' ];    #7
  $rCode39->{8}   = [ 'w', 'n', 'n', 'w', 'n', 'n', 'w', 'n', 'n' ];    #8
  $rCode39->{9}   = [ 'n', 'n', 'w', 'w', 'n', 'n', 'w', 'n', 'n' ];    #9
  $rCode39->{A}   = [ 'w', 'n', 'n', 'n', 'n', 'w', 'n', 'n', 'w' ];    #A
  $rCode39->{B}   = [ 'n', 'n', 'w', 'n', 'n', 'w', 'n', 'n', 'w' ];    #B
  $rCode39->{C}   = [ 'w', 'n', 'w', 'n', 'n', 'w', 'n', 'n', 'n' ];    #C
  $rCode39->{D}   = [ 'n', 'n', 'n', 'n', 'w', 'w', 'n', 'n', 'w' ];    #D
  $rCode39->{E}   = [ 'w', 'n', 'n', 'n', 'w', 'w', 'n', 'n', 'n' ];    #E
  $rCode39->{F}   = [ 'n', 'n', 'w', 'n', 'w', 'w', 'n', 'n', 'n' ];    #F
  $rCode39->{G}   = [ 'n', 'n', 'n', 'n', 'n', 'w', 'w', 'n', 'w' ];    #G
  $rCode39->{H}   = [ 'w', 'n', 'n', 'n', 'n', 'w', 'w', 'n', 'n' ];    #H
  $rCode39->{I}   = [ 'n', 'n', 'w', 'n', 'n', 'w', 'w', 'n', 'n' ];    #I
  $rCode39->{J}   = [ 'n', 'n', 'n', 'n', 'w', 'w', 'w', 'n', 'n' ];    #J
  $rCode39->{K}   = [ 'w', 'n', 'n', 'n', 'n', 'n', 'n', 'w', 'w' ];    #K
  $rCode39->{L}   = [ 'n', 'n', 'w', 'n', 'n', 'n', 'n', 'w', 'w' ];    #L
  $rCode39->{M}   = [ 'w', 'n', 'w', 'n', 'n', 'n', 'n', 'w', 'n' ];    #M
  $rCode39->{N}   = [ 'n', 'n', 'n', 'n', 'w', 'n', 'n', 'w', 'w' ];    #N
  $rCode39->{O}   = [ 'w', 'n', 'n', 'n', 'w', 'n', 'n', 'w', 'n' ];    #O
  $rCode39->{P}   = [ 'n', 'n', 'w', 'n', 'w', 'n', 'n', 'w', 'n' ];    #P
  $rCode39->{Q}   = [ 'n', 'n', 'n', 'n', 'n', 'n', 'w', 'w', 'w' ];    #Q
  $rCode39->{R}   = [ 'w', 'n', 'n', 'n', 'n', 'n', 'w', 'w', 'n' ];    #R
  $rCode39->{S}   = [ 'n', 'n', 'w', 'n', 'n', 'n', 'w', 'w', 'n' ];    #S
  $rCode39->{T}   = [ 'n', 'n', 'n', 'n', 'w', 'n', 'w', 'w', 'n' ];    #T
  $rCode39->{U}   = [ 'w', 'w', 'n', 'n', 'n', 'n', 'n', 'n', 'w' ];    #U
  $rCode39->{V}   = [ 'n', 'w', 'w', 'n', 'n', 'n', 'n', 'n', 'w' ];    #V
  $rCode39->{W}   = [ 'w', 'w', 'w', 'n', 'n', 'n', 'n', 'n', 'n' ];    #W
  $rCode39->{X}   = [ 'n', 'w', 'n', 'n', 'w', 'n', 'n', 'n', 'w' ];    #X
  $rCode39->{Y}   = [ 'w', 'w', 'n', 'n', 'w', 'n', 'n', 'n', 'n' ];    #Y
  $rCode39->{Z}   = [ 'n', 'w', 'w', 'n', 'w', 'n', 'n', 'n', 'n' ];    #Z
  $rCode39->{'*'} = [ 'n', 'w', 'n', 'n', 'w', 'n', 'w', 'n', 'n' ];    # '*'

  return;
}

1;
