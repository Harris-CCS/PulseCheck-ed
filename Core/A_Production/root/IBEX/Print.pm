use strict;

## Package: IBEX::Print
##
## Purpose: Provide a common set of routines to format the final output in
##          either PCL or PostScript. Provide a common routine for sending the
##          formatted output to a printer.
##
##  The output can be stored in a file and the filename can be passed to the
##  appropriate routines for processing or an array containing the data can be
##  passed directly to the appropriate routines. The routines that receive the
##  files read the data into an array to be processed by the routines that use
##  arrays.
##
## Special processing character sequences handled by the formatting routines
## (<esc> is the escape character):
##   <esc>(s1B - enables bolding of characters
##   <esc>(s0B - reverts back to normal characters
##   <esc>(f## - perform a <form feed> if there are fewer than ## lines left
##     for output on the page
##   <esc><NEWPAGE-> - force a newpage
##   <RECTANGLE> - generate a rectangle (????)
##   <PB> = force 'bold' for the line.
##
## External references to:
##   $COPYWRIGHT
##   $MEDREC
##   $ACCTNUM
##   $BCODEMR
##   $BCODEAN
##   $SITE
##
## Methods: make_print
##          make_ps_head
##          mask_medrec
##          mask_cin
##          pcl2ps
##          send_mail
##          text2pcl
##          text2ps
##          wrap
##          _get_prog
##          _incL
##          _pcl_bold_check
##          _pcl_eop
##          _pcl_gray
##          _pcl_head
##          _ps_eop
##          _ps_head
##
## Tests: IBEX_Print.t

package IBEX::Print;
use IBEX::AUTH;
use IBEX::DB;
use IBEX::PostScript;
use IBEX::Time;
use IBEX::Utils;
use File::Copy;

# Variables used in multiple subroutines in this module.
our ($PSLOGO,         @PSLOGO,              $PSBC,          $BCSWAP,
     $lib03_PAGES,    $lib03_PSLINES,       $lib03_LPP,     $lib03_PREP,
     $lib03_NAME,     $lib03_HOSPITAL,      $lib03_TITLE,   $lib03_pshoffset,
     $lib03_PSBOLD,   $lib03_PSNORMB,       $lib03_PSNORMS, $PSHEADING,
     @PSHEADING,      %mask_medrec,         %mask_cin,      %HEADINGS,
) = ();

# Local constants
use constant {
  # For PostScript, this needs to be calculated based on margins..
  WIDTH_UNITS       => 22400,

  # For PostScript when site is set up for fixed fonts.
  FIXED_WIDTH_UNITS => 16000,
  esc               => chr(27),

  LIB03_GS_FORMAT => ' -P -dNOPAUSE -dBATCH -q -sDEVICE=%s -sOutputFile=',
};

use constant {
  LIB03_GS        => sprintf(LIB03_GS_FORMAT(), 'pdfwrite'),
  eot             => chr(4),
  bold            => esc . '(s1B',
  norm            => esc . '(s0B',
  no_underline    => esc . '&d@',
  underline       => esc . '&d0D',
  ff              => chr(12),
  pcl_width       => 80,
  pcl_length      => 56,
  pcl_wrap        => 78,
  ps_lineheight   => 12,
  MASK_CHARACTER  => 'x',
  UNMASKED_LENGTH => 4,
  PCL_LANDSCAPE   => esc . '&l1O',
  PCL_PORTRAIT    => esc . '&l0O',
  PCL_NORM_PITCH  => esc . '(s10H',
  PCL_CUST_PITCH  => esc . '(s%dH',
};

our $COPYWRIGHT = '';

