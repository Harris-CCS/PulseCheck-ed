use strict;

## Package: IBEX::Barcode
##
## Purpose: Barcode entry / Verification
##
## Methods: verification
##          _verification_output
##
## Tests: IBEX_Barcode.t

package IBEX::Barcode;

## Method: verification
##
## Purpose: Generate the data structure used for barcode entry/verification
##          form generation, and return the resulting form and JavaScript
##
## Parameters: 0 - Patient information hash
##             1 - Barcode type (P = Patient & Drug, D = Drug Only)
##             2 - Screen to load after successful verification
##             3 - (Optional) target frame where destination screen will load
##
## Returns: Result of _verification_output() call
sub verification {
  my ( $patient, $type, $dest, $target ) = @_;

 return '' unless ($type eq 'P' || $type eq 'D');

  my %params = (
    'ibex'       => $patient->{'ibex'},
    'dest'       => $dest,
    'target'     => ($target =~ /\S/ ? ('top.' . $target) : 'window'),
    "type" => $type,
    'have_patinfo' => (
                      $type eq 'P'
                        && (
                               $patient->{ 'medrec' }  =~ /\S/
                            || $patient->{ 'acctnum' } =~ /\S/
                            || $patient->{ 'person' }  =~ /\S/
                        )
                    )
  );

  return _verification_output(\%params);
}

## Method: _verification_output
##
## Purpose: Generate the HTML for barcode entry/verification
##
## Parameters: 0 - Parameters hash reference
##
## Returns: Barcode entry/verification HTML scalar
sub _verification_output {
  my $params = shift;

  my @output = ('<center>');

  if (!$params->{'have_patinfo'} && $params->{'type'} eq 'P') {
    my $html = <<'HTML';
   <br>
    <span class="strong_info">
      <span class="larger">No Patient information to match Barcode scan</span>
    </span>
HTML
    push @output, $html;

  }
  else {
    my %form;

    $form{'patientBarcode'} = "";

    if ($params->{'type'} eq 'P') {

    $form{'patientBarcode'} = <<'HTML';
        <input type="text" name="pat_bc" size="20" maxlength="20" value="" />
        &nbsp;&nbsp;
        <span id="pat_bct" class="norm_info" name="pat_bc1">Confirm Patient</span>

HTML
    }


    my $html = <<"HTML";
      <form name="formbc" onSubmit="return false">
          $form{'patientBarcode'}

          <div id="drug_bcd">
            <input type="text" name="drug_bc" size="40" maxlength="40" value="" />
            &nbsp;&nbsp;
            <span id="drug_bct" class="norm_info" name="pat_bc1">Confirm Medication</span>

          </div>
          <script type="text/javascript">
            \$(document).ready(function(event){
                barcode.destination = '$params->{'dest'}';
                barcode.target      = '$params->{'target'}';
                barcode.type        = '$params->{'type'}';

                barcode.init();
              });

          </script>
        
      </form>
HTML

    push @output, $html;
  }

  return join('', @output);
}




1;