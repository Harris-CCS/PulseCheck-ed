## Package: IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus
##
## Purpose: Process any incoming status updates for billing.
##
## Methods: handler
##          output
##          process_xml
##          update_status
##          xml
##          _reset
##
## Tests: IBEX_WS_RESTAPI_Resource_Billing_UpdateStatus.t

package IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus;

use strict;

use XML::Writer;
use Apache2::Const
    qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_BAD_REQUEST);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use Apache2::Request;

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);
use IBEX::WS::RESTAPI::Constants qw(:all);

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };

# Error messages
use constant { ERROR_MISSING_REQUEST_BODY =>
        "Unable to update billing status.  Request body is either empty or undefined.",
};

# Support formats formats
# Keys represent acceptable 'Accept' header values
# and their values are the corresponding 'Content-type' header value
use constant SUPPORTED_FORMATS => { APPLICATION_XML() => APPLICATION_XML(), };

## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub handler {
    my ( $self, $r ) = @_;

    my $status_code;
    if ( $r->method() eq 'PUT' ) {
        $status_code = $self->update_status($r);
    }
    else {
        $status_code = http_error( $r, HTTP_METHOD_NOT_ALLOWED );
    }

    return $status_code;
}

## Method:  output
## Purpose: Output BillingUpdateStatusResponse
##
## Params:  0: Apache2::RequestRec
##          2: XML::Writer
## Returns: boolean (SUCCESS/FAILURE)
sub output {
    my ( $self, $r, $writer ) = @_;

    # BillingUpdateStatusResponse
    $writer->startTag('BillingUpdateStatusResponse');

    # Ouput the successful <Status> Elements
    foreach my $element ( @{ $self->xml->successful_updates() } ) {
        $writer->dataElement( 'Status', undef, %{$element} );
    }

    # Ouput the unsuccessful <Status> Elements
    # in the <Errors> element
    $writer->startTag('Errors');
    foreach my $element ( @{ $self->xml->unsuccessful_updates() } ) {
        $writer->dataElement( 'Status', undef, %{$element} );
    }
    $writer->endTag('Errors');

    # Close BillingUpdateStatusResponse
    $writer->endTag('BillingUpdateStatusResponse');

    return SUCCESS();
}

## Method:  process_xml
## Purpose: Parse the incoming XML document
##          and make any updates
##
## Params:  0: Apache2::RequestRec
##
## Returns: boolean
sub process_xml {
    my ( $self, $r ) = @_;

    # Retrieve request body
    my $body = $self->body($r);
    unless ( defined $body ) {
        $self->_add_error( ERROR_MISSING_REQUEST_BODY() );
        return FAILURE();
    }

    # Parse inbound XML
    $self->{xml}
        = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML->new();
    if ( $self->{xml}->parse($body) == FAILURE() ) {
        $self->_add_error( $self->{xml}->errors() );
        return FAILURE();
    }

    # Update any entries found in inbound XML
    if ( $self->{xml}->update( $self->db() ) == FAILURE() ) {
        $self->_add_error( $self->{xml}->errors() );
        return FAILURE();
    }

    return SUCCESS();
}

## Method:  update_status
## Purpose: Update the statuses of any trx entries
##          contained in the inbound request
##
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub update_status {
    my ( $self, $r ) = @_;

    # Reset errors
    $self->_reset();

    # Supported format
    unless ( exists SUPPORTED_FORMATS()->{ $self->get_format($r) } ) {
        return http_error( $r, HTTP_UNSUPPORTED_MEDIA_TYPE );
    }

    # Process XML
    if ( $self->process_xml($r) == FAILURE() ) {
        return http_error( $r, HTTP_BAD_REQUEST,
            { message => $self->errors() } );
    }

    # Create XML response
    my $xml;
    my $writer = XML::Writer->new( OUTPUT => \$xml );
    $writer->xmlDecl('ISO-8859-1');
    $self->output( $r, $writer );

    # Send response to client
    $r->content_type('text/xml');
    $r->print($xml);

    return OK;
}

## Method:  xml
## Purpose: Return the current
##          IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML object
## Params:  None
##
## Returns: HTTP status code
sub xml {
    my $self = shift;

    return $self->{xml};
}

## Method:  _reset
## Purpose: Reset the object
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub _reset {
    my $self = shift;

    # Clear out previous XML object
    $self->{xml} = undef;

    $self->SUPER::_reset();
}

1;

