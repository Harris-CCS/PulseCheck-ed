## Package: IBEX::WS::RESTAPI::Resource::Patient::DischargeInstructions
##
## Purpose: Returns the patient's discharge instructions in postscript format
##
## Methods: get_site_emr
##          handler
##          patient_discharge_ps
##

package IBEX::WS::RESTAPI::Resource::Patient::DischargeInstructions;

use strict;

use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';
use IBEX::Org;
use IBEX::Print;
use XML::Simple;
use IBEX::EMR::XML;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {
  APPLICATION_POSTSCRIPT => 'application/postscript',
  INTERFACE_USER_ID => 1,
  LINE_LENGTH_LIMIT => 75,
  DISCHARGE_NUM     => 17,  
  DISCHARGE_SECTION => 'INSTRUCTION',  
};

# Error messages
use constant {
  ERROR_INVALID_IBEX        => 'Invalid IBEX number (%s).',
  ERROR_PATIENT_IS_INACTIVE => 'Invalid IBEX number (%s). Patient is inactive.',
};

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() }, 'emr' => {}, };

## Method:  get_site_emr
## Purpose: Return site's IBEX::EMR::XML object.  
##
## Params:  0: site ID
## Returns: IBEX::EMR::XMl
sub get_site_emr {
  my ($self, $site) = @_;
  
  # Get site information
  my $org = IBEX::Org->new($site);
  
  # Load site's EMR if not defined or site options have changed
  # PC-21948: Always create a new EMR XML object
  #if ((! defined $self->{ sites }->{ $site } ) || ($org->get_field('datechg') > $self->{ sites_timestamp }->{ $site }) ) {
    $self->{ sites }->{ $site } = IBEX::EMR::XML->new( INTERFACE_USER_ID(), $site );
    $self->{ sites_timestamp}->{ $site } = $org->get_field('datechg');
  #}
  
  return $self->{ sites }->{ $site };
  
}

## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
##
sub handler {
  my ( $self, $r, $ibex ) = @_;
  
  my $status_code;
  if ( $r->method() eq 'GET' ) {
    $status_code = $self->patient_discharge_ps( $r, $ibex );
  } else {
    $status_code = http_error($r, HTTP_METHOD_NOT_ALLOWED);
  }

  return $status_code;
}

## Method:  patient_discharge_ps
## Purpose: Sends patient's discharge instructions in PS format 
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
##
sub patient_discharge_ps {
  my ( $self, $r, $ibex ) = @_;

  # Only process 'application/postscript' requests
  if ( $self->get_format($r) ne APPLICATION_POSTSCRIPT() ) {
    return http_error($r, HTTP_UNSUPPORTED_MEDIA_TYPE);
  }

  # Get patient information
  my $patient = $self->get_patient( $ibex );
  unless ( defined $patient ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_INVALID_IBEX(), $ibex ) } );
  }
  my $site = $patient->get_field('site');
  
  # Only process active patients
  if ( $site < 1 ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_PATIENT_IS_INACTIVE(), $ibex ) } );
  }

  # Create parser
  my $parser = new XML::Simple(
    'KeyAttr'       => '',
    'ForceArray'      => [ 'image', 'data', 'entry', 'field_group', 'field', 'document'],
    'SuppressEmpty' => '' 
  );

  # Create patients xml
  my $xml;
  my $emr = $self->get_site_emr( $site );
  $emr->add_to_patient_list($ibex);
  $emr->output( \$xml );

  # create hash ref of chart xml
  my $xml_chart = $parser->XMLin( $xml );

  # get instructions from chart as array ref
  my $instructions = $self->build_instructions( $xml_chart );

  my $postscript_instructions = "";

  if ( scalar( @ { $instructions } ) ) {
    # create formatted postscript instructions
    $postscript_instructions = $self->create_postscript( $patient, $instructions ); 
  }
 
  # Set Content-type to application/postscript 
  $r->content_type( APPLICATION_POSTSCRIPT() );

  # send back the postscript formatted Discharge instructions
  $r->print($postscript_instructions);

  return OK;

}

