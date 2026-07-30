## XDS SubmissionSetAndContents class 
##
## The main objective of this class is to build the meta
## data that will be used to query for documents from a
## XDS repository
##
## Public Methods
##
## DESTROY - undefines current singleton and object reference
## get_meta - returns the xml meta data for query
## new() - constructor creates singleton object
## 
## Private Methods
##
## _init()  - sets attributes off the object 
## _get_(key) - returns value for key match from $options hash 
##
package HIE::SubmissionSetAndContents;

our $AUTOLOAD;

my $singleton;
my $options = {};

use strict;
use Data::UUID;
use HIE::Time;

## Constants
##
## Unique user identifiers for specific query type
##
use constant SOAP_ACTION     => 'urn:ihe:iti:2007:RegistryStoredQuery';
use constant SUBSETCONT_UUID => 'urn:uuid:e8e3cb2c-e39c-46b9-99e4-c12f57260b83';

## Constructor - creates object
##
## Parameters 2
## 1. class
## 2. hash ref
##
sub new {
	my $class = shift;
	my $args  = shift;

	unless ( ref $singleton eq 'HIE::SubmissionSetAndContents' ) {
		$singleton  = {};
		bless( $singleton, $class );
	}

	return $singleton->_init($args);
}

## _init() - sets attributes off object
##
## Parameters 2
## 1. object
## 2. hash ref
##	1. endpoint - web service endpoint - required
##	2. schema   - schema namespace values - Optional 
##	3. soapenvns - schema namespace value for soap envelope - optional
##	4. soapelens - schema namespace value for soap body - optional
##	5. soapaction - identifies query type - optional
##	6. async - boolean sets asynchronous communication - optional
##	7. xca - boolean sets query type to XCA - optional
##
sub _init {
	my $self = shift;
	my $args = shift;

	## Required - registry web service endpoint
	##
	if ( exists $args->{'endpoint'} && $args->{'endpoint'} ) {
		$args->{'endpoint'} =~ s/^[^a-z]+//i;
		unless ( $args->{'endpoint'} =~ /^(http|https)\:\/\//i  ) {
			die __PACKAGE__."::_init() HIE Registry Endpoint not formatted properly - $args->{'endpoint'}";
		}
		$options->{'endpoint'} = $args->{'endpoint'};
	} else {
		die __PACKAGE__."::_init() HIE Endpoint missing - required parameter";
	  }

	## Optional - Schema entries 
	##
	if ( exists $args->{'schema'} && $args->{'schema'} ) {
		$options->{'schema'} = $args->{'schema'};
	} else {
		## Default
		##
		$options->{'schema'} = 'xmlns:soapenv="http://www.w3.org/2003/05/soap-envelope"'."\n".
				    'xmlns:wsa="http://www.w3.org/2005/08/addressing"';
	  }

	## Optional - Soap envelope name space 
	##
	if ( exists $args->{'soapenvns'} && $args->{'soapenvns'} ) {
		$options->{'soapenvns'} = $args->{'soapenvns'};
	} else {
		## Default
		##
		$options->{'soapenvns'} = 'soapenv';
	  }

	## Optional - Soap element name space 
	##
	if ( exists $args->{'soapelens'} && $args->{'soapelens'} ) {
		$options->{'soapelens'} = $args->{'soapelens'};
	} else {
		## Default
		##
		$options->{'soapelens'} = 'wsa';
	  }

	## Optional - Soap element name space 
	##
	if ( exists $args->{'soapaction'} && $args->{'soapaction'} ) {
		$options->{'soapaction'} = $args->{'soapaction'};
	} else {
		## Default
		##
		$options->{'soapaction'} = SOAP_ACTION;
	  }

	## Optional
	##
	if ( exists $args->{'async'} && $args->{'async'} ) {
		$options->{'async'} = 1;
		## replyTo - must be enabled for async
		##
		unless ( exists $args->{'replyTo'} && $args->{'replyTo'} ) {
			die __PACKAGE__."::_init() ASYNC Setting missing replyTo argument";
		}
		$options->{'replyto'} = $args->{'replyTo'};
	}

	return $self;
}

## get_meta() - main public method for returning meta data
##
## Parameters 2
##
## 1. object
##
## returns meta data xml
##
sub get_meta {
	my $self        = shift;
	my $objuuid     = shift;

	return undef unless ( $objuuid =~ /\S/ );

	my $schemas     = $self->_get_schema();
	my $soapenv     = $self->_get_soapenvns();
	my $soapele     = $self->_get_soapelens();
	my $endpoint    = $self->_get_endpoint();
	my $asyncuuid   = ($self->_get_async() ? $self->_set_uuid() : '');
	my $soapaction  = $self->_get_soapaction();

	## Determine UUID and return type
	##	
	my $uuid       = SUBSETCONT_UUID;
	my $returntype = 'LeafClass';

## Return soap request message
##
my $request =<<"EOH";
<?xml version='1.0' encoding='UTF-8'?>
<$soapenv:Envelope $schemas>
   <$soapenv:Header>
      <$soapele:To>$endpoint</$soapele:To>
      <$soapele:MessageID>urn:uuid:$asyncuuid</$soapele:MessageID>
      <$soapele:Action>$soapaction</$soapele:Action>
   </$soapenv:Header>
    <$soapenv:Body>
    <query:AdhocQueryRequest xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
        xmlns:query="urn:oasis:names:tc:ebxml-regrep:xsd:query:3.0"
        xmlns="urn:oasis:names:tc:ebxml-regrep:xsd:rim:3.0"
        xmlns:rs="urn:oasis:names:tc:ebxml-regrep:xsd:rs:3.0">
        <query:ResponseOption returnComposedObjects="true" returnType="LeafClass"/>
        <AdhocQuery id=\"$uuid\">
            <Slot name="\$XDSSubmissionSetEntryUUID">
                <ValueList>
                    <Value>'$objuuid'</Value>
                </ValueList>
            </Slot>
        </AdhocQuery>
    </query:AdhocQueryRequest>
    </$soapenv:Body>
</$soapenv:Envelope>
EOH

	return $self->_strip_xml_chars($request);
}

## Parameter
## 	$AUTOLOAD - global
##
sub AUTOLOAD {
	my ( $self, $xml ) = @_;
	
	if ( $AUTOLOAD =~ /HIE\:+SubmissionSetAndContents\:+_get_(.*)/ ) {
		return $options->{$1};
	} elsif ( $AUTOLOAD =~ /HIE\:+SubmissionSetAndContents\:+_strip_xml_chars/i ) {
		## removes all carriage return x0D, line feed x0A and multiple spaces from xml content
		##
		$xml =~ s/\x0D|\x0A/ /g;
		$xml =~ s/>\s+</></g;
		$xml =~ s/\s+/ /g;
		return $xml;
	} elsif ( $AUTOLOAD =~ /HIE\:+SubmissionSetAndContents\:+_set_uuid/ ) {
		## Generate UUID for message
		## returns alpha numeric character string
		##
		my $ug = Data::UUID->new();
		my $string36byte = $ug->create_str();
		$string36byte =~ tr/\-//d;
		return uc($string36byte);
	} else {
		die "\$AUTOLOAD undefined";
	  }
}

## Destroys current singleton and object
##
## Parameters 1
## 1. object
##
sub DESTROY {
	my $self   = shift;
	$self      = undef;
	$singleton = undef;
}

1;
