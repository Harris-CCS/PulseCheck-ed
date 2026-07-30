## XDS RetrieveDocument class 
##
## The main objective of this class is to build the meta
## data that will be used to retrieve a document from a
## XDS repository
##
## Public Methods
##
## DESTROY - undefines current singleton and object reference
## get_meta - returns the xml meta data for query
## get_content_uuid - returns a UUID value for soap header
## get_mime_uuid - returns a UUID value for soap header and body
## new() - constructor creates singleton object
## 
## Private Methods
##
## _reset   - clears all values from $options hash
## _init()  - sets attributes off the object 
## _get_(*) - returns value for key match from $options hash
##
package HIE::RetrieveDocument;

our $AUTOLOAD;

my $singleton;
my $options = {};

use strict;
use Data::UUID;
use HIE::Time;

## Constants
##
## Unique identifiers for specific query type
##
use constant SOAP_ACTION => 'urn:ihe:iti:2007:RetrieveDocumentSet';

## Constructor - creates object
##
## Parameters 2
## 1. class
## 2. hash ref
##
sub new {
	my $class = shift;
	my $args  = shift;

	unless ( ref $singleton eq 'HIE::RetrieveDocument' ) {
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

	## Optional - Soap body name space 
	##
	if ( exists $args->{'soapelens'} && $args->{'soapelens'} ) {
		$options->{'soapelens'} = $args->{'soapelens'};
	} else {
		## Default
		##
		$options->{'soapelens'} = 'wsa';
	  }

	## Optional - Soap UUID Action tag  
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

	## Optional XCA cross gateway access
	##
	if ( exists $args->{'xca'} && $args->{'xca'} ) {
		$options->{'xca'} = $args->{'xca'};
	}

	return $self;
}

## Creates the meta data
##
## Parameters 2
##
## 1. object
## 2. hash ref
##	- 3 keys
##	1. docid   - XDS repository document id 
##	2. homeid  - Home Community id 
##	3. repuuid - repository UUID 
##
sub get_meta {
	my $self        = shift;
	my $args        = shift;

	return undef unless ( ref $args eq 'HASH' && exists $args->{'docid'} && $args->{'docid'} =~ /\S/ &&
	                      exists $args->{'repuuid'} && $args->{'repuuid'} =~ /\S/ );

	my $docid   = (exists $args->{'docid'} && $args->{'docid'} =~ /\S/ ? $args->{'docid'} : '');
	my $homeid  = (exists $args->{'homeid'} && $args->{'homeid'} =~ /\S/ ? $args->{'homeid'} : '');
	my $repuuid = (exists $args->{'repuuid'} && $args->{'repuuid'} =~ /\S/ ? $args->{'repuuid'} : '');

	my $schemas    = $self->_get_schema();
	my $soapenv    = $self->_get_soapenvns();
	my $soapele    = $self->_get_soapelens();
	my $endpoint   = $self->_get_endpoint();
	my $asyncuuid  = ($self->_get_async() ? $self->_set_uuid() : '');
	my $soapaction = $self->_get_soapaction();

	$self->{'contuuid'} = $self->_set_uuid();
	$self->{'mimeuuid'} = $self->_set_uuid();

	my $request_header = "--MIMEBoundaryurn_uuid_$self->{'mimeuuid'}\r\nContent-Type: application/xop+xml; charset=UTF-8; type=\"application/soap+xml\"\r\nContent-Transfer-Encoding: binary\r\nContent-ID: <0.urn:uuid:$self->{'contuuid'}>\r\n\r\n";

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
        <RetrieveDocumentSetRequest xmlns="urn:ihe:iti:xds-b:2007"
            xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
            <DocumentRequest>
EOH
	if ( $self->_get_xca() ) {
$request .=<<"EOH";
                <HomeCommunityId>$homeid</HomeCommunityId>
EOH
	}

$request .=<<"EOH";
                <RepositoryUniqueId>$repuuid</RepositoryUniqueId>
		<DocumentUniqueId>$docid</DocumentUniqueId>
            </DocumentRequest>
        </RetrieveDocumentSetRequest>
    </$soapenv:Body>
</$soapenv:Envelope>
EOH
	my $mime_boundary = "\r\n--MIMEBoundaryurn_uuid_$self->{'mimeuuid'}--\r\n";

	return $request_header.$self->_strip_xml_chars($request).$mime_boundary;
}

## Returns content UUID for soap header
##
## Parameters 1
##
## 1. object
##
sub get_content_uuid {
	my $self = shift;
	return $self->{'contuuid'};
}

## Returns mime UUID for soap header
##
## Parameters 1
##
## 1. object
##
sub get_mime_uuid {
	my $self = shift;
	return $self->{'mimeuuid'};
}

## Parameter
## 	$AUTOLOAD - global
##
sub AUTOLOAD {
	my ( $self, $xml ) = @_;
	
	if ( $AUTOLOAD =~ /HIE\:+RetrieveDocument\:+_get_(.*)/ ) {
		return $options->{$1};
	} elsif ( $AUTOLOAD =~ /HIE\:+RetrieveDocument\:+_strip_xml_chars/i ) {
		## removes all carriage return x0D, line feed x0A and multiple spaces from xml content
		##
		$xml =~ s/\x0D|\x0A/ /g;
		$xml =~ s/>\s+</></g;
		$xml =~ s/\s+/ /g;
		return $xml;
	} elsif ( $AUTOLOAD =~ /HIE\:+RetrieveDocument\:+_set_uuid/ ) {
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
