no strict;
use strict qw(vars subs);

## Package: IBEX::PostScript::Template
##
## Purpose: Work with PostScript templates
##
## Methods: pdftemplate
##          psconv
##          pstemplate
##
## Tests: IBEX_PostScript_Template.t
package IBEX::PostScript::Template;

use constant {

  # Number of ps points per centimeter
  PS_POINTS_PER_CM => 28.335,
};

## Method: pdftemplate
##
## Purpose: Populate a PDF template
##
## Parameters:  0 - Database handle
##              1 - Output file name
##              2 - Was printer number, currently unused but position must still
##                  be supplied because this takes a ginormous list of inputs
##              3 - Root directory
##              4 - Patient's ibex number
##              5 - Name of drug
##              6 - Dispense value
##              7 - Quantity value
##              8 - Unit value
##              9 - Schedule value
##             10 - Notes value
##             11 - Route value
##             12 - Site number
##             13 - User number
##             14 - Number of refills
##             15 - boolean indicating substitutions can be used
##
## Returns: None
##
## TODO: Seriously? An array of 16+ elements for @_? Let's clean that up and use some kind of a hash
sub pdftemplate {
  my ($db, $file, undef, $root, $ibex, $drugname, $dispense, $qty, $unit, $tid, $notes, $route, $site, $user, $refills, $may_sub, $dispense_unit, $erx_epcs_reprint, $duration, $daily_med_mme, $ctl_sub_indication) = @_;

  require IBEX::FDF::Rx;
  my $rxl_fdf = IBEX::FDF::Rx->new(
    $db, $ibex, $site, $user, $root,
    {
      'drugname'      => $drugname,
      'dispense'      => $dispense,
      'qty'           => $qty,
      'unit'          => $unit,
      'tid'           => $tid,
      'notes'         => $notes,
      'route'         => $route,
      'refills'       => $refills,
      'substitute'    => ($may_sub ? 'May substitute' : 'Dispense as written'),
      'dispense_unit' => $dispense_unit,
      'erx_epcs_reprint' => $erx_epcs_reprint,
      'daily_MED'     => $daily_med_mme,
      'duration'      => $duration,
      'ctl_sub_indication' => $ctl_sub_indication,
    }
  );

  my $fdffilename = $root . 'temp' . $IBEX::DIR . 'rx' . $ibex . '_' . $user . '.fdf';
  open my $fh, '>', $fdffilename;
  print $fh $rxl_fdf->output();
  close $fh;

  my $rxtemplatepdf = $root . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'rxtemplate.pdf';
  my $syscmd        = $root . 'utils' . $IBEX::DIR . 'pdftk.exe ' . $rxtemplatepdf . ' fill_form ' . $fdffilename . ' output ' . $file . ' flatten dont_ask';
  my $ret           = system($syscmd);
  $ret >>= 8;    # Get actual return value
  return if $ret;
}

## Method: psconv
##
## Purpose: Determine space required for text in a given font size
##
## Parameters: 0 - Calculated length value of text
##             1 - Font size
##
## Returns: New length
sub psconv {
  my ($length, $f) = @_;

  $length = (($length / $f) * ((.77 * $f) / 4)) * PS_POINTS_PER_CM;

  return $length;
}

