## Package: IBEX::WS::RESTAPI::Resource::Patient::Billing::Services
##
## Purpose: Returns the patient's billing service information 
##
## Methods: handler
##          output
##          populate
##          _add_diagnosis
##          _add_result_row
##          _add_user_elements
##          _get_resultset
##          _get_active_svc_query
##          _get_sent_svc_query
##          _reset
##
## Tests: IBEX_WS_RESTAPI_Resource_Patient_Billing_Services.t

package IBEX::WS::RESTAPI::Resource::Patient::Billing::Services;

use strict;

use XML::Writer;
use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND FORBIDDEN);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use XML::Writer;

# Default argument
use constant DEFAULT_ARGUMENTS => { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };

use IBEX::WS::RESTAPI::Constants qw(:all);

use constant {

    BILL_TO => {
        'facility'  => [ FACILITY_BILLING(), EMPTY_STRING() ],
        'physician' => [ PHYSICIAN_BILLING() ],
        'all'       => [ PHYSICIAN_BILLING(), FACILITY_BILLING(), EMPTY_STRING() ],
    },

};

# Database types
use constant SERVICE_ELEMENTS => [
  'Amount',     'BillTo',      'CPT',       'Code',     'Credit',
  'Department', 'Diagnosis',   'Doctor',   'Interface',
  'Losecs',     'Name',        'Quantity', 'Status',
  'System',     'Transaction', 'Triage',   'EnteredBy',
  'SendCharge',
];

use constant MAP_ELEMENT_TO_DBCOLUMN => {
  'Code'        => 'alienkey',
  'BillTo'      => 'billto',
  'CPT'         => 'cpt',
  'Name'        => 'name',
  'Amount'      => 'amt',
  'Department'  => 'tid',
  'Interface'   => 'face',
  'Losecs'      => 'losecs',
  'Status'      => 'status',
  'Triage'      => 'ibex',
  'Transaction' => 'trxdate',
  'System'      => 'sysdate',
  'Quantity'    => 'qty',
  'Credit'      => 'cr',
};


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

## Method:  output
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: patient object
##          2: XML writer object
## Returns: writer object 
sub output {
  my ( $self, $r, $patient, $writer ) = @_;

  my $resultset = $self->_get_resultset();

  $writer->startTag('Services');

  foreach my $row ( @{$resultset} ){

    $writer->startTag('Service');

    foreach my $element ( @{ SERVICE_ELEMENTS() } ) {

      if ( $element eq 'Doctor' ) {
        _add_user_elements( $writer, $row, $element, 'doctor' );
      }
      elsif ( $element eq 'EnteredBy' ) {
        _add_user_elements( $writer, $row, $element, 'enteredby' );
      }
      elsif ( $element eq 'Diagnosis' ) {
        _add_diagnosis( $writer, $row, $element );
      }
      elsif ( $element eq 'SendCharge' ) {
        my $send           = $row->{ pervisit } eq 'Z' ? 'N' : 'Y';
        my $once_per_visit = $row->{ pervisit } eq 'Y' ? 'Y' : 'N';
        $writer->dataElement( 'SendCharge', $send, 'OncePerVisit' => $once_per_visit );
      }
      else {
        $writer->dataElement( $element, $row->{ MAP_ELEMENT_TO_DBCOLUMN()->{ $element } } );
      }

    }

    $writer->endTag('Service');

  }

  $writer->endTag('Services');

  return $writer;

}

