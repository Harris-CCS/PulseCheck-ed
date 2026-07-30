use strict;

## Package: IBEX::PDF
##
## Purpose: Handles displaying and writing pdf files.
##
## Methods: display_pdf
##          pdf_to_ps
##          write_base64_pdf
##          _gs_call
##
## Tests: IBEX_PDF.t
package IBEX::PDF;

use IBEX::AUTH;
use MIME::Base64;

use constant {PDF        => 'pdfwrite',
              POSTSCRIPT => 'ps2write',
             };

## Method: display_pdf - takes a pdf file and outputs it
##
## Purpose: Opens a pdf file and displays it.
##
## Parameters: 0+ - a list of the locations of the pdf files to display
##
## Return: 1 if all of the files are successfully opened and displayed, 0 otherwise
sub display_pdf {
  my @files = @_;

  return unless @files;

  print 'Content-type: application/pdf', "\n\n";

  my $worked = 1;
  foreach my $file (@files) {
    if ( open my $pdfh, $file ) {
      binmode $pdfh;
      local $/ = undef;
      my $pdf = <$pdfh>;
      close $pdfh;
      binmode STDOUT;
      print $pdf;
    }
    else {
      $worked = 0;
    }
  }

  return $worked;
}

## Method: pdf_to_ps
##
## Purpose: Takes a pdf file and converts it to postscript
##
## Parameters: 0 - the location of the pdf file
##             1 - $ROOT
##
## Returns: An array of the new postscript file's contents
sub pdf_to_ps {
  my ($pdf_file, $root) = @_;

  return unless $pdf_file && $root;

  return [] unless -e $pdf_file;

  my $temp_file = $root . $IBEX::DIR . 'temp' . $IBEX::DIR . $IBEX::AUTH::USER . time() . '.ps';

  my $retval = system(_gs_call(POSTSCRIPT(), $temp_file, $root, $pdf_file));
  $retval = ($retval >> 8);

  my @ret;

  if ($retval == 0) {
    open my $temp, '<', $temp_file;
    while (<$temp>) {
      push @ret, $_;
    }
    close $temp;
  }

  unlink $temp_file;

  return \@ret;
}

## Method: ps_to_pdf
##
## Purpose: Takes a postsciprt file and converts it to pdf
##
## Parameters: 0 - the location of the ps file
##             1 - $ROOT
##             2 (optional) - a location for the PDF file
##
## Returns: The new PDFs file location
sub ps_to_pdf {
  my $ps_file = shift;
  my $root = shift;
  my $new_file_location = shift;

  return unless $ps_file && $root && -f $ps_file;

  unless ($new_file_location) {
    $new_file_location = $root . $IBEX::DIR . 'temp' . $IBEX::DIR . $IBEX::AUTH::USER . time() . '.pdf';
  }

  my $temp_file = $root . 'temp' . $IBEX::DIR . 'dci' . time . $IBEX::AUTH::USER . '.tmp';

  my $retval = (system(_gs_call(PDF(), $new_file_location, $root, $ps_file) . " > $temp_file") >> 8);

  return $retval ? undef : $new_file_location;
}


## Method: write_base64_pdf
##
## Purpose: Creates a pdf file and writes a base 64-encoded string for it
##
## Parameters: 0 - the location of the pdf file
##             1 - the base 64-encoded string which has the pdf content
##
## Returns: 1 on success, undef otherwise
sub write_base64_pdf {
  my ($file, $base64_string) = @_;
  if (open my $pdf_file, '>', $file) {
    binmode $pdf_file;
    print $pdf_file MIME::Base64::decode($base64_string);
    close $pdf_file;
    return 1;
  }

  return;
}

## Method: _gs_call
##
## Purpose: an "internal" routine for call ghostscript
##
## Parameters: 0 - the output type (a constant for pdf or postscript)
##             1 - the location of the output file
##             2 - the ibex directory ($ROOT)
##             3 - the location of the input file
##
## Returns: the command-line call for ghostscript
sub _gs_call {
  my ($output_type, $output_file, $root, $input_file) = @_;

  my $prog = $root   . $IBEX::DIR .
             'utils' . $IBEX::DIR .
             'gs'    . $IBEX::DIR .
             'bin'   . $IBEX::DIR .
             'gswin32c';

  return "$prog -dNOPAUSE -dBATCH -q -sDEVICE=$output_type -sOutputFile=$output_file $input_file";
}

1;