## Method: pstemplate
##
## Purpose: Populate a PS template
##
## Parameters: 0 - (Optional) output file name
##             1 - Printer number
##             2 - Reference to a hash of template information
##             3 - Reference to a hash of patient information
##             4 - Reference to a hash of user information
##             5+ - Extra inputs (Reference to attending doctor, following by
##                  whatever else you want)
##
## Returns: If output file is provided, returns the result code from unlinking
##          that file after printing. If output file is not provided, returns
##          the generated text for the template
sub pstemplate {
  our ($file, $PRN, $rTEMPLATE, $rPAT, $rDR, @flds) = @_;

  require IBEX::PostScript;

  our $attdoc_ref = pop @flds;
  our $ps_obj     = IBEX::PostScript->new();
  our $start_top  = 792;

  my ($hard, $line, $rect, $date, $fsel, $patd, $errs, $attdrs);

  if (!exists $rTEMPLATE->{'_fontsize'}) {
    $rTEMPLATE->{'_fontsize'} = 8;
  }

  foreach my $id (keys %{$rTEMPLATE}) {
    my $inp = $rTEMPLATE->{$id};

    if (substr($id, 0, 5) eq '_hard') {
      my ($h, $v, $f, $val) = split /\#/, $inp;
      $hard .= pstemplate_entry($h . '#' . $v . '#' . $f, $val, 'nowrap');
    } elsif (substr($id, 0, 5) eq '_line') {
      my ($h, $v, $l) = split /\#/, $inp;
      $h =~ tr/ / /s;
      $v =~ tr/ //d;
      if ($h =~ /[^.0-9]/ || $v =~ /[^.0-9]/) { next; }
      $h = sprintf "%.3f", ($h * PS_POINTS_PER_CM);
      $v = sprintf "%.3f", ($start_top - ($v * PS_POINTS_PER_CM));

      $line .= $h . ' ' . $v . ' moveto ' . ($l * PS_POINTS_PER_CM) . ' 0 rlineto stroke 1 setlinewidth' . "\n";
    } elsif (substr($id, 0, 5) eq '_rect') {
      $inp =~ tr/ //d;
      next if $inp =~ /[^.\d#]/;
      my ($h, $v, $l, $w) = split /\#/, $inp;

      $h = sprintf "%.3f", ($h * PS_POINTS_PER_CM);
      $v = sprintf "%.3f", ($start_top - ($v * PS_POINTS_PER_CM));
      $rect .= $h . ' ' . $v . ' ' . ($l * PS_POINTS_PER_CM) . ' ' . ($w * PS_POINTS_PER_CM) . ' rectstroke' . "\n";
    } elsif ($id eq '_date') {
      require IBEX::Time;
      $date = pstemplate_entry($inp, IBEX::Time::short_date(IBEX::Time::timestamp())) . "\n";
    } elsif ($id eq '_fontsize' || $id eq '_left' || $id eq '_width') {

      # do nothing here
    } elsif ($id =~ /^_[0-9]+/) {
      my $s = substr($id, 1);
      if ($s < @flds) {
        $fsel .= pstemplate_entry($inp, $flds[$s]) . "\n";
      } else {
        $errs .= "Error, Unknown ID ($id) in template\n";
      }
    } elsif ($id =~ /^dr_([^|]+)/i) {
      my $key = $1;
      $fsel .= pstemplate_entry($inp, $rDR->{$key}) . "\n";
    } elsif ($id =~ /^att_([^|]+)/i) {    ###   Process attending doctor info   ###
      my $key = $1;
      $attdrs .= pstemplate_entry($inp, $attdoc_ref->{$key}) . "\n";
    } elsif (exists $rPAT->{$id}) {
      my $val = $rPAT->{$id};
      if ($id eq 'medrec') {
        require IBEX::Print;
        $val = IBEX::Print::mask_medrec($val);
      }
      $patd .= pstemplate_entry($inp, $val) . "\n";
    } else {
      $errs .= "Error, Unknown ID ($id) in template\n";
    }
  }

  if ($line)   { $line   .= "\n" }
  if ($rect)   { $rect   .= "\n" }
  if ($hard)   { $hard   .= "\n" }
  if ($date)   { $date   .= "\n" }
  if ($fsel)   { $fsel   .= "\n" }
  if ($attdrs) { $attdrs .= "\n" }
  $line .= $rect . $hard . $date . $fsel . $attdrs . $patd;
  if ($file) {
    open my $fh, '>', $file;
    print $fh $ps_obj->ps_start(), $line, "\nshowpage\n";
    close($fh);
    require IBEX::Print;
    IBEX::Print::make_print($PRN, $file, 1);
  } else {
    return $line;
  }

  ## Method: pstemplate_entry
  ##
  ## Purpose: Generate PS text for a particular entry
  ##
  ## Parameters:  0 - Entry text
  ##              1 - Value
  ##              2 - Flag to prevent text wrapping
  ##
  ## Returns: Generated text with a newline appended
  ##
  ## Note: These are nested subroutines (so I didn't have to pass all the
  ##       variables I needed yet they can be scoped) ES 7/2002
  sub pstemplate_entry {
    my ($entry, $val, $nowrap) = @_;
    my $b = '';
    my %char = (
      'ABCDEFGHJKLMmNOPQRSTUVWwXYyZ' => 1.2,
      'abcdefghknopqrstuvxz'         => .8,
      'Iilj'                         => .6,
    );

    $val =~ s/\n/ /g;
    $val =~ s/<LF>/, /g;
    my ($h, $v, $f, $e) = split /\#/, $entry;
    return if $val !~ /\S/ && !$e;

    $h =~ tr/ //d;
    $v =~ tr/ //d;
    return if $h =~ /[^.0-9]/ || $v =~ /[^.0-9]/;

    if ($f =~ /(\d+)(B)/) {
      $f = $1;
      $b = $2;
    }
    $f ||= $rTEMPLATE->{'_fontsize'};
    $h = sprintf "%.3f", ($h * PS_POINTS_PER_CM);
    $v = sprintf "%.3f", ($start_top - ($v * PS_POINTS_PER_CM));
    my $ret2;

    $ret2 =
      $b ? $h . ' ' . $v . ' moveto' . "\n" . $ps_obj->ps_font_bold($f) :
           $h . ' ' . $v . ' moveto' . "\n" . $ps_obj->ps_font($f);

    if ($e) { eval($e . ';'); }

    $val = IBEX::PostScript::escape($val);

    if (index($val, ' ') == -1 || !exists $rTEMPLATE->{'_left'} || !exists $rTEMPLATE->{'_width'}) {
      return "$ret2($val) show\n\n";
    }

    # PS point space available
    my $space_a = (($rTEMPLATE->{'_left'} * PS_POINTS_PER_CM) +
                   ($rTEMPLATE->{'_width'} * PS_POINTS_PER_CM)) - $h;
    if ($h < $rTEMPLATE->{'_left'} || $space_a < 1) {
      return "$ret2($val) show\n\n";
    }

    my @ret;
    my $ret = "%h=$h; val=$val; space_a=$space_a;\n";
    if (!$nowrap) {
      while ($val) {
        $val =~ s/^\s+//;
        $val =~ s/\s+$//;

        # Algorithm that obtains the number of ps points the string will
        # require if printed on 1 line
        my $val_length = 0;
        my $threshold  = 0;
        my $counter    = 0;
        foreach my $ac (split //, $val) {
          my $check = 0;
          $counter++;
          foreach (keys %char) {
            if (index($_, $ac) != -1) {
              $val_length += $char{$_};
              $check = 1;
              last;
            }
          }
          if (!$check) { $val_length += 1.1; }
          if (psconv($val_length, $f) >= $space_a && !$threshold) {
            $threshold = $counter;
          }
        }
        $threshold = $threshold || length($val);
        $val_length = psconv($val_length, $f);
        $ret .= "%val=$val; val_length=$val_length; threshold=$threshold\n";
        if ($val_length > ($space_a - 10)) {
          my $s = rindex($val, ' ', $threshold - 5);
          if ($s < 0) { $s = $threshold; }
          push(@ret, substr($val, 0, $s));
          $val = substr($val, $s);
        } else {
          push(@ret, $val);
          $val = '';
        }
      }
    } else {
      push(@ret, $val);
    }

    $ret .= $ret2;
    my $i = 0;
    foreach (@ret) {
      $ret .= '(' . $_ . ') show' . "\n";
      if ($i != scalar @ret - 1) {
        $v = $v - ($f + ($f * .15));
        $ret .= "$h $v moveto\n";
      }
      $i++;
    }
    return ($ret . "\n");
  }
}

1;
