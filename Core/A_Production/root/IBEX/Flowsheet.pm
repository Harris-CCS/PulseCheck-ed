use strict;

## Package: IBEX::Flowsheet
##
## Purpose: Generate a patient's flowsheet record
##
## Methods: flowsheet
##          _eps
##          _makef
##          _pshf
##          _swrite
##
## Tests:
package IBEX::Flowsheet;

use IBEX::PostScript::Grid;
use IBEX::Time;

use constant EXPECTED_VITAL_SIGNS_CNT => 9;

## Method: flowsheet
##
## Purpose: Generate the flowsheet record
##
## Parameters: 0 - Reference to a hash of patient information
##             1 - Reference to a hash of org table information
##             2 - Output file
##             3 - User name
##             4 - Append flag
##             5 - Printout type
##
## Returns: 1 for success, 0/undef for failure
sub flowsheet {
  my ($rPAT, $rORG, $file, $username, $append, $ptype) = @_;

  my (@FM, @VM);

  my $ROOT     = $rORG->{'root'};
  my $IBEX     = $rPAT->{'ibex'};
  my $HOSP     = $rORG->{'name'};
  my $SITE     = $rPAT->{'site'};
  my $FIRSTNCT = $rORG->{'firstnct'};
  my $CANADIAN = substr($rORG->{'opts'}, 61, 1) eq 'Y';

  my $FF    = chr(12);
  my $PAGES = 0;
  my $ESC   = chr(27);
  our $BOLD = $ESC . '(s1B';
  our $NORM = $ESC . '(s0B';
  our $eop  = ();

  my $prepared_by = 'Prepared: ' . IBEX::Time::date2str(IBEX::Time::timestamp(), 0, 1) . ' by ' . ( $username =~ /\S/ ? $username : 'Interface' );

  our $HEAD = "\n" . ' ' x ((150 - length($HOSP)) / 2) . $BOLD . $HOSP . $NORM . "\n";

  require IBEX::Print;
  require IBEX::Patient;

  my $patient = IBEX::Patient->new({ 'ibex' => $rPAT, 'site' => $rORG });
  my $custom_insurance_short_label = $rORG->{'custom_insurance_short_label'};

  my @name = ("Name: " . $patient->get_name({ 'truncate' => 1 }) . "  Age: $rPAT->{'age'}$rPAT->{'ageunits'}  MR: " . IBEX::Print::mask_medrec($rPAT->{'medrec'}) . "  Acct: $rPAT->{'acctnum'}");
  if ($CANADIAN && (my $custom_insurance_id_label = $rORG->{'custom_insurance_id_label'})) {
    push @name, $custom_insurance_short_label.': '. IBEX::Print::mask_cin($rPAT->{'custom_insurance_id'});
  }

  $HEAD = $HEAD . ' ' x (62) . "$BOLD EMERGENCY FLOW SHEET RECORD\n".join('  ', @name).$NORM."\n";

  my $STARTPS;
  my $PSLINES;
  my $PSLIMIT = 550;
  my %GPS;
  my $offset = 2;
  my $fnum   = 0;

  my $chart = substr($IBEX, 0, 4) . $IBEX::DIR . substr($IBEX, 4, 2) . $IBEX::DIR;

  if ($ptype ne 'P') {
    $eop = sub {
      $PAGES++;
      print $file "\n", $BOLD, @name, $NORM;
      print $file "\n", $prepared_by, ' ' x 20, 'Page: ', $PAGES, $FF;
    };
  } else {
    ($STARTPS, $HEAD) = _pshf(50, $HOSP, 'EMERGENCY FLOW SHEET RECORD', @name);
    $eop = sub {
      $PAGES++;
      my ($endps, $footer) = _pshf(560, @name, $prepared_by . (' ' x 20) . 'Page: ' . $PAGES);
      print $file $footer;
      print $file "\nshowpage\n";
      $PSLINES = $STARTPS;
    };
    $PSLINES = $STARTPS;
  }

  my $NCT = $FIRSTNCT gt '' && $FIRSTNCT le $IBEX ? 'Y' : 'N';
  my %lookups;
  my %DRSNUM;

  if ($NCT eq 'N') {
    my $fsfile = $main::FSFIL || $ROOT . 'nurse' . $IBEX::DIR . $chart . $IBEX . 'f.txt';
    if (open my $fsf_fh, '<', $fsfile) {
      foreach (<$fsf_fh>) {
        chomp;
        my @FLDS = split /\|/, $_;
        push @FM, substr($_, 2) if $FLDS[0] eq 'F';
        push @VM, substr($_, 2) if $FLDS[0] eq 'V';
      }
      close($fsf_fh);
      if (!$file) {
        require IBEX::AUTH;
        my $tf_file = $ROOT . 'temp' . $IBEX::DIR . $IBEX . $IBEX::AUTH::USER . '.fsf';
        my $openmode = $append ? '>>' : '>';
        open $file, $openmode, $tf_file;
      }
    }
  } else {    # $NCT eq 'Y'
    require IBEX::EMR;
    require IBEX::EMR::Line;
    my $EMR = IBEX::EMR->new($SITE, $IBEX);
    return unless $EMR;
    my @flowsheet_lines = @{$EMR->get_emr_lines(IBEX::EMR::NCT_FLOWSHEET_VS(), IBEX::EMR::NCT_FLOWSHEET())};
    @lookups{map {$_->{'user'}} grep {$_->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET() && $_->{'status'} ne IBEX::EMR::INACTIVE()} @flowsheet_lines} = ();
    if (keys %lookups) {
      require IBEX::DB;
      my $DB = IBEX::DB->allocate();
      my $sql = 'SELECT num,init FROM drs WHERE num in (' . join(',', keys %lookups) . ')';
      while (my $res = $DB->select_rows($sql)) {
        $DRSNUM{$res->{'num'}} = $res->{'init'};
      }
    }

    my ($missing_vital_signs, $assessments_cnt);

    my @VM_raw;
    my @expected_order = ('BP','PULSE','RESP','TEMP','PAIN','O2 SAT','TIME', 'MAP', 'END-TIDAL CO2');
    foreach my $line (@flowsheet_lines) {
      my @flowsheet_values = @{IBEX::EMR::Line->new($line)->data()};
      if ($line->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET_VS()) {
        ## Add the possible "new" vital signs
        if (@flowsheet_values < EXPECTED_VITAL_SIGNS_CNT && $line->{'part'} eq IBEX::EMR::SECT_VITAL_SIGNS()) {
          $missing_vital_signs = EXPECTED_VITAL_SIGNS_CNT - scalar @flowsheet_values;
          push @flowsheet_values, @expected_order[(scalar @flowsheet_values) .. 8];
        }
        elsif ($line->{'part'} ne IBEX::EMR::SECT_VITAL_SIGNS()) {
          $assessments_cnt += scalar @flowsheet_values;
        }
        push(@FM, join('|', $line->{'part'}, @flowsheet_values));
      }
      else {
        next if $line->{'status'} eq IBEX::EMR::INACTIVE();
        if ($line->{'section'} eq IBEX::EMR::SECT_FLOWSHEET()) {
          if (scalar @flowsheet_values != EXPECTED_VITAL_SIGNS_CNT + $assessments_cnt) {
            splice @flowsheet_values, EXPECTED_VITAL_SIGNS_CNT - $missing_vital_signs, 0, ('') x $missing_vital_signs;
          }
          # Need to show the user entered time and not the system time
          push(@VM_raw, {'user_time_initials' => join(':', $line->{'user_time'}, $line->{'user'}, $DRSNUM{$line->{'user'}}),
                         'values'             => \@flowsheet_values,
                        });
        }
        elsif ($line->{'section'} eq IBEX::EMR::SECT_FLOWSHEET_ATTRIB()) {
          # Append any attributes to the flowsheet value
          my $fs_line = pop(@VM_raw);
          for (0 .. $#flowsheet_values) {
            my $delimiter = ' ';
            my $attrib    = $flowsheet_values[$_];
            if ($_ == 5) {
              $attrib =~ s/^\s*on:? //i;
              $delimiter = ' on ';
            }
            if ($_ != 6 ) {
              $attrib = "($attrib)" if $attrib && substr($attrib,0,1) ne '(';
            }
            $fs_line->{'values'}[$_] .= $delimiter . $attrib if $fs_line->{'values'}[$_] && $attrib;
          }
          push(@VM_raw, $fs_line);
        }
      }
    }
    @VM = map { join '|', $_->{'user_time_initials'}, @{$_->{'values'}} } @VM_raw;
  }

  # Return if no significant data in flowsheet
  if (scalar @VM < 1) {
    close($file) if $NCT eq 'N';
    return (0);
  }

  if ($ptype ne 'P') {
    print $file $ESC, '&l1O';                                        ## make PCL in landscape
    print $file $ESC, "(", "8U", $ESC, "(s0p", "14", "h0s0b4099T";
  }
  print $file $HEAD;

  # Break appart the elements of each entry into a hash of the elements;
  #  %GPS = {
  #    'VITAL SIGNS|BP|PULSE|RESP|TEMP|PAIN|O2 SAT|TIME' =>
  #      [ '20080916164701:15:JGT|(Sitting Up)|||99 (Oral)|||9/16/2008 16:47|',
  #        '20080916161858:15:JGT|||||||9/16/2008 16:18|',
  #      ],
  #    'Abdominal Male|Vomiting (cc)|Color|Diarrhea (cc)|Color|PO intake type|PO intake amt|Urine output (cc)|Bowel sounds' =>
  #      [ '20080916164701:15:JGT|||||||||',
  #        '20080916161858:15:JGT|no|normal|||||||',
  #      ]
  #  };

  my $first_item = 0;
  my $last_item = EXPECTED_VITAL_SIGNS_CNT;
  foreach my $af (@FM) {
    # The number of entries - 1 is the count of values (the first element is the Assessment name)
    my $items = ($af =~ tr/|//);

    foreach my $av (sort { $b cmp $a } @VM) {
      $av =~ s/\|$/\| /;    # by placing a blank after a teminating '|' all array elements are created
      my @entry = split /\|/, $av;
      my $time_user = shift @entry;
      push @{ $GPS{$af} }, join('|', $time_user, @entry[ $first_item .. ($first_item + $items - 1) ]);
    }

    $first_item += $items;
  }

  # The data structure that is being created is a hash of hash of hash of arrays.
  # The first hash key is the page
  # The second hash ke is the Assessment name
  # The Third hash key is the 'order|name' of the information entered under the assessment
  #
  #  %vs_map = ( 0 => ( 'VITAL SIGNS' => (  '1|TIME'  => ['a','b','c'],
  #                                         '2|BP'    => ['a','b','c'],
  #                                         '3|PULSE' => ['a','b','c']
  #                                      );
  #                     'RESPIRATORY' => (  '1|PEAK FLOW' => ['a','b','c'],
  #                                         '2|PULSE Ox'  => ['a','b','c']
  #                                      );
  #                     'usr'         => ['a','b','c']
  #                  ) ;
  #             1 => (  'VITAL SIGNS' => (  '1|TIME'  => ['d','e'],
  #                                         '2|BP'    => ['d','e'],
  #                                         '3|PULSE' => ['','e']
  #                                      );
  #                     'RESPIRATORY' => (  '1|PEAK FLOW  => ['d',''],
  #                                         '2|PULSE Ox'  => ['d','e']
  #                                      );
  #                     'usr'         => ['d','e']
  #                  );
  #           );

  my ($max_rows, $col_lmt);
  our $LINES = ();
  if ($ptype eq 'P') {
    $max_rows = 40;
    $col_lmt  = 4;
    $LINES    = 0;
  } else {
    $max_rows = 38;
    $col_lmt  = 3;
    $LINES    = 4;
  }

  my $cnt = 0;
  my %vs_map;

  foreach my $agps (keys %GPS) {
    my @lbl = split /\|/, $agps;

    my $cnt1 = 0;
    my %vs_order = (
      'TIME' => 0,
      'BP' => 1,
      'MAP' => 2,
      'PULSE' => 3,
      'RESP' => 4,
      'TEMP' => 5,
      'PAIN' => 6,
      'O2 SAT' => 7,
      'END-TIDAL CO2' => 8,
    );

    foreach my $vals ($GPS{$agps}) {
      foreach my $val (@{$vals}) {
        my @flds = split /\|/, $val;
        my @subs = split /\:/, $flds[0];
        for my $x (1 .. (@lbl - 1)) {
          my $sel = $vs_order{$lbl[$x]};

          # If the display is not going to fit on the page horizontally,
          # increment the counter to make it show up on a different page.
          if ($#{ $vs_map{$cnt1}{ $lbl[0] }{"$sel|$lbl[$x]"} } == $col_lmt) {
            $cnt1++
          }
          if ($lbl[$x] eq 'TIME') {
            # The time will be the first item in the assessment
            push @{ $vs_map{$cnt1}{ $lbl[0] }{"$sel|$lbl[$x]"} }, IBEX::Time::short_date_time($subs[0]);
          }
          else {
            # all others will be in order since $x starts at 1
            push @{ $vs_map{$cnt1}{ $lbl[0] }{"$sel|$lbl[$x]"} }, $flds[$x];
          }
        }
        push @{ $vs_map{$cnt1}{'usr'} }, $subs[2] if ($cnt == 0);
      }
    }
    $cnt++;
  }

  # output the blocks of assessments
  # If there are only VITAL SIGN assessments, output 3 blocks on each page
  # otherwise use a page / assment block
  my $tbl;
  my $map_cnt   = 0;
  my $block_cnt = 0;
  foreach my $page (sort { $a <=> $b } keys %vs_map) {
    my @hdr;

    # VITAL SIGNS should always print first
    foreach (sort { lc($a) cmp lc($b) } keys %{ $vs_map{$page} }) {
      push @hdr, $_ if $_ ne 'VITAL SIGNS' && $_ ne 'usr';
    }
    unshift @hdr, 'VITAL SIGNS';

    # usr_hdr holds all the user initials who entered vitals and assessments
    # time_hdr holds all user entered times
    my @usr_hdr = ($vs_map{$page}{'usr'}) ? @{ $vs_map{$page}{usr} } : ();
    my @time_hdr =
      ($vs_map{$page}{'VITAL SIGNS'}{'TIME'}) ? @{ $vs_map{$page}{'VITAL SIGNS'}{'TIME'} } :
                                                ();
    unshift @time_hdr, 'TIME';

    # setting the widths of all the columns that are going to appear in post script.
    # we are doing only fixed width columns.
    my @wdth;
    if ($ptype eq 'P') {
      $wdth[0] = 12;    # For the first column which shows labels
      for (my $x = 1; $x <= @usr_hdr; $x++) {

        # If no. of user entries is less than the column limit, then do not print empty columns at the end.
        next if (!$usr_hdr[$x]);
        $wdth[$x] = 13;    # For the columns that show user entries
      }

      $tbl = IBEX::PostScript::Grid->new(horizontal => 40,
                                         vertical   => $PSLINES,
                                         colwidths  => \@wdth,
                                         landscape  => 1,
                                         fontsize   => 10,
      );
    }
    foreach my $ass (@hdr) {
      my @usr = ($ass eq 'VITAL SIGNS') ? @usr_hdr : ();
      unshift @usr, $ass;
      my $line;
      my $handle = ($ptype eq 'P') ? $tbl : $file;

      # On every page, the user initials and the user entered time need to appear
      # at the top.
      if ($LINES > $max_rows) {
        my @tmp = @usr_hdr;
        unshift @tmp, $ass;
        flowsheet_hdr_row($ptype, $handle, \$LINES, '', 1, \@tmp, \@time_hdr);
      }
      flowsheet_hdr_row($ptype, $handle, \$LINES, scalar(@wdth), 1, \@usr);

      if ($ass ne 'usr') {
        foreach my $val (sort keys %{ $vs_map{$page}{$ass} }) {
          my @vals = ();
          @vals =
            (ref $vs_map{$page}{$ass}{$val} eq ref []) ? @{ $vs_map{$page}{$ass}{$val} } :
                                                         $vs_map{$page}{$ass}{$val};
          unshift @vals, (split(/\|/, $val))[1];    # strip of the ordering key

          # The vital signs with attributes takes lot of space, so need to wrap
          # the value to a reasonable length. This is done only for post script as
          # "\n" are treated as an empty space in pcl.
          flowsheet_wrap_vitals(\@vals, \$LINES)
            if ($ass eq 'VITAL SIGNS' && $ptype eq 'P');

          # On every page, the user initials and the user entered time need to appear
          # at the top.
          if ($LINES > $max_rows) {
            my @tmp = @usr_hdr;
            unshift @tmp, $ass;
            flowsheet_hdr_row($ptype, $handle, \$LINES, '', 1, \@tmp, \@time_hdr);
          }
          flowsheet_hdr_row($ptype, $handle, \$LINES, '', 0, \@vals);
        }
      }
      delete $vs_map{$page}{$ass};
    }

    $map_cnt++;
    if ($ptype eq 'P') {
      while ($tbl->render_next(1)) {
        print $file $tbl->get_row();
        if ($tbl->get_vertical() > $PSLIMIT) {
          &$eop;
          print $file $HEAD;
          $tbl->set_vertical($STARTPS);
        }
      }
    } else {
      if (scalar @hdr > 1 || ($map_cnt == scalar keys %vs_map && scalar @hdr == 1)) {

        # fill with blank lines to the end of the page
        for (my $LX = $LINES; $LX < $max_rows; $LX++) { print $file "\n"; }
      } else {
        $block_cnt++;
        if ($block_cnt == 3) {

          # The page cannot fit another block
          for (my $LX = $LINES; $LX < $max_rows; $LX++) { print $file "\n"; }
          &$eop;
          $block_cnt = 0;
          print $file $HEAD;
          $LINES = 4;
          next;
        } else {
          $LINES++;
          print $file "\n";
          next;
        }
      }
    }

    if (scalar @hdr > 1) {

      # If vitals and assessments are entered for the patient, the user entries that
      # do not fit on one page will be printed on a new page.
      &$eop;
      print $file $HEAD if ($map_cnt != scalar keys %vs_map);
      if ($ptype eq 'P') {
        $PSLINES = $STARTPS;
      } else {
        $LINES = 4;
      }
    } else {

      # If only vitals are entered for the patient, the user entries that do not fit
      # in one page will be printed one after the other.
      if ($ptype eq 'P') {
        $PSLINES = $tbl->get_vertical() + 10;
      } else {
        $LINES += 3;
      }
      &$eop if ($map_cnt == scalar keys %vs_map);    # print end of page if on last page
    }
  }

  ## return back to portrait and default font when done printing flow sheet PCL
  print $file $ESC, '&l0O', $ESC, '(3@' if $ptype ne 'P';

  close($file) if $NCT eq 'N';

  # Routine to add a row in ps or pcl format
  # Parameters:
  #   $type - type of format
  #   $obj  - either a postscript grid object or a pcl file
  #   $data - Array of row data
  #   $bold - If the data being added needs to be bold
  sub flowsheet_add_row {
    my ($type, $obj, $data, $bold) = @_;
    if ($type eq 'P') {
      ($bold) ? $obj->add_row(\@{$data}, 1) :
                $obj->add_row(\@{$data});
    } else {
      my $line = _swrite(_makef(scalar @{$data}), @{$data});
      my $style = ($bold == 1) ? $BOLD : $NORM;
      print $obj $style, $line;
    }
  }

  # Routine to add a header rows of user initials and time on top every page
  # Parameters:
  #   $type     - type of format
  #   $hdl      - either a postscript grod object or a pcl file
  #   $rcnt     - row count
  #   $merge    - number of columns to merge
  #   $bold     - If the data being added needs to be bold
  #   $usr_hdr  - Array of user initials or user entries
  #   $time_hdr - Array of time entries entered by the users
  sub flowsheet_hdr_row {
    my ($type, $hdl, $rcnt, $merge, $bold, $usr_hdr, $time_hdr) = @_;
    flowsheet_add_row($type, $hdl, \@{$usr_hdr}, $bold);
    if ($time_hdr) {
      flowsheet_add_row($type, $hdl, \@{$time_hdr}, 0);
      if ($type eq 'P') {
        ${$rcnt}++;
      } else {
        ${$rcnt} += 5;
      }
    } else {

      # merge the cells for the assessments header
      if ($type eq 'P') {
        $hdl->merge_cells(1, $merge) if ($merge);
        ${$rcnt}++;
      } else {
        ${$rcnt}++;
        if (${$rcnt} > 38) {
          &$eop;
          print $hdl $HEAD;
          ${$rcnt} = 4;
        }
      }
    }
  }

  # Routine to wrap the vital signs and its attributes
  # Parameters:
  #   $vals - Array of vital signs and their attributes
  #   $rcnt - row count
  sub flowsheet_wrap_vitals {
    my ($vals, $rcnt) = @_;
    my $cnt1 = 0;
    my $cnt2 = 0;
    for (my $y = 1; $y < @{$vals}; $y++) {
      my ($vtl, $str, $str1, $str2);
      if ($vals->[$y] =~ /(.+)\s(\(.+\))/) {
        $vtl = $1;
        $str = $2;

        # Calculating the max weight of a string(M,Q,W weigh the highest) and comparing
        # it with the weight of the user entered string to determine where to wrap
        my $str_len = IBEX::PostScript::Grid::char_length($str);
        my $max_len = IBEX::PostScript::Grid::char_length('WWWWWWWWWWWW');
        if ($str_len > $max_len) {
          my $len_cnt = 0;
          my $tot_len = 0;
          foreach my $len (split //, $str) {
            $tot_len += IBEX::PostScript::Grid::char_length($len);
            if ($tot_len <= $max_len) {
              $len_cnt++;
            } else {
              $cnt2++;
              $str1 = "\n" . substr($str, 0, $len_cnt);
              $str2 = "\n" . substr($str, $len_cnt);
              ${$rcnt} += 2 if ($cnt2 == 1);
              last;
            }
          }

        } else {
          $cnt1++;
          $str1 = "\n" . $str;
          $str2 = '';
          ${$rcnt}++ if ($cnt1 == 1);
        }
        $vals->[$y] = $vtl . $str1 . $str2;
      }
    }
  }

  1;
}

## Method: _eps
##
## Purpose: PS-escape an input string
##
## Parameters: 0 - String
##
## Returns: The escaped string
sub _eps {
  my $input = shift;

  $input =~ tr/\\//d;
  $input =~ s/\(/\\\(/g;
  $input =~ s/\)/\\\)/g;

  return ($input);
}

## Method: _makef
##
## Purpose: Generate a formatting string of a specified length
##
## Parameters: 0 - Desired length of formatting string
##
## Returns: The generated formatting string with a newline appended
sub _makef {
  my $len = shift;

  my $s   = '@<<<<<<<<<<<<<<<<<<<<<<<<<<<<<';
  my $ret = '@<<<<<<<<<<<<<<<<<<<< ';

  for (my $fc = 1; $fc < $len; $fc++) {
    $ret = $ret . $s . ' ';
  }

  return ($ret . "\n");
}

## Method: _pshf
##
## Purpose: Generate a postscript header/footer
##
## Parameters: 0 - Start position
##             1+- Display parameters
##
## Returns: An array containing new line position and generated header/footer
sub _pshf {
  my $start = shift;
  my $lines = $start;
  my $out;

  require IBEX::PostScript;
  my $ps_obj = IBEX::PostScript->new();

  $out .= $ps_obj->ps_start();
  $out .= "%%Pages: 1\n";
  $out .= $ps_obj->ps_font_bold(12);
  $out .= "$lines 40 moveto\n";
  $out .= "0 680 rlineto stroke\n";

  $lines += 12;
  $out .= "$lines 40 moveto\n";

  foreach (@_) {
    $out .= "90 rotate\n";
    $out .= '(' . _eps($_) . ") show\n";
    $out .= "-90 rotate\n";
    $lines += 12;
    $out .= "$lines 40 moveto\n";
  }

  $lines -= 8;
  $out .= "$lines 40 moveto\n";
  $out .= "0 680 rlineto stroke\n";

  $lines += 12;
  $out .= "$lines 40 moveto\n";

  return ($lines, $out);
}

## Method: _swrite
##
## Purpose: Set format
##
## Parameters: 0 - Format
##             1+- Values to format
##
## Returns: The new format
sub _swrite {
  my $format = shift;

  $^A = " ";
  formline($format, @_);

  return $^A;
}

1;