## Method: make_print
##
## Purpose: Send a document to a printer
##
## Parameters: 0 - Printer number
##             1 - File name
##             2 - Number of copies to print
##             3 - Flag to force a particular printer type
##             4 - Flag to set copies to 0 regardless of specified number of copies
##
## Returns: None
sub make_print {
  my $PRN      = $_[0];
  my $FILENAME = $_[1];
  my $COPIES   = $_[2] || 1;
  $COPIES = 0 if $_[4];
  my $PRINTERTYPEFORCE = $_[3];

  my ($TRAYCODE, $PSTRAYSELECT);
  my $DB = IBEX::DB->allocate();

  # Status='Y' don't actually queue prints to inactive printers
  my $dvcres = $DB->select_row("SELECT address,dname,tray,type,debug,ptype,site FROM dvc WHERE num=$PRN AND status='Y'");
  if (!$dvcres->{'site'}) {
    return;
  }
  my $PRHOST        = $dvcres->{'address'};
  my $PRNAME        = $dvcres->{'dname'};
  my $PRTRAY        = $dvcres->{'tray'};
  my $PRTYPE        = $dvcres->{'type'};
  my $PRDEBUG       = $dvcres->{'debug'};
  my $PRPTYPE       = ($PRINTERTYPEFORCE) ? $PRINTERTYPEFORCE : $dvcres->{'ptype'};
  my $PSITE         = $dvcres->{'site'};
  my $orgres        = $DB->select_row("SELECT opts,root,mailroot FROM org WHERE site=$PSITE");
  my $USEQ          = (substr($orgres->{'opts'}, 118, 1) eq 'Y') ? 1 : 0;
  my $root          = $orgres->{'root'};
  my $rxtemplatepdf = $root . 'inc' . $IBEX::DIR . $PSITE . $IBEX::DIR . 'rxtemplate.pdf';
  my $FILENAME2;
  my $prog;

  my $USER = $IBEX::AUTH::USER;
  if ($USEQ) {
    my $prog = _get_prog();
    $FILENAME2 = $root . 'link' . $IBEX::DIR . 'prt' . $IBEX::DIR . IBEX::Utils::crand(4) . '.' . $USER . '_' . $PRN . '_N_' . $COPIES . '_' . time() . '_' . $prog;
  } else {
    $FILENAME2 = $FILENAME . '.2';
  }

  if (-e $rxtemplatepdf && $FILENAME =~ /\.pdf$/) {
    if ($USEQ) {
      my $prog       = $root . 'utils' . $IBEX::DIR . 'gs' . $IBEX::DIR . 'lib' . $IBEX::DIR . 'pdf2ps';
      my $FILENAMEPS = $root . 'temp' . $IBEX::DIR . $USER . 'RX.ps';
      my $resp = `$prog $FILENAME $FILENAMEPS 2>&1 > NUL`;
      copy($FILENAMEPS, $FILENAME2);
    } elsif ($PRHOST =~ /^[a-z]:/i) {

      # Copy file to directory
      my $file = $FILENAME =~ /.+\\(.+)\.pdf$/ ? $1 : "PRESCRIPTION_$USER";
      copy($FILENAME, "$PRHOST/RX_$file.pdf");
    } elsif ($PRHOST =~ m#\.#) {
      my $prog       = $root . 'utils' . $IBEX::DIR . 'gs' . $IBEX::DIR . 'lib' . $IBEX::DIR . 'pdf2ps';
      my $FILENAMEPS = $root . 'temp' . $IBEX::DIR . $USER . 'RX.ps';
      my $respps = `$prog $FILENAME $FILENAMEPS 2>&1 > NUL`;

      # Assume a '.' in the host means it's either an IP address or a domain name
      # Print file using lpr
      $prog = "lpr -S $PRHOST -P $PRNAME $FILENAMEPS -o l 2>&1 >NUL";
      if (index($IBEX::OS, 'unix') > -1) {
        my $dest = $PRNAME . '@' . $PRHOST;
        $prog = "lpr.LPRng -Y -h -P $dest $FILENAMEPS 2>&1 > NUL";
      }
      system $prog;
    } else {
      my $file         = $FILENAME =~ /.+\\(.+)\.pdf$/ ? $1 : "PRESCRIPTION_$USER";
      my $new_file     = $root . 'temp' . $IBEX::DIR . $USER . "RX_" . $file . '.pdf';
      my $new_filename = "RX_$file";
      copy($FILENAME, $new_file);

      # Default behavior - email file to user
      require $root . 'root' . $IBEX::DIR . 'lib24.ibx';
      send_mail($USER, $PSITE, time(), _get_prog(), $new_filename);
    }
  } elsif ($PRTYPE eq 'D') {    #pdf output
    my $prog = 'gswin32c';
    if (index($IBEX::OS, 'unix') > -1) { $prog = 'gs'; }
    if ($USEQ) {
      copy($FILENAME, $FILENAME2);
    } else {
      my $goodps = 0;
      if (open my $test_fh, '<', $FILENAME) {
        while (<$test_fh>) {
          if (/showpage/) { $goodps = 1; last; }
        }
        close($test_fh);
      }
      if ($goodps) {
        my $rand = IBEX::Utils::crand(8);
        my $temp = $root . 'temp' . $IBEX::DIR . '';
        my $temppdf_fh;
        if (opendir($temppdf_fh, $temp)) {
          foreach (grep { /\.pdf$/ && -M > 7 } readdir($temppdf_fh)) {
            unlink $temp . $_;
          }
          closedir($temppdf_fh);
        }
        $FILENAME2 = $temp . $USER . $rand . '.pdf';
        $prog      = $root . 'utils' . $IBEX::DIR . 'gs' . $IBEX::DIR . 'bin' . $IBEX::DIR . $prog . LIB03_GS() . $FILENAME2 . ' ' . $FILENAME;
        my $retval = system("$prog 2>&1>NUL");
        $retval = ($retval >> 8);
        if ($retval == 0) {
          return if $COPIES == 0;
          if ($PRHOST =~ /^[a-z]:/i) {

            # Copy file to directory
            copy($FILENAME2, "$PRHOST/$USER$rand.pdf");
          } elsif ($PRHOST =~ m#\.#) {

            # Assume a '.' in the host means it's either an IP address or a domain name
            # Print file using lpr
            my $prog = "lpr -S $PRHOST -P $PRNAME $FILENAME2 -o l 2>&1 >NUL";
            if (index($IBEX::OS, 'unix') > -1) {
              my $dest = $PRNAME . '@' . $PRHOST;
              $prog = "lpr.LPRng -Y -h -P $dest $FILENAME2 2>&1 > NUL";
            }
            system $prog;
          } else {

            # Default behavior - email file to user
            require $root . 'root' . $IBEX::DIR . 'lib24.ibx';
            send_mail($USER, $PSITE, time(), _get_prog(), $rand);
          }
        }
      }
    }
  } else {
    return if $COPIES == 0;

    my ($tempfile_fh, $prfile_fh);
    if (!open $tempfile_fh, '>', $FILENAME2) {
      die("IBEX::Print - creating tempfile for '$FILENAME'\n$!");
    }
    binmode $tempfile_fh;

    if ($PRPTYPE eq 'P') {
      if ($PRTRAY ne 'D' && $PRTRAY ne 'M') {
        if ($PRTRAY eq 'C') {
          $TRAYCODE = "0";
        } elsif ($PRTRAY eq 'S') {
          $TRAYCODE = "1";
        } elsif ($PRTRAY eq 'P') {
          $TRAYCODE = "3";
        }
        if (length($TRAYCODE)) {
          $PSTRAYSELECT = '<</DeferredMediaSelection true /MediaPosition ' . $TRAYCODE . '>> setpagedevice' . "\n";
        }
      }
    } elsif ($PRPTYPE ne 'X') {
      print $tempfile_fh esc, "E";
      if ($PRTRAY ne 'D') {
        if ($PRTRAY eq 'M') {
          $TRAYCODE = "8";
        } elsif ($PRTRAY eq 'C') {
          $TRAYCODE = "1";
        } elsif ($PRTRAY eq 'S') {
          $TRAYCODE = "5";
        } elsif ($PRTRAY eq 'P') {
          $TRAYCODE = "4";
        }
        print $tempfile_fh esc, "&l", $TRAYCODE, "H";
      }
    }

    if ($PRPTYPE eq 'P' && $PSTRAYSELECT) {
      print $tempfile_fh $PSTRAYSELECT;
    }

    if (!open $prfile_fh, '<', $FILENAME) {
      die("IBEX::Print - printing '$FILENAME'\n$!");
    }

    binmode $prfile_fh;
    while (<$prfile_fh>) {
      print $tempfile_fh $_;
    }
    close $prfile_fh;

    if ($PRPTYPE eq 'P') {
      print $tempfile_fh eot, "\n";
    } elsif ($PRPTYPE ne 'X') {
      print $tempfile_fh esc, "E\n";
    }
    close $tempfile_fh;

    $FILENAME = $FILENAME2;
    if (!$USEQ) {
      for (my $lup = 0; $lup < $COPIES; $lup++) {
        if ($PRTYPE eq 'W') {
          copy($FILENAME, $PRHOST);
        } elsif ($PRTYPE eq 'P') {
          system "print $FILENAME 2>&1>NUL";
        } else {
          my $prog = "lpr -S $PRHOST -P $PRNAME $FILENAME -o l 2>&1 >NUL";
          if (index($IBEX::OS, 'unix') > -1) {
            my $dest = $PRNAME . '@' . $PRHOST;
            $prog = "lpr.LPRng -Y -h -P$dest $FILENAME 2>&1 > NUL";
          }
          system $prog;
        }
        sleep(1);
      }
      if ($PRDEBUG eq 'Y') {
        my $rfile = reverse $FILENAME;
        if ($rfile =~ /([^\\|\/])([\\|\/].*)/) {
          my $path = reverse $2;
          $rfile = 'printdebug' . $USER;
          unlink $path . $rfile;
          rename $FILENAME, $path . $rfile;
        }
      }
    }    #no queue
  }    #print output
}

## Method: make_ps_head
##
## Purpose: Generate the page header content for a PostScript print
##
## Parameters: 0 - Patient's medical record number
##             1 - Patient's account number
##             2 - Barcode version of medical record number
##             3 - Barcode version of account number
##
## Returns: An array of two items:
##          0 - The page header content
##          1 - The number of lines remaining on the page
sub make_ps_head {
  my ($medrec, $acctnum, $bcodemr, $bcodean) = @_;

  my $page_head;
  my $head_lines = 0;

  # if the barcode site setting is;
  #  empty) output the patient value
  #  '0') don't output a bar code
  #  A value other than '0') output the value
  my $barcode1 = uc(($bcodemr !~ /\S/) ? $medrec  : ($bcodemr eq '0' ? '' : $bcodemr));
  my $barcode2 = uc(($bcodean !~ /\S/) ? $acctnum : ($bcodean eq '0' ? '' : $bcodean));
  ($barcode1, $barcode2) = ($barcode2, $barcode1) if $BCSWAP;

  $barcode1 =~ tr/A-Z0-9//dc;
  $barcode2 =~ tr/A-Z0-9//dc;

  if ($PSBC && ($barcode1 =~ /\S/ || $barcode2 =~ /\S/)) {
    require IBEX::PostScript::Barcode;

    my $startbc = 760;
    if ($barcode1 =~ /\S/) {
      $page_head .= IBEX::PostScript::Barcode::barcode39($lib03_pshoffset + 110, $startbc, $barcode1) . "\n";
    }
    $startbc -= 37;

    if ($barcode2 =~ /\S/) {
      $page_head .= IBEX::PostScript::Barcode::barcode39($lib03_pshoffset + 110, $startbc, $barcode2) . "\n";
    }
  }

  $head_lines = ($PSLOGO || $PSBC) ? 650 : 720;

  $page_head .= join('', @PSLOGO) if $PSLOGO;

  if ($PSHEADING && !$PSLOGO && !$PSBC) {
    my $PSHDCNT = scalar(@PSHEADING);
    if ($PSHDCNT > 4) {
      $head_lines -= ($PSHDCNT - 4) * 10;
    }
  }

  $page_head .= IBEX::PostScript->new()->ps_font_bold(14) . " $lib03_pshoffset $head_lines moveto\n";
  $head_lines -= 18;
  $page_head .= "($lib03_HOSPITAL) show stroke \n";
  $page_head .= "$lib03_pshoffset $head_lines moveto\n ($lib03_TITLE) show stroke \n";
  $head_lines -= 10;
  $page_head .= "$lib03_pshoffset $head_lines 520 2 rectfill\n";
  $head_lines -= 10;
  $page_head .= "$lib03_pshoffset $head_lines moveto\n";
  $head_lines -= 10;

  # Setup print of Name, age, gender, etc.
  if ($PSHEADING) {
    my $topheadingstart = 752;
    my $tophoffset  = 415;
    $page_head .= $lib03_PSNORMB;
    $page_head .= "$tophoffset $topheadingstart moveto\n";
    my $pshc = 0;
    foreach (@PSHEADING) {
      my $font_weight = (++$pshc == 1) ? $lib03_PSBOLD : $lib03_PSNORMB;
      $page_head .= $font_weight;
      $page_head .= '(' . IBEX::PostScript::escape($_) . ') show stroke' . "\n";
      $topheadingstart -= 10;
      $page_head .= "$tophoffset $topheadingstart moveto\n";
    }
  }

  $page_head .= "$lib03_pshoffset $head_lines moveto\n";
  $page_head .= "\n%start body view\n";

  return ($page_head, $head_lines);
}

