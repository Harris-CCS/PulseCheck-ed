package IBEX::WS::DDS::Interfaces::DosingDecisionSupportService::BasicHttpBinding_IDosingDecisionSupportService;
use strict;
use warnings;
use IBEX::WS::DDS::Typemaps::DosingDecisionSupportService;
use Class::Std::Fast::Storable;
use Scalar::Util qw(blessed);
use base qw(SOAP::WSDL::Client::Base);

sub START {
    $_[0]->set_proxy('http://localhost:81/DDSService/WebService.svc') if not $_[2]->{proxy};
    $_[0]->set_class_resolver('IBEX::WS::DDS::Typemaps::DosingDecisionSupportService')
        if not $_[2]->{class_resolver};

    $_[0]->set_prefix($_[2]->{use_prefix}) if exists $_[2]->{use_prefix};
}

sub GetDoseMonograph {
    my ($self, $body, $header) = @_;
    die "GetDoseMonograph must be called as object method (\$self is <$self>)" if not blessed($self);
    return $self->SUPER::call({
        operation => 'GetDoseMonograph',
        soap_action => 'http://picis.com/DosingDecisionSupportService/2009/12/IDosingDecisionSupportService/GetDoseMonograph',
        style => 'document',
        body => {


           'use'            => 'literal',
            namespace       => 'http://schemas.xmlsoap.org/wsdl/soap/',
            encodingStyle   => '',
            parts           =>  [qw( IBEX::WS::DDS::Elements::GetDoseMonograph )],
        },
        header => {

        },
        headerfault => {

        }
    }, $body, $header);
}

sub DoSingleDoseMaxCheck {
    my ($self, $body, $header) = @_;
    die "DoSingleDoseMaxCheck must be called as object method (\$self is <$self>)" if not blessed($self);
    return $self->SUPER::call({
        operation => 'DoSingleDoseMaxCheck',
        soap_action => 'http://picis.com/DosingDecisionSupportService/2009/12/IDosingDecisionSupportService/DoSingleDoseMaxCheck',
        style => 'document',
        body => {


           'use'            => 'literal',
            namespace       => 'http://schemas.xmlsoap.org/wsdl/soap/',
            encodingStyle   => '',
            parts           =>  [qw( IBEX::WS::DDS::Elements::DoSingleDoseMaxCheck )],
        },
        header => {

        },
        headerfault => {

        }
    }, $body, $header);
}

sub GetDoseStatusInformation {
    my ($self, $body, $header) = @_;
    die "GetDoseStatusInformation must be called as object method (\$self is <$self>)" if not blessed($self);
    return $self->SUPER::call({
        operation => 'GetDoseStatusInformation',
        soap_action => 'http://picis.com/DosingDecisionSupportService/2009/12/IDosingDecisionSupportService/GetDoseStatusInformation',
        style => 'document',
        body => {


           'use'            => 'literal',
            namespace       => 'http://schemas.xmlsoap.org/wsdl/soap/',
            encodingStyle   => '',
            parts           =>  [qw( IBEX::WS::DDS::Elements::GetDoseStatusInformation )],
        },
        header => {

        },
        headerfault => {

        }
    }, $body, $header);
}


1;