sub create_postscript {
  my ( $self, $patient, $instructions ) = @_;

  my $title = 'DISCHARGE INSTRUCTIONS';
  my $now = localtime( time() );

  my $prepline_text = "  Prepared: $now by Interface";
  my $prepline = ' ' x ((80 - length($prepline_text)) / 2) . $prepline_text;

  my $acctnum = $patient->get_field('acctnum');
  my $medrec  = $patient->get_field('medrec');
  my $site = $patient->get_field('site');
  my $namedis = $patient->get_field('lname') . ', ' . $patient->get_field('fname');
  
  my $patinfo = 'Name: ' . $namedis . '  Medrec: ' . $medrec . ' Acctnum: ' . $acctnum;
  my $patline = ' ' x ((80 - length($patinfo)) / 2) . $patinfo;	

  # get org hash for site
  my $org_hash = $self->db()->select_row("SELECT * FROM ibex.dbo.org WHERE site = ?", $site);

  my @ps = IBEX::Print::text2ps($instructions, $patline, $prepline, $org_hash->{ 'name' }, $title, $org_hash, $patient->{'_fields'}, 0);

  my $return_string;
  for my $line ( @ps ) {
    $return_string .= $line;
  }

  return $return_string;
}

## Method:  build_instructions
## Purpose: Creates discharge instructions array 
##
## Params:  0: Instance IBEX::WS::RESTAPI::Resource::Patient::DischargeInstructions
##          1: XML hash patient chart
## Returns: array ref
## 
sub build_instructions {
  my ( $self, $patient_xml_chart ) = @_;

  my $initkeys = {};
  my @final_instructions = ();

  # xpath to entry section of XML chart
  my $entries = $patient_xml_chart->{ 'ibex_medical_chart' }->{ 'chart' }->{ 'entry' };

  # iterfate through entries looking for DCI section value 17
  for my $entry ( @{$entries} ) {
    if ( $entry->{ 'num' } eq DISCHARGE_NUM() ) {
      if ( $entry->{ 'section' } eq DISCHARGE_SECTION() ) {
        # instruction raw data
        my $data = $entry->{'data'}->[0]->{'text'};

        my $user_initials = $entry->{'user'}->{'init'};
        my $user_fullname = $entry->{'user'}->{'last'}.', '.$entry->{'user'}->{'first'};
        $initkeys->{ $user_initials } = $user_fullname;

        if ( length($data) > LINE_LENGTH_LIMIT() ) {
          $data = $self->wrap( $data );
        }

        my @instructions = split /\~/, $data;

        foreach (@instructions) {	   				
          push(@final_instructions,$_);
        }
      }
    }
  }

  if ( scalar(keys %{$initkeys}) ) {
    for my $initials (sort keys %{$initkeys} ) {
      push( @final_instructions, 'KEY: ' );
      push( @final_instructions, $initials . ': ' . $initkeys->{ $initials } );
    }
  }

  return \@final_instructions;
}

## Method:  wrap
## Purpose: Creates formatted line of text no broken words
##
## Params:  0: Instance IBEX::WS::RESTAPI::Resource::Patient::DischargeInstructions 
##          1: String
##          2: Integer 
## Returns: Delimited string
## 
sub wrap {  
  my ( $self, $inline, $len ) = @_;

  my $tmp_str = "";
  my $rx;
  my $indent = '  ';

  while( length($inline) > LINE_LENGTH_LIMIT() ) {
    my $substr_offset = 1;
    $rx = rindex( $inline,' ', LINE_LENGTH_LIMIT() );
    if( $rx == -1 ) {
      $rx = ( LINE_LENGTH_LIMIT() - 2 );
      $substr_offset = 0;
    }
    my $tmp_str2 = substr( $inline, $rx + $substr_offset );
    $tmp_str = $tmp_str . substr($inline,0,$rx) . "~". $indent;
    $inline = $tmp_str2;
  }

  $tmp_str = $tmp_str . $inline;

  return $tmp_str;
}


1;