## Method:  mask_medrec
##
## Purpose: Given a medical record number, "mask" it if necessary based on site
##          setting.  Masking converts all but the last UNMASKED_LENGTH
##          characters in the medrec to MASK_CHARACTER.
##
## Params:  0: Medical record number
##
## Returns: Medical record number scalar, which may or may not be masked.
sub mask_medrec {
  require IBEX::OrgOptions;

  my $mr = shift;
  my $site = $IBEX::AUTH::USER_SITE || $main::SITE || 1;

  unless (exists $mask_medrec{$site}) {
    my $db = IBEX::DB->allocate();
    my $opts = IBEX::OrgOptions->new($db->select_row('SELECT opts FROM org WHERE site=?', $site)->{'opts'});
    $mask_medrec{$site} = $opts->is_YES(IBEX::OrgOptions::MASK_MEDREC());
  }

  if (!$mask_medrec{$site} || length($mr) <= UNMASKED_LENGTH) {
    return $mr;
  } else {
    return (MASK_CHARACTER x (length($mr) - UNMASKED_LENGTH)) . (substr($mr, -UNMASKED_LENGTH()));
  }
}

## Method:  mask_cin
##
## Purpose: Given a Custom insurance number, "mask" it if necessary based on site
##          setting.  Masking converts all but the last UNMASKED_LENGTH
##          characters in the medrec to MASK_CHARACTER.
##
## Params:  0: Custom insurance number
##
## Returns: Custom insurance number scalar, which may or may not be masked.
sub mask_cin {
  require IBEX::OrgOptions;

  my $cin = shift;
  my $site = $IBEX::AUTH::USER_SITE || $main::SITE || 1;

  unless (exists $mask_cin{$site}) {
    my $db = IBEX::DB->allocate();
    my $opts = IBEX::OrgOptions->new($db->select_row('SELECT opts FROM org WHERE site=?', $site)->{'opts'});
    $mask_cin{$site} = $opts->get_option(IBEX::OrgOptions::MASK_CIN());
  }

  if ($mask_cin{$site} eq 'N'  || length($cin) <= UNMASKED_LENGTH) {
    return $cin;
  } elsif ($mask_cin{$site} eq 'Y') {
    return (MASK_CHARACTER x length($cin));
  } elsif ($mask_cin{$site} eq 'M') {
    return (MASK_CHARACTER x (length($cin) - UNMASKED_LENGTH)) . (substr($cin, -UNMASKED_LENGTH()));
  }
}

## Method: pcl2ps
##
## Purpose: Convert PCL output to PostScript
##
## Parameters: 0 - Name of the file that contains the data to be formated and
##                 to be used to store the print output
##             1 - Patient information
##             2 - Info on who prepared the printout
##             3 - Name of the hospital for output in the header
##             4 - The title for the header on the printout
##             5 - The pointer to the hash info in the 'org' table
##             6 - The pointer to the hash info in the 'pat' table
##             7 - The selector used to determine which barcode control
##                 information is used
##
## Returns: None
sub pcl2ps {
  my ($file, $nameline, $prepline, $hospital, $title, $rorg, $rpat, $bc_sel) = @_;

  open my $fh, '<', $file;
  my @lines = <$fh>;
  close($fh);

  open $fh, '>', $file;
  print $fh text2ps(\@lines, $nameline, $prepline, $hospital, $title, $rorg, $rpat, $bc_sel);
  close $fh;
}

## Method: send_mail
##
## Purpose: Send PulseMail messages. This routine was previously "private" and
##          only used by lib03, but its content was duplicated within the Print
##          Queue ($ROOT\link\ibexprt.ibx). After finding a maintenace issue in
##          this approach (astounding!), this routine was made global. The Print
##          Queue calls it in such a way that the wantarray return test is true
##          (because the Print Queue needs the errors for its own logging), so do
##          not change that.
##
## Parameters: 0 - User number
##             1 - Site number
##             2 - Timestamp of print
##             3 - Calling program
##             4 - Document file name
##
## Returns: If requesting an array of return values, returns success flag and
##          the errors stored for the mail object.  If not requesting an array,
##          only returns the success flag.
sub send_mail {
  my %progs = IBEX::PROGRAMS::progs();
  my $USER = shift;
  my $SITE = shift;
  my $prt_time      = shift;
  my $calling_prog  = shift;
  my $internal_link = shift;

  $prt_time = IBEX::Time::site_time( $SITE, $prt_time  );
  my $mess =
    "Your PDF document is ready and can be viewed by clicking the link below.\n" .
    '<A HREF="ibex05.mpex?pdf=1&c=' . $internal_link . '" TARGET="_new">'
    . $progs{ $calling_prog } . ' printed at ' . IBEX::Time::date2str(IBEX::Time::timestamp($prt_time), 0, 1) . '</A>'
    . "\nNote: Acrobat Reader is required and PDF files are removed after seven days.\n";

  my $db = IBEX::DB->allocate();
  my $mailroot = $db->select_row('select mailroot from org where site = ?', $SITE)->{'mailroot'};

  require IBEX::Mail::Internal;

  my $mail = IBEX::Mail::Internal->new({
    'db'       => $db,
    'site'     => $SITE,
    'mailroot' => $mailroot,
  });

  my $success = $mail->send_message({
    'to'      => $USER,
    'subject' => 'PDF Print ' . $progs{ $calling_prog },
    'message' => $mess,
    'from'    => $USER,
  });

  return wantarray ? ($success, $mail->geterrors()) : $success;

}