## Method:  populate
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: patient object
## Returns: HTTP status code
sub populate {
  my ( $self, $r, $patient ) = @_;

  my $uri = $r->uri();

  my $bill_to = 'all';

  # Find billto parameter
  if ($r->unparsed_uri() =~ /$uri\?billto=(\S+)$/) {
      $bill_to = $1;
  }

  # Set vars from patient
  my $ibex = $patient->ibex();
  my $site = $patient->get_field('site');
  my $code_sharing_site = $patient->org( $site )->get_field('svccs');

  # Reset errors
  $self->_reset();

  # Pass in appropriate number of placeholders for query
  my $bill_to_placeholders = join(', ', ('?') x @{ ${\( BILL_TO()->{$bill_to} ) } } );
  my $active_sql = _get_active_svc_query($bill_to_placeholders);
  my $sent_sql = _get_sent_svc_query($bill_to_placeholders);

  my $dbh = $self->db();

  # Build SQL parameters array for active (i.e. not sent)
  my @active_sql_params = (CHARGE_CODES(), ACTIVE(), FINAL_DIAGNOSIS(),
      ADDITIONAL_DIAGNOSIS(), ADMITTING_DIAGNOSIS(), ADDITIONAL_PROFEE(),
      PRIMARY_PROFEE(), $code_sharing_site, $ibex, CHARGE_CODES(), ACTIVE(),
      SERVICE_CODE(), SUPPLY_CHARGE(), SUPPLY_CHARGE());

  # Build SQL parameters array for sent
  my @sent_sql_params = ( $code_sharing_site, YES(), $ibex, CHARGE_CODES(), SENT(), 
                          PROCESSING(), SERVICE_CODE(), SUPPLY_CHARGE(), SUPPLY_CHARGE());

  # Add billing parameters based on billing type
  foreach my $bill_code ( @{ ${\( BILL_TO()->{$bill_to} ) } } ){

      push(@active_sql_params, $bill_code);
      push(@sent_sql_params, $bill_code); 
  }

  my %pervisit;
  my @process;

  # Run query and save rows
  while ( my $row = $dbh->select_rows( $active_sql, @active_sql_params) ){

      # mark never send as nonbillable and do not send to HSF
      if( $row->{ pervisit } eq 'Z'){
          unless( $self->_update_status( $row, NONBILLABLE() ) ){
              return FAILURE();
          }
          next;
      }

      if( $row->{'pervisit'} eq YES() ){

          # If pervisit already defined for that service count all others as non-billable
          if( defined $pervisit{ $row->{'alienkey'} } ){

              if ( $row->{'cr'} eq NO() ) {
                  unless( $self->_update_status( $row, NONBILLABLE() ) ){
                      return FAILURE();
                  }
              }
          }
          else{

              # Store once per visit services in hash
              $pervisit{ $row->{'alienkey'} } = $row;
          }
      }
      else{
          push(@process, $row);
      }
  }

  #Run query to check which "once per visit" services have already been sent 
  while ( my $sent_row = $dbh->select_rows( $sent_sql, @sent_sql_params) ){

    if( defined $pervisit{ $sent_row->{'alienkey'} } ){
    	# Check to see if a credit needs to be sent 
    	if ( $sent_row->{'cr'} eq NO() ) {
            # Remove services that have been sent previously      
            unless( $self->_update_status( $pervisit{ $sent_row->{'alienkey'} }, NONBILLABLE() ) ){
                return FAILURE();
            }
            delete $pervisit{ $sent_row->{'alienkey'} }; 
        }
    }

  }

  if($dbh->error()){
      return FAILURE();
  }

  # Add "once per visit" services which have not been sent yet
  foreach my $key ( keys %pervisit ){
      push( @process, $pervisit{ $key } );
  }

  foreach my $process_row ( @process ){

      unless( $self->_update_status( $process_row, PROCESSING() ) ){
          return FAILURE();
      }

      $self->_add_result_row( $process_row );
  }

  return SUCCESS();

}

sub _update_status{

    my ( $self, $data, $status ) = @_; 

    my $dbh = $self->db();

    my $sql = 'UPDATE trx SET status=? WHERE ibex=? and losecs=?';

    $dbh->execute( $sql, $status, $data->{ 'ibex' }, $data->{ 'losecs' } );

    if($dbh->error()){
        return FAILURE();
    }
    else{
        return SUCCESS();
    }

}

## Method: _add_diagnosis
## Purpose: Add diagnosis information to the XML object
##
## Params:  0: XML writer object 
##          1: DB result row 
##          2: XML element 
## Returns:  
sub _add_diagnosis {

  my ( $writer, $row, $element ) = @_;

  if ( defined $row->{ diagnosis_name } ) {
    $writer->startTag($element);
    $writer->dataElement( 'Code', $row->{ diagnosis_code }, 'OID' => $row->{ diagnosis_oid } );
    $writer->dataElement( 'Name', $row->{ diagnosis_name } );
    $writer->endTag($element);
  }
  else {
    $writer->emptyTag($element);
  }

  return;
}

## Method: _add_result_row 
## Purpose: 
##
## Params:  0: DB result row  
##
## Returns:
sub _add_result_row {

  my ( $self, $row ) = @_;

  foreach my $key (keys %{$row}) { 

    if(! defined $row->{$key}){

      # Convert nulls to '' (nulls passed to Writer.pm cause warnings)
      $row->{ $key } =  EMPTY_STRING();
    }
  }

  push( @{ $self->{'resultset'} }, $row );

  return;
}

