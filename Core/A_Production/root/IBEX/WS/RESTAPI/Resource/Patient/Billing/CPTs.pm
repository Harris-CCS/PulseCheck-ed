## Package: IBEX::WS::RESTAPI::Resource::Patient::XML
##
## Purpose: Returns the patient's chart xml (ibex5l)
##
## Methods: get_site_emr
##          handler
##          patient_xml
##
## Tests: IBEX_WS_RESTAPI_Patient.t

package IBEX::WS::RESTAPI::Resource::Patient::Billing::CPTs;

use strict;

use XML::Writer;
use Apache2::Const
    qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND FORBIDDEN);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {
  IBEX_NUM          => '\d{14}',  # on left side of regex: escape constant
                                  # and enclose it in ${} eg. ${\IBEX_NUM}
                                  # on rt side of regex: use constant 
                                  # unmodified but add /e flag to regex
                                  # eg. s/1234/IBEX_NUM/e
};

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };


use IBEX::WS::RESTAPI::Constants qw(:all);


## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub handler {
  my ( $self, $r, $ibex ) = @_;

  return http_error( $r, FORBIDDEN );
}

sub _add_results {
   my ($self, $result) = @_; 

   if ( !defined $self->{ 'results' } ) {
     $self->{ 'results' } = [];
   }
   
   push @{ $self->{ 'results' } }, $result;
    
}

sub results {
    my $self = shift;
    
    return exists $self->{ 'results' } ? $self->{ 'results' } : [];
    
}

## Method:  populate
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub populate {
  my ( $self, $r, $patient ) = @_;

  # Reset errors
  $self->_reset();

  my $ibex = $patient->ibex();

  # confirm ibex number is valid
  unless ( $ibex =~ /${\IBEX_NUM}/) {
    my $error_str = "IBEX::WS::RESTAPI::Resource::Patient::Billing::CPTs: invalid ibex num: '$ibex'";
    $r->log_error($error_str);
    $self->_add_error($error_str);
    return FAILURE();
  }

  my $query = qq{
  SELECT trx.service,
         trx.alienkey,
         trx.name,
         trx.qty,
         trx.dept,
         trx.losecs,
	     trx.trxdate,
         trx.sysdate,
         trx.ibex,
         trx.cpt,
	     drs1.num AS enteredby_num,
	     drs1.first AS enteredby_first,
	     drs1.last AS enteredby_last,
	     drs1.hospid AS enteredby_hospid,
	     drs2.num AS doctor_num,
	     drs2.first AS doctor_first,
	     drs2.last AS doctor_last,
	     drs2.hospid AS doctor_hospid
  FROM  trx
		LEFT OUTER JOIN
		drs AS drs1
		ON trx.usr = drs1.num
		LEFT OUTER JOIN
		drs as drs2
		ON trx.doctor = drs2.num
		WHERE trx.status = ?
		AND trx.service = ? 
		AND trx.type = ?
		AND trx.ibex = ?
    };

  my $dbh = $self->db();
  while ( my $row = $dbh->select_rows($query, ACTIVE(), CHARGE_SERVICE_CODE(),CHARGE_CODES(), $ibex) ) {
    $self->_add_results($row);
  }
  
  if ($dbh->error() ne "") {
    $self->_add_error($dbh->error());
    return FAILURE();
  }
  
  return SUCCESS();
}

## Method:  output
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub output {
  my ( $self, $r, $patient, $writer ) = @_;

  my $ibex = $patient->ibex();

  $writer->startTag('CPTs');

  my $results = $self->results();
  foreach my $result (@{ $results } ) {
     
    $writer->startTag('CPT');
    
    $writer->dataElement( 'Code', $result->{ alienkey } );
    $writer->dataElement( 'CPT', $result->{ cpt } );
    $writer->dataElement( 'Department', $result->{ dept } );
    $writer->startTag( 'Doctor', 'ID' => $result->{ doctor_num });
    $writer->dataElement( 'FirstName', $result->{ doctor_first } );
    $writer->dataElement( 'LastName', $result->{ doctor_last } );
    $writer->dataElement( 'HospitalID', $result->{ doctor_hospid } );
    $writer->endTag( 'Doctor' );
    $writer->startTag( 'EnteredBy', 'ID' => $result->{ enteredby_num } );
    $writer->dataElement( 'FirstName', $result->{ enteredby_first } );
    $writer->dataElement( 'LastName', $result->{ enteredby_last } );
    $writer->dataElement( 'HospitalID', $result->{ enteredby_hospid } );
    $writer->endTag( 'EnteredBy' );
    $writer->dataElement( 'Losecs', $result->{ losecs } );
    $writer->dataElement( 'Name', $result->{ name } );
    $writer->dataElement( 'Quantity', $result->{ qty } );
    $writer->dataElement( 'System', $result->{ sysdate } );
    $writer->dataElement( 'Transaction', $result->{ trxdate } );
    $writer->dataElement( 'Triage', $result->{ ibex } );
    $writer->endTag('CPT');
    
  }
 
  $writer->endTag('CPTs');

  return $writer;

}

1;