## Method: text2pcl
##
## Purpose: Convert text into PCL
##
## Parameters:
##   0 - Reference to an array containing lines of text to convert
##   1 - Patient information line
##   2 - Info on who prepared the printout
##   3 - Copyright or site notice information
##   4 - Name of the hospital for output in the header
##   5 - The title for the header of the printout
##   6 - Reference to a hash of additional settings to control the output
##
## User settings options:
##   top_margin
##   bottom_margin
##   left_margin
##   right_margin
##   landscape
##   pitch
##   pcl_width
##   pcl_length
##   no_header (or footer)
##   page_counts
##
## Returns: An array of PCL-formatted text
sub text2pcl {
  my( $text, $patline, $prepline, $notice, $hospital, $title, $settings ) = @_;

  $settings->{'top_margin'}    = exists $settings->{'top_margin'}    ? $settings->{'top_margin'}    : 3;
  $settings->{'bottom_margin'} = exists $settings->{'bottom_margin'} ? $settings->{'bottom_margin'} : 0;
  $settings->{'left_margin'}   = exists $settings->{'left_margin'}   ? $settings->{'left_margin'}   : 4;
  $settings->{'right_margin'}  = exists $settings->{'right_margin'}  ? $settings->{'right_margin'}  : 2;
  $settings->{'landscape'}     = exists $settings->{'landscape'}     ? $settings->{'landscape'}     : 0;
  $settings->{'pitch'}         = exists $settings->{'pitch'}         ? sprintf(PCL_CUST_PITCH,$settings->{'pitch'}) : 0;
  $settings->{'pcl_width'}     = exists $settings->{'pcl_width'}     ? $settings->{'pcl_width'}     : pcl_width();
  $settings->{'pcl_width'}    -= $settings->{'right_margin'} + $settings->{'left_margin'};
  $settings->{'pcl_length'}    = exists $settings->{'pcl_length'}    ? $settings->{'pcl_length'}    : pcl_length();
  $settings->{'pcl_length'}   -= $settings->{'top_margin'} + $settings->{'bottom_margin'};
  $settings->{'footer_height'} = $settings->{'no_header'} ? 0 : 3;
  my $indent = exists $settings->{'left_margin'} ? ( ' ' x $settings->{'left_margin'} ) : '';

  # Adjust the $patline
  # A custom wrap based on text separated by 2 sequential space characters
  $patline =~ s/  +/  /g;
  if ( length $patline > $settings->{'pcl_width'} ) {
    my $part = '';
    my @parts;
    for ( split '  ', $patline ) {
     if ( ( ( length $part ) + ( length $_ ) ) >= $settings->{'pcl_width'} ) {
        push @parts, $part;
        $part = $_;
        $settings->{'pcl_length'}--;
        $settings->{'footer_height'}++;
      } else {
        $part .= '  ' . $_;
      }
    }
    push @parts, $part;
    $patline = join "\n", @parts;
  }

  # Adjust the $notice
  # A normal wrap of the text
  if ( length $notice > $settings->{'pcl_width'} ) {
    $notice = wrap( 'C', $notice, $settings->{'pcl_width'}, 0 );
    my @check = split "\n", $notice;
    $settings->{'pcl_length'} -=  scalar @check  - 1;
    $settings->{'footer_height'} +=  scalar @check - 1;
  }

  if ( $settings->{'page_counts'} ) {
    $prepline .= ( ' ' x ( $settings->{'pcl_width'} - ( length ( $prepline ) + 16 ) ) ) . 'Page ' . esc . 'PC of ' . esc  . 'PT'
  }

  my @textlines;
  my $last_line;
  # only allow 1 blank line between paragraphs
  for my $main_line( @{$text} ) {
    if ( $main_line =~ /\S/ ) {
      for my $sub_line ( split /\n/, $main_line ) {
        push @textlines, $sub_line;
      }
    } else {
      next unless $last_line;
      push @textlines, $main_line;
    }
    $last_line = $main_line;
  }

  # remove trailing blank lines
  while (@textlines && $textlines[-1] !~ /\S/ ) {
    pop @textlines;
  }

  my $wrap = $settings->{'pcl_width'} - ( $settings->{'right_margin'} + $settings->{'left_margin'} );

  my $lastline;
  my $lines;
  my @INFO;
  my ( $do_fixed, @FIXED );
  my ( $do_gray, $gray_indent, $gray_width, @GRAY );
  my $do_bold;
  my $total_pages;

  $title    =~ tr/a-z/A-Z/;
  $hospital =~ tr/a-z/A-Z/;

  push @INFO, $settings->{'pitch'} if ( $settings->{'pitch'} );
  push @INFO, PCL_LANDSCAPE if ( $settings->{'landscape'} );
  push @INFO, _pcl_head( $title, $hospital, \$lines, $settings );

  my $continue_bold;
  foreach my $txt (@textlines) {
    $txt =~ s/\s+$//;    # strip trailing whitespace

    if ( $txt =~ /^\s*\e\(f(\d+)/ ) {       # Contains the number of lines to keep together on a page
      $do_fixed = $1 if $1 < $settings->{'pcl_length'};
      next;
    }

    if ( $txt =~ /^\s*\e\(g(\d+)-(\d+)-(\d+)/ ) { # Definitions for fixed gray lines
      $do_gray = $1;
      $gray_indent = $2;
      $gray_width = $3;
      next;
    }

    my $do_wrap = 1;
    if ( $txt =~ s/\e<NOWRAP>// ) {
      $do_wrap = 0;
    }

    if ( $txt =~ /\s*\e<NEWPAGE-(.+)>/ ) {
      $title = $1;
      push @INFO,
        _pcl_eop( $patline, $prepline, $notice, $lines, $settings ),
        _pcl_head( $title, $hospital, \$lines, $settings );
      $total_pages++;
      next;
    }

    next if $txt =~ /<RECTANGLE>/;      # rectangle not currently handled in PCL

    my $centered;
    if ( $txt =~ s/\e<CENTER>// ) {
      # only works on a single line when not in gray or fixed area
      $centered = 1;
    }

    if ( $txt =~ s/\e?<PB>//ig ) {  # force the line to be bold
      $do_bold = 1;
      # remove any word bold/unbold markers that would improperly stop the bold of the whole paragraph
      $txt =~ s!\e?</?B>!!ig;
      $txt =~ s!\e\(s[01]B!!g;
    }

    # translate the text2.. bold/unbold and underline to the PCL bold/unbold notation
    # This allows users to have bold output within their text output.
    $txt =~ s/\e?<B>/\e(s1B/g;
    $txt =~ s/\e?<\/B>/\e(s0B/g;

    $txt =~ s/\e?<U>/\e&d0D/ig;
    $txt =~ s/\e?<\/U>/\e&d@/ig;

    my @line_info;
    if ( $lastline !~ /\S/ && $txt !~ /\S/ ) { # only allow 1 empty line in a row
      if ( $do_fixed || $do_gray ) {
        $do_fixed-- if $do_fixed;
        $do_gray-- if $do_gray;
        next if $do_fixed || $do_gray; # there is still more to make fixed or gray
      } else {
        next;
      }
    } else {
      # wrap the info without the control information on the line
      if ( $do_wrap && length $txt > $settings->{'pcl_length'} && !$settings->{'landscape'} ) {
        @line_info = split "\n", wrap( 'C', $txt, $wrap, 0 );
      } else {
        @line_info = ( $txt );
      }
    }
    $lastline = $txt;

    if ( $do_bold ) { # entire line bolding;
      foreach ( @line_info  ) {
        $_ = bold . $_ . norm;
      }
      $do_bold = 0;
    }

    if ( $do_gray ) {
      $do_gray--;
      if ( $do_fixed ) {
        # when doing gray in a fixed section include the gray in the fixed sction
        $line_info[0] = bold . $line_info[0] if $continue_bold;
        $continue_bold = 0;
        push @GRAY, @line_info;
        @line_info = ();
        if ( $do_gray == 0 ) {
          # push the gray tag and lines onto the fixed info
          $GRAY[0] = _pcl_gray ( $gray_indent, $gray_width, scalar @GRAY ) . $GRAY[0];
          push @FIXED, @GRAY;
          @GRAY=();
        }

      } elsif ( @GRAY + @line_info  >= $settings->{'pcl_length'} ) {
        # output the gray lines if the current gray input excedes the page size
        while ( @line_info ) {
          $line_info[0] = bold . $line_info[0] if $continue_bold;
          $continue_bold = 0;
          push @GRAY, shift @line_info;
          if ( ( $lines + @GRAY ) >= $settings->{'pcl_length'} ) {
            $GRAY[0] = _pcl_gray ( $gray_indent, $gray_width, scalar @GRAY ) . $GRAY[0];
            push @INFO, map { $indent . $_ . "\n" } @GRAY;
            $continue_bold = _pcl_bold_check ( $continue_bold, @GRAY );
            @GRAY = ();
            push @INFO, map { $indent . $_ . "\n" } @GRAY,
              _pcl_eop( $patline, $prepline, $notice, $lines, $settings ),
              _pcl_head( $title, $hospital, \$lines, $settings );
            $total_pages++;
          }
        }
        if ( @GRAY ) {
          $GRAY[0] = _pcl_gray ( $gray_indent, $gray_width, scalar @GRAY ) . $GRAY[0];
          push @INFO, map { $indent . $_ . "\n" } @GRAY,
          $continue_bold = _pcl_bold_check ( $continue_bold, @GRAY );
          @GRAY = ();
        }

      } elsif ( $do_gray == 0 ) { # the last gray and it will fit on the page
        $line_info[0] = bold . $line_info[0] if $continue_bold;
        $continue_bold = 0;
        push @GRAY, @line_info;
        @line_info = ();
        $lines += @GRAY;
        $GRAY[0] = _pcl_gray ( $gray_indent, $gray_width, scalar @GRAY ) . $GRAY[0];
        $continue_bold = _pcl_bold_check ( $continue_bold, @GRAY );
        push @INFO, map { $indent . $_ . "\n" } @GRAY;
        @GRAY = ();

      } else {
        # There is more gray input in the next paragraph
        # add the current gray info to the info already collected
        $line_info[0] = bold . $line_info[0] if $continue_bold;
        $continue_bold = 0;
        push @GRAY, @line_info;
        @line_info = ();
      }
    }

    if ( $do_fixed ) {
      # text that must fit on a page may wrap to more lines than identified.
      # make sure that the results of everything gathered will fit.
      $do_fixed--;
      $line_info[0] = bold . $line_info[0] if $continue_bold;
      $continue_bold = 0;
      push @FIXED, @line_info;
      @line_info = ();
      if ( $do_fixed == 0 ) {
        if ( $lines + @FIXED >= $settings->{'pcl_length'} ) {
          push @INFO,
            _pcl_eop( $patline, $prepline, $notice, $lines, $settings ),
            _pcl_head( $title, $hospital, \$lines, $settings );
          $total_pages++;
        }
        foreach ( @FIXED ) {
          if ( $lines >= $settings->{'pcl_length'} ) {
            push @INFO,
              _pcl_eop( $patline, $prepline, $notice, $lines, $settings ),
              _pcl_head( $title, $hospital, \$lines, $settings );
            $total_pages++;
          }
          $continue_bold = _pcl_bold_check ( $continue_bold, $_ );
          push @INFO, $indent . $_ . "\n";
          $lines++;
        }
        @FIXED = ();
      }
    }

    $line_info[0] = bold . $line_info[0] if $continue_bold;
    $continue_bold = 0;
    foreach ( @line_info ) {
      if ( $centered ) {
        my $txt = $_;
        $txt =~ s!\e\(s[01]B!!g;
        $_ = ( ' ' x ( ( $settings->{'pcl_length'} - length $txt ) / 2 ) ) . $_;
      }
      $centered = 0;
      if ( $lines >= $settings->{'pcl_length'} ) {
        push @INFO,
          _pcl_eop( $patline, $prepline, $notice, $lines, $settings ),
          _pcl_head( $title, $hospital, \$lines, $settings );
        $total_pages++;
      }
      $continue_bold = _pcl_bold_check ( $continue_bold, $_ );
      push @INFO, $indent . $_ . "\n";
      $lines++;
    }
  }

  push @INFO, _pcl_eop( $patline, $prepline, $notice, $lines, $settings );
  $total_pages++;

  if ( $settings->{'page_counts'} ) {
    my $page = 1;
    for ( @INFO ) {
      if ( $_ =~ s/\ePC/$page/ ) {
         $page++;
         $_ =~ s/\ePT/$total_pages/;
      }
    }
  }

  return @INFO;
}

## Method: text2ps
##
## Purpose: Convert text into PostScript
##
## Parameters: 0 - Pointer to an array of the text to format for output
##             1 - Patient information
##             2 - Info on who prepared the printout
##             3 - Name of the hospital for output in the header
##             4 - The title for the header on the printout
##             5 - The pointer to the hash info in the 'org' table
##             6 - The pointer to the hash info in the 'pat' table
##             7 - The selector used to determine which barcode control
##                 information is used
##
## Returns: An array of PostScript-formatted text
sub text2ps {
  my ($lines, $nameline, $prepline, $hospital, $title, $org, $pat, $bc_sel) = @_;

  my $SITE = $IBEX::AUTH::USER_SITE || $pat->{'site'} || $main::SITE;
  $COPYWRIGHT = $main::COPYWRIGHT || '';

  ## clear out %HEADINGS so we don't show the wrong patient data when getting doing
  ## doing multiple patients in a calling program
  %HEADINGS = ();

  # get the file name for the DCI fixed font
  my ($ibex_prog) = substr((caller)[1], -10);

  my @newlines;
  my $last_line;
  # only allow 1 blank line between paragraphs
  for my $main_line( @{$lines} ) {
    if ( $main_line =~ /\S/ ) {
      for my $sub_line ( split /\n/, $main_line ) {
        push @newlines, $sub_line;
      }
    } else {
      next unless $last_line;
      push @newlines, $main_line;
    }
    $last_line = $main_line;
  }
  # remove trailing blank lines
  while (@newlines && $newlines[-1] !~ /\S/ ) {
    pop @newlines;
  }

  my $ROOT = $org->{'root'};
  $PSLOGO = substr($org->{'opts'}, 64,  1) eq 'Y' && -e $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'pslogo.ps';
  $PSBC   = substr($org->{'opts'}, 80,  1) eq 'Y';
  $BCSWAP = substr($org->{'opts'}, 129, 1) eq 'Y';

  my $ps_obj     = IBEX::PostScript->new();
  $lib03_PSBOLD  = $ps_obj->ps_font_bold(10);
  $lib03_PSNORMB = $ps_obj->ps_font(10);
  $lib03_PSNORMS = $ps_obj->ps_font(8);
  my $underline = $ps_obj->ps_underline();

  my $startingHEAD = 740;
  $lib03_LPP       = ($PSLOGO || $PSBC) ? ($startingHEAD - 70) : $startingHEAD;
  $lib03_PSLINES   = $lib03_LPP;
  $lib03_pshoffset = 40;

  my @barcod = split(/\|/, $org->{'barcode'});
  my ($bcodemr, $bcodean) = split(/:/, $barcod[$bc_sel]);
  my $medrec  = $pat->{'medrec'};
  my $acctnum = $pat->{'acctnum'};

  my $line2ps = sub {
    my ($text_out, $do_bold, $ps_lines) = @_;
    my $psout;

    # Start a new page when at the end of the print area,
    # and set the start location of the line
    $psout .= _incL($medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES);
    $psout .= "\n" . '% before show ' . ${$ps_lines} . "\n";

    if ($do_bold) {
      $psout .= "$lib03_PSBOLD\n";
    }

    my $esc_found = substr($text_out, 0, 1) eq esc();
    for my $text_part (split(esc, $text_out)) {
      my $ps_cmd = 'show';
      if ($esc_found) {
        if ( $text_part =~ s/^\(s0B// ) {
          $psout .= "$lib03_PSNORMB\n";
        }
        elsif ( $text_part =~ s/^\(s1B// ) {
          $psout .= "$lib03_PSBOLD\n";
        }
        elsif ( $text_part =~ s/^&d0D// ) {
          $ps_cmd = $underline;
        }
        elsif ( $text_part =~ s/^&d@// ) {
          ## If there's a closing underline, just print an empty space (which appears after the close)
          $text_part = ' ';
        }
        else {
          $text_part = esc . $text_part if $text_part;
        }
      }
      $esc_found = 1;
      $psout .= '(' . IBEX::PostScript::escape($text_part) . ") $ps_cmd\n" if $text_part;
    }

    if ($do_bold) {
      $psout .= "$lib03_PSNORMB\n";
    }

    return $psout;
  };

  # The smallest proportional size is 100 ('|')
  # The wider characters will show a size greater than 100
  my @PCL2PS = ();

  # This hash could be loaded from a database table for localization or custom font purposes
  my %WIDTH_PROPORTION = (
    ' ' => 110,
    'a' => 247,
    'b' => 247,
    'c' => 225,
    'd' => 247,
    'e' => 247,
    'f' => 125,
    'g' => 247,
    'h' => 247,
    'i' => 100,
    'j' => 100,
    'k' => 225,
    'l' => 100,
    'm' => 370,
    'n' => 247,
    'o' => 247,
    'p' => 247,
    'q' => 247,
    'r' => 150,
    's' => 225,
    't' => 125,
    'u' => 247,
    'v' => 225,
    'w' => 322,
    'x' => 225,
    'y' => 225,
    'z' => 225,

    'A' => 301,
    'B' => 301,
    'C' => 321,
    'D' => 321,
    'E' => 301,
    'F' => 275,
    'G' => 346,
    'H' => 322,
    'I' => 125,
    'J' => 225,
    'K' => 300,
    'L' => 251,
    'M' => 369,
    'N' => 322,
    'O' => 346,
    'P' => 301,
    'Q' => 346,
    'R' => 322,
    'S' => 301,
    'T' => 275,
    'U' => 322,
    'V' => 301,
    'W' => 416,
    'X' => 301,
    'Y' => 301,
    'Z' => 275,

    '1' => 247,
    '2' => 247,
    '3' => 247,
    '4' => 247,
    '5' => 247,
    '6' => 247,
    '7' => 247,
    '8' => 247,
    '9' => 247,
    '0' => 247,
    '!' => 125,
    '@' => 450,
    '$' => 251,
    '%' => 395,
    '^' => 213,
    '&' => 307,
    '*' => 177,
    '(' => 150,
    ')' => 150,

    '`'  => 100,
    '~'  => 261,
    '-'  => 261,
    '_'  => 249,
    '='  => 261,
    '+'  => 261,
    '|'  => 100,
    ';'  => 125,
    '"'  => 161,
    "'"  => 100,
    '['  => 125,
    ']'  => 125,
    '{'  => 150,
    '}'  => 150,
    '<'  => 261,
    '>'  => 261,
    ','  => 124,
    '.'  => 125,
    '/'  => 125,
    '?'  => 251,
    "\#" => 251,
    "\\" => 125,
    "\|" => 117
  );
  my $biggest       = 0;
  my $default_width = $WIDTH_PROPORTION{'a'};    # a median width character
  foreach (keys %WIDTH_PROPORTION) {
    $biggest = $WIDTH_PROPORTION{$_}
      if $WIDTH_PROPORTION{$_} > $biggest;
    }
  my $WIDTH_CHARS = int(WIDTH_UNITS / $biggest);
  $PSHEADING = 0 if $pat->{'lname'};

  my $font       = '';
  my $fixed_font = '';
  my $base_width = WIDTH_UNITS;
  if (substr($org->{'opts'}, 96, 1) eq 'F' && $ibex_prog eq 'ibex94.ibx') {
    $font       = $ps_obj->ps_font();
    $fixed_font = "/Courier-ISO findfont 10 scalefont setfont";
    $base_width = FIXED_WIDTH_UNITS;
    %WIDTH_PROPORTION = ();
    $default_width = 190;
  }

  if (substr($org->{'opts'}, 63, 1) eq 'T' && $pat->{'ibex'}) {
    require IBEX::Patient;
    require IBEX::SitePreferences;
    my $db  = IBEX::DB->create();

    my $gender_system = IBEX::SitePreferences->new($db, $SITE)->get(IBEX::SitePreferences::ORG_PREFERENCES())->{'gender_system'};
    my $gender_system_label = IBEX::SitePreferences::GENDER_SYSTEM_TABLE()->{$gender_system};
    my $patient = IBEX::Patient->new({ 'ibex' => $pat, 'site' => $org });

    my $patname;
    if ($pat->{'fullname'}) {
      $patname = $pat->{'fullname'};
      $patname =~ tr/ / /s;
    } else {
      $patname = $patient->get_name({'truncate' => 1});
    }
    my $weight;
    $weight  = '  Wt: ' . $patient->get_weight() if $pat->{'weight'};
    $weight .= '  Ht: ' . $patient->get_height() if $pat->{'height'};

    my ($dob, %init);
    if ($pat->{'dob'} =~ /\S/) {
      $dob = IBEX::Time::date2str($pat->{'dob'}, 1);
    }
    if ($pat->{'doctor'} || $pat->{'primarynurse'}) {
      my $sql = "SELECT num,init FROM drs WHERE num IN ($pat->{'doctor'},$pat->{'primarynurse'})";
      while (my $res = $db->select_rows($sql)) {
        $init{ $res->{'num'} } = $res->{'init'};
      }
      $db->close;
    }
    $PSHEADING = 1;
    @PSHEADING = ();
    push @PSHEADING, 'Name: ' . $patname;
    push @PSHEADING, 'Age: ' . $patient->get_age(1) . ' ' . 'DOB: ' . $dob;
    push @PSHEADING, "$gender_system_label: " . $patient->get_gender() . $weight;
    push @PSHEADING, 'MedRec: ' . IBEX::Print::mask_medrec($pat->{'medrec'});
    push @PSHEADING, 'AcctNum: ' . $pat->{'acctnum'} if $pat->{'acctnum'};
    if (substr($org->{'opts'}, 61, 1) eq 'Y' && $org->{'custom_insurance_id_label'}) {
        push @PSHEADING, $org->{'custom_insurance_short_label'} .': '. IBEX::Print::mask_cin($pat->{'custom_insurance_id'});
    }
    push @PSHEADING, 'Attending: ' . $init{ $pat->{'doctor'} } if $pat->{'doctor'};
    push @PSHEADING, 'Primary RN: ' . $init{ $pat->{'primarynurse'} } if $pat->{'primarynurse'};
    if ($pat->{'dept'} =~ /\S/ || $pat->{'ward'} =~ /\S/ || $pat->{'bed'} =~ /\S/) {
      push @PSHEADING, 'Bed: ' . join(' ', @{$pat}{'dept','ward','bed'});
    }
  }

  $prepline =~ s/^\s+//g;
  $prepline =~ s/\s+$//g;
  $lib03_PAGES = 1;
  $lib03_PREP  = $prepline;
  $COPYWRIGHT =~ s/^\s+//;
  $nameline   =~ s/^\s+//;
  $lib03_NAME     = $nameline;
  $lib03_TITLE    = $title;
  $lib03_HOSPITAL = uc($hospital);

  if ($PSLOGO) {
    if (open my $logo_fh, '<', $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'pslogo.ps') {
      while (<$logo_fh>) { push @PSLOGO, $_; }
      close($logo_fh);
    }
  }

  my $head = _ps_head($medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES);
  my $fixed;
  my @FIXED;
  my @DOBOLD;
  push @PCL2PS, "%%BeginDocument\n";
  push @PCL2PS, $ps_obj->ps_start();
  push @PCL2PS, $head, "$lib03_PSNORMB $lib03_pshoffset $lib03_PSLINES moveto\n";
  my $PSOUT   = '';
  my $PREV    = '';
  my $NEWPAGE = 1;

  # Calculate the printed width without bolding/unbolding chars
  my $ps_width = sub {
    my $text = shift;
    my $text_width = 0;
    my $esc_skip = 0;
    my $end = ( length $text ) - 1;
    for my $char_sel ( 0 .. $end ) {
      if ( $esc_skip ) {
        $esc_skip--;
        next;
      }
      if ( substr( $text, $char_sel, 1) eq esc ) {
        # only bold/unbold will be escaped at this point
        $esc_skip = 4;
        next;
      }
      $text_width += $WIDTH_PROPORTION{ substr( $text, $char_sel, 1 ) } || $default_width;
    }
    return $text_width;
  };

  foreach (@newlines) {
    if (/^\s*\e\(f(\d+)/) {    # Contains the number of lines to keep together on a page
      $fixed = $1 + 1;         # When the value reaches 1, we are done.......
      next;
    }

    # the amount of indent on each wrapped line is based on the number of spaces at the start of the line.
    my $indent = /(^\s+)\S/ ? $1 : '';
    my $indent_width = 0;
    foreach (1 .. length $indent) {
      $indent_width += $WIDTH_PROPORTION{ substr($indent, $_ - 1, 1) } || $default_width;
    }
    $indent_width = $base_width / 3 if $indent_width > $base_width / 3;
    my $check_width = $base_width - $indent_width;
    # Strip leading blanks
    s/^\s+//g;

    # make the entire paragraph of text bold
    my $do_bold = 0;
    if ( s/<PB>// ) {
       $do_bold = 1;
      # remove any word bold/unbold markers that would improperly stop the bold of the whole paragraph
      s!\e?</?B>!!ig;
      s!\e\(s[01]B!!g;
    }

    # translate the text2.. bold/unbold and underline to the PCL bold/unbold notation
    # This allows users to have bold output within their text output.
    s/\e?<B>/\e(s1B/g;
    s/\e?<\/B>/\e(s0B/g;

    s/\e?<U>/\e&d0D/ig;
    s/\e?<\/U>/\e&d@/ig;

    if (/^\s*\e<NEWPAGE-(.+)>/) {
      $lib03_TITLE = $1;
      next if $NEWPAGE;
      $NEWPAGE = 1;
      $PSOUT .= _ps_eop(1, 1, $medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES, \$lib03_LPP);
    } elsif (/^\s*\e<NEWPAGE>/) {
      next if $NEWPAGE;
      $NEWPAGE = 1;
      $PSOUT .= _ps_eop(1, 1, $medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES, \$lib03_LPP);
    } elsif (/<RECTANGLE>/) {
      $PSOUT .= _incL($medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES);
      $PSOUT .= "$lib03_pshoffset $lib03_PSLINES 520 2 rectfill\n";
    } else {
      $NEWPAGE = 0 if /\S/;
      $fixed-- if $fixed > 1;

      # Only allow single blank lines when not in a fixed tesc section. Strip extras.
      next if $PREV !~ /\S/ && $_ !~ /\S/ && $fixed == 0;

      $PREV = $_;
      my $line = $_;
      my $text_out;
      if (&$ps_width($line) <= $check_width) {
        $text_out = $line;
      } else {
        my $text_width = 0;
        foreach my $word (split /\s/, $line) {
          my $word_width = &$ps_width ( $word );
          if ( $text_width + $word_width < $check_width ) {
            if ( $text_width ) {
              $text_out .= ' ';
              $word_width += ( $WIDTH_PROPORTION{' '} || $default_width );
            }
            $text_out .= $word;
            $text_width += $word_width;
          } else {
            while ( $word ) {
              my $more_word;
              if ( $word_width >= $check_width ) {
                # This provides quick approximation due to the nature of non-fixed width
                my $char_len = my $offset = int ( ( length $word ) / 2 );
                while ( $offset ) {
                  $offset = int ( $offset / 2 );
                  my $word_width = &$ps_width ( substr ( $word, 0, $char_len ) );
                  if ( $word_width > $check_width ) {
                    $char_len -= $offset;
                  } elsif ( $word_width < $check_width ) {
                    $char_len += $offset;
                  }
                }
                # Get the closest fit possible that is less than the check width
                while ( &$ps_width ( substr ( $word, 0, $char_len ) ) < $check_width ) {
                  $char_len++;
                }
                while ( &$ps_width ( substr ( $word, 0, $char_len ) ) > $check_width ) {
                  $char_len--;
                }
                # prepare for the continuation
                $more_word  = substr ( $word, $char_len );
                $word       = substr ( $word, 0, $char_len );
                $word_width = &$ps_width ( $more_word );
              }
              if ( $fixed == 0 ) {
                ###   Prints body of text   ###
                $PSOUT .= "$fixed_font\n" if $fixed_font;
                $PSOUT .= &$line2ps($indent . $text_out, $do_bold, \$lib03_PSLINES);
                $PSOUT .= "$font\n" if $font;
              } else {
                push @FIXED,  $text_out;
                push @DOBOLD, $do_bold;
              }
              $text_out   = $word;
              $text_width = $indent_width + $word_width;
              $word = $more_word;
            }
          }
        }
      }

      if ($fixed == 0) {
        ###   Prints out section titles   ###
        $PSOUT .= "$fixed_font\n" if $fixed_font;
        $PSOUT .= &$line2ps($indent . $text_out, $do_bold, \$lib03_PSLINES);
        $PSOUT .= "$font\n" if $font;
      } else {
        push @FIXED,  $text_out;
        push @DOBOLD, $do_bold;
      }

      # The gathering of the wrapped lines is complete.
      if ($fixed == 1) {
        # If the lines will not fit on the page, place them on the following
        # page, then output the gathered lines
        if ($lib03_PSLINES - (ps_lineheight * scalar @FIXED) <= 70) {
          $PSOUT .= _ps_eop(1, 1, $medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES, \$lib03_LPP);
        }
        $PSOUT .= &$line2ps($indent . $text_out, shift @DOBOLD, \$lib03_PSLINES) foreach (@FIXED);

        # force the end of the gathering of page fixed text
        $fixed  = 0;
        @FIXED  = ();
        @DOBOLD = ();
      }
    }

    # Physician info such as Treated by, Followup, and Medical Instructions title
    if ($fixed > 0 && @FIXED) {
      # If the lines will not fit on the page, place them on the following
      # page, then output the gathered lines
      if ($lib03_PSLINES - (ps_lineheight * scalar @FIXED) <= 70) {
        $PSOUT .= _ps_eop(1, 1, $medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES, \$lib03_LPP);
      }
      $PSOUT .= &$line2ps($_, shift @DOBOLD, \$lib03_PSLINES) foreach (@FIXED);
      $fixed  = 0;
      @FIXED  = ();
      @DOBOLD = ();
    }
  }

  foreach (@PCL2PS, $PSOUT) {
    s/~~TOTPAGES~~/$lib03_PAGES/go;
  }
  push @PCL2PS, $PSOUT;
  push @PCL2PS, '', _ps_eop(undef, undef, $medrec, $acctnum, $bcodemr, $bcodean, \$lib03_PSLINES, \$lib03_LPP);
  push @PCL2PS, "\nshowpage\n";
  push @PCL2PS, "%%EndDocument\n";

  return @PCL2PS;
}

## Method: wrap
##
## Purpose: Wrap text to fit into a defined column width
##
## Parameters: 0 - Printout type
##             1 - Input text
##             2 - (Optional) wrapping length (defaults to 60)
##             3 - (Optional) indentation length
##
## Returns: The wrapped text
sub wrap {
  my ($ptype, $line, $len, $indentlen) = @_;

  # PostScript is wrapped for call to 'pcl2ps' which is obsolete (should use text2ps)
  return ( ( ' ' x $indentlen ) . $line ) if $ptype eq 'P';

  # provide a default wrap length when a value is not supplied
  $len ||= 60;

  # determine a paragraph indent by the number of leading spaces
  my $new_line = '';
  my $indent = length( $line =~ /(^\s+)\S/ ? $1 : '' );
  $line = substr $line, $indent;
  # don't allow an indent of more than 1/3 the wrap width
  $indent = int ( $len / 3 ) if $indent > int ( $len / 3 );
  # calculate the new wrap width for text after the indent
  $len -= $indent;

  $indentlen += $indent;
  my $char_indent = $indentlen ? (' ' x $indentlen) : '';
  my $base_len = 0;
  for my $word ( split ' ', $line ) {
    $base_len++ if $base_len;
    my $base_word = $word;
    $base_word =~ s/\e\(s[01]B//g; # strip bold/unbold
    while ( $base_len + length $base_word > $len ) {
      if ( $base_len ) {
        # end the current line of text
        $new_line .= "\n";
        $base_len = 0;
      } else {
        # the word won't fit on the line by itself
        # we have to assume that long text is user input with no bold/unbold escapes
        while ( length $base_word > $len ) {
          $new_line .= $char_indent . substr ( $base_word, 0, $len ) . "\n";
          $word = $base_word = substr $base_word, $len;
          $base_len = length $word;
        }
      }
    }
    # the word will fit on the line
    $new_line .= $base_len ? ' ' : $char_indent;
    $base_len += length $base_word;
    $new_line .= $word; # retain bold/unbold
  }
  return ($new_line . "\n" );
}

## Method: _get_prog
##
## Purpose: Determine the calling file name, without the file extension
##
## Parameters: None
##
## Returns: The calling file
sub _get_prog {
  my $slash = rindex($0, '\\');
  if ($slash == -1) { $slash = rindex($0, '/'); }
  if ($slash == -1) { $slash = $0; }
  else              { $slash = substr($0, $slash + 1); }
  $slash =~ s/\.ibx//;
  $slash =~ s/\.mpex//;

  return $slash;
}

## Method: _incL
##
## Purpose: Include some information at the bottom of each page of the printout
##
## Parameters: 0 - Patient's medical record number
##             1 - Patient's account number
##             2 - Barcode version of medical record number
##             3 - Barcode version of account number
##             4 - Reference to the number of lines already printed
##
## Returns: The information to include, formatted in PostScript
sub _incL {
  my ($medrec, $acctnum, $bcodemr, $bcodean, $ps_lines) = @_;

  ${$ps_lines} -= 12;
  my $eop;

  if (${$ps_lines} <= 70) {
    $eop = _ps_eop(1, 1, $medrec, $acctnum, $bcodemr, $bcodean, $ps_lines, \$lib03_LPP);
  }

  return (" $eop \n $lib03_pshoffset ${$ps_lines} moveto %_incL\n");
}

## Method: _pcl_bold_check
##
## Purpose: Track bold/unbold escape sequences for pagebreaks
##
## Parameters: 0 - current status
##             1..n - list of lines to check
##
## Returns: return last bold(1)/unbold(0) if one exists in the text lines or the last known state
sub _pcl_bold_check {
  my $current_state = shift;
  for ( @_ ) {
    my $last_bold   = rindex ( $_, esc.'(s1B' );
    my $last_unbold = rindex ( $_, esc.'(s0B' );
    next if $last_bold < 0 && $last_unbold < 0;
    $current_state = ( $last_bold > $last_unbold );
  }
  return $current_state;
}

## Method: _pcl_eop
##
## Purpose: Do the end-of-page content for a PCL document
##
## Parameters: 0 - Patient information line
##             1 - Preparing user information line
##             2 - Copyright information
##             3 - Number of lines printed
##
## Returns: The end-of-page content, formatted in PCL
sub _pcl_eop {
  my( $patline, $prepline, $notice, $lines, $settings ) = @_;
  return ('') if $settings->{'no_header'};

  return (
    "\n" x ( $settings->{'pcl_length'} - $lines ) . "\n"    ## Move the text line to where the box will be
      . _pcl_gray( 0, 2400, $settings->{'footer_height'} ) . bold .
      join( "\n", map { ' ' x ( ( $settings->{'pcl_width'} - length $_ ) / 2 ) . $_ } split /\n/, $patline ) . "\n" .
      ( ' ' x ( ( $settings->{'pcl_width'} - length $prepline ) / 2 ) ) . $prepline . "\n" .
      join( "\n", map { ' ' x ( ( $settings->{'pcl_width'} - length $_ ) / 2 ) . $_ } split "\n", $notice ) . norm . ff
  );
}


## Method: _pcl_gray
##
## Purpose: Generate the gray filled box
##
## Parameters: 0 - indent in em(s)
##             1 - width in em(s)
##             2 - Hieght in printer rows
##
## Returns: The header content, formatted in PCL
sub _pcl_gray {
  my ( $indent, $width, $height ) = @_;
  return (
      esc . '&a-1R' . esc . '&a+25V'             # vertical position to cover the current row
    . esc . '*p+' . $indent . 'X'                # horizontal indent
    . esc . '*c' . $width . 'A'                  # width of the row of cells for gray
    . esc . '*c'. ( ( 50 * $height ) + 2 ) . 'B' # height of cells after wrapping
    . esc . '*c15G'  . esc . '*c2P'              # shade of gray %, output the fill
    . esc . '*p-' . $indent . 'X'                # remove horizontal indent
    . esc . '&a-25V' . esc . '&a+1R'
  );
}

## Method: _pcl_head
##
## Purpose: Do the header content for a PCL document
##
## Parameters: 0 - Document title
##             1 - Hospital name
##             2 - Reference to the number of lines already printed
##
## Returns: The header content, formatted in PCL
sub _pcl_head {
  my ($title, $hospital, $lines, $settings) = @_;

  ${$lines} = $settings->{'top_margin'};
  return ( ( "\n" x $settings->{'top_margin'} ) || '' ) if $settings->{'no_header'};

  ${$lines} += 3;    # The number of lines output by the returned information
  return ( ( ( "\n" x $settings->{'top_margin'} ) || '' )
    . (' ' x (($settings->{'pcl_width'} - length($hospital)) / 2)) . bold . uc($hospital) . norm . "\n"
    . (' ' x (($settings->{'pcl_width'} - length($title)) / 2)) . bold . uc($title) . norm . "\n\n"
  );
}

## Method: _ps_eop
##
## Purpose: Do the end-of-page content for a PostScript document
##
## Parameters: 0 - (Optional) page number. Defaults to $lib03_PAGES
##             1 - Flag to print a horizontal line
##             2 - Patient's medical record number
##             3 - Patient's account number
##             4 - Barcode version of medical record number
##             5 - Barcode version of account number
##             6 - Reference to the number of lines already printed
##
## Returns: The end-of-page content, formatted in PostScript
sub _ps_eop {
  my ($page, $line, $medrec, $acctnum, $bcodemr, $bcodean, $ps_lines) = @_;

  $lib03_PAGES++;

  my $cw = 119 - (length($COPYWRIGHT) * .72);
  $cw = ' ' x $cw;

  my $n = 119 - (length($lib03_NAME) * .72);
  $n = ' ' x $n;

  my $prep = 119 - (length($lib03_PREP) * .75);
  $prep = ' ' x $prep;

  my $rectstart = 20;
  my $rectheight = ($PSHEADING) ? 30 : 40;

  my $prchart = "\n%stop body view\n";
  $prchart .= "$lib03_pshoffset $rectstart 520 $rectheight rectstroke \n$lib03_PSNORMS\n";
  $rectstart += 28;
  $prchart .= "30 $rectstart moveto\n";
  $rectstart -= 10;

  $prchart .= "($n$lib03_NAME) show stroke\n" if !$PSHEADING;

  $prchart .= "30 $rectstart moveto\n";
  $rectstart -= 10;

  my $totpages = (!$page) ? ($lib03_PAGES - 1) : '~~TOTPAGES~~';

  $prchart .= "($prep$lib03_PREP " . ($lib03_PAGES - 1) . " of " . $totpages . ") show stroke\n";
  $prchart .= "30 $rectstart moveto\n";
  $rectstart -= 10;
  $prchart .= "($cw$COPYWRIGHT) show stroke\n";

  my $ps_head = _ps_head($medrec, $acctnum, $bcodemr, $bcodean, $ps_lines);

  $prchart .= "\nclosepath\nshowpage\n$ps_head\n$lib03_PSNORMB\n" if $line;

  return $prchart;
}

## Method: _ps_head
##
## Purpose: Do the header content for a PostScript document
##
## Parameters: 0 - Patient's medical record number
##             1 - Patient's account number
##             2 - Barcode version of medical record number
##             3 - Barcode version of account number
##             4 - Reference to the number of lines already printed
##
## Returns: The header content, formatted in PostScript
sub _ps_head {
  my ($medrec, $acctnum, $bcodemr, $bcodean, $ps_lines) = @_;

  my $page_head = '%%Page: ' . $lib03_PAGES . ' ~~TOTPAGES~~' . "\n\n";

  unless(exists $HEADINGS{$lib03_TITLE}) {
    $HEADINGS{$lib03_TITLE} = [make_ps_head($medrec, $acctnum, $bcodemr, $bcodean)];
  }
  my ($HEAD, $HEAD_lines) = @{$HEADINGS{$lib03_TITLE}};

  ${$ps_lines} = $HEAD_lines;
  return $page_head . $HEAD;
}

1;