## Method: _add_user_elements 
## Purpose: Add user elements to XML 
##
## Params:  0: XML writer object 
##          1: DB result row 
##          2: XML element 
##          3. Prefix (e.g. doctor / usr)
## Returns:
sub _add_user_elements {

  my ( $writer, $row, $element, $prefix ) = @_;

  $writer->startTag( $element, 'ID' => $row->{ $prefix . '_num' } );

  $writer->dataElement( 'FirstName',  $row->{ $prefix . '_first' } );
  $writer->dataElement( 'LastName',   $row->{ $prefix . '_last' } );
  $writer->dataElement( 'HospitalID', $row->{ $prefix . '_hospid' } );

  $writer->endTag($element);

  return;
}

## Method: _get_resultset 
## Purpose: Get stored rows from DB query
##          
## Params: 
## Returns: Result Set 
sub _get_resultset {

    my $self = shift;
    my $resultset = $self->{'resultset'};

    return $resultset;
}

## Method: _get_active_svc_query
## Purpose: Get DB query  
##          
## Params:  0: String of placeholders 
## Returns: Query String 
sub _get_active_svc_query {

  my $placeholders = shift;

  my $query = <<QUERY;
  SELECT svc.amt,
         svc.pervisit,
         svc.billto,
         trx.alienkey,
         trx.cpt,
         trx.ibex,
         trx.losecs,
         trx.name,
         trx.face,
         trx.tid,
         trx.trxdate,
         trx.sysdate,
         trx.qty,
         trx.cr,
         trx.service,
         trx.status,
         trx2.losecslink AS diagnosis_losecslink,
         trx2.losecs AS diagnosis_loseces,
         trx2.alienkey AS diagnosis_code,
         trx2.name AS diagnosis_name,
         trx2.riskgreen AS diagnosis_oid,
         drs1.num AS enteredby_num,
         drs1.first AS enteredby_first,
         drs1.last AS enteredby_last,
         drs1.hospid AS enteredby_hospid,
         drs2.num AS doctor_num,
         drs2.first AS doctor_first,
         drs2.last AS doctor_last,
         drs2.hospid AS doctor_hospid
  FROM   svc, trx
         LEFT OUTER JOIN
         drs AS drs1
         ON trx.usr = drs1.num
         LEFT OUTER JOIN
         drs AS drs2
         ON trx.doctor = drs2.num
         LEFT OUTER JOIN
         trx AS trx2
         ON trx2.losecslink = trx.losecs
         AND trx2.ibex = trx.ibex
         AND trx2.site = trx.site
         AND trx2.type = ? 
         AND trx2.status = ? 
         AND trx2.service IN ( ?, ?, ?, ?, ? )
  WHERE  trx.alienkey = svc.code
         AND trx.alienkey NOT LIKE 'PT%'
         AND svc.site = ?
         AND trx.ibex = ? 
         AND trx.type = ? 
         AND trx.status = ?
         AND trx.service = ?
         AND ISNULL(NULLIF (LTRIM(RTRIM(trx.face)), ''), ?) = ?
         AND svc.billto IN ( $placeholders )
QUERY

  return $query 
}


## Method: _get_sent_svc_query
## Purpose: Get DB query  
##          
## Params:  0: String of placeholders 
## Returns: Query String 
sub _get_sent_svc_query {

  my $placeholders = shift;

  my $query = <<QUERY;
  SELECT svc.pervisit,
         trx.alienkey, 
         trx.cr,
         trx.losecs,
         trx.site,
         trx.ibex,
         trx.status
  FROM   svc, trx
  WHERE  trx.alienkey = svc.code
         AND trx.alienkey NOT LIKE 'PT%'
         AND svc.site = ?
         AND svc.pervisit = ?
         AND trx.ibex = ? 
         AND trx.type = ? 
         AND ( trx.status = ? OR trx.status = ? )
         AND trx.service = ?
         AND ISNULL(NULLIF (LTRIM(RTRIM(trx.face)), ''), ?) = ?
         AND svc.billto IN ( $placeholders )
QUERY

  return $query 
}

## Method: _reset
## Purpose: Result values / prevent caching 
##          
## Params:
##
## Returns: 
sub _reset {
  my $self = shift;
  $self->{'resultset'} = [];
  $self->SUPER::_reset();

  return;
}

1;

