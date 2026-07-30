## XDS FindDocuments class 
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
## _reset   - clears all values from $options hash
## _init()  - sets attributes off the object 
## _get_(*) - returns value for key match from $options hash
##
package HIE::FindDocuments;

our $AUTOLOAD;

my $singleton;
my $options = {};

use strict;
use Data::UUID;
use HIE::Time;

use constant FD_UUID     => 'urn:uuid:14d4debf-8f97-4251-9a74-a90016b0af0d';
use constant SOAP_ACTION => 'urn:ihe:iti:2007:RegistryStoredQuery';

## Constructor - creates object
##
## Parameters 2
## 1. class
## 2. hash ref
##
sub new {
	my $class = shift;
	my $args  = shift;

	unless ( ref $singleton eq 'HIE::FindDocuments' ) {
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

	## Required - Patient Identifier 
	##
	if ( exists $args->{'person'} && $args->{'person'} ) {
		unless ( $args->{'person'} =~ /\w\^+.*&amp;/i ) {
			die __PACKAGE__."::_init() HIE Registry Person ID not formatted correctly - $args->{'person'}";
		}
		$options->{'person'} = $args->{'person'};
	} else {
		die __PACKAGE__."::_init() HIE Registry Person ID missing";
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

	## Optional last request time
	##
	if ( exists $args->{'lastreqtime'} && $args->{'lastreqtime'} =~ /\S/ ) {
		$options->{'lastreqtime'} = $args->{'lastreqtime'};
	} else {
		$options->{'lastreqtime'} = 0;
	  }

	## Optional XCA cross gateway access
	##
	if ( exists $args->{'xca'} && $args->{'xca'} ) {
		$options->{'xca'} = $args->{'xca'};
	}

	return $self;
}

## get_meta() - main public method for returning meta data
##
## Parameters 2
##
## 1. object
##
sub get_meta {
	my $self        = shift;
	my $schemas     = $self->_get_schema();
	my $soapenv     = $self->_get_soapenvns();
	my $soapele     = $self->_get_soapelens();
	my $endpoint    = $self->_get_endpoint();
	my $personid    = $self->_get_person();
	my $xcaquery    = $self->_get_xca();
	my $asyncuuid   = ($self->_get_async() ? $self->_set_uuid() : '');
	my $soapaction  = $self->_get_soapaction();
	my $lastreqtime = $self->_get_lastreqtime();

	## Determine UUID and return type
	##	
	my $uuid        =  FD_UUID ;
	my $returntype  = 'LeafClass';
	my $currenttime = '';

## Return soap request message
##
my $metadata =<<"EOH";
<?xml version="1.0" encoding="UTF-8"?>
<soapenv:Envelope $schemas>
   <soapenv:Header>
      <wsa:To>$endpoint</wsa:To>
      <wsa:MessageID>urn:uuid:$asyncuuid</wsa:MessageID>
      <wsa:Action>$soapaction</wsa:Action>
EOH
	if ( $self->_get_async() ) {
		$metadata .= '      <wsa:ReplyTo>'.$self->_get_replyto().'</wsa:ReplyTo>'."\n";
	}

$metadata .=<<"EOH";
   </soapenv:Header>
   <soapenv:Body>
    <query:AdhocQueryRequest xmlns:query="urn:oasis:names:tc:ebxml-regrep:xsd:query:3.0"
            xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
            xmlns:rs="urn:oasis:names:tc:ebxml-regrep:xsd:rs:3.0"
            xmlns="urn:oasis:names:tc:ebxml-regrep:xsd:rim:3.0">
          <query:ResponseOption returnComposedObjects="true" returnType="LeafClass"/>
             <AdhocQuery id=\"$uuid\">
               <Slot name="\$XDSDocumentEntryPatientId">
                 <ValueList>
                   <Value>'$personid'</Value>
                 </ValueList>
               </Slot>
               <Slot name="\$XDSDocumentEntryStatus">
                 <ValueList>
                   <Value>('urn:oasis:names:tc:ebxml-regrep:StatusType:Approved')</Value>
                 </ValueList>
               </Slot>
EOH
	if ( $lastreqtime ) {
		my $currenttime = HIE::Time::utc_hl7();
$metadata .=<<"EOH";
               <Slot name="\$XDSDocumentEntryCreationTimeFrom">
                 <ValueList>
                   <Value>$lastreqtime</Value>
                 </ValueList>
               </Slot>
               <Slot name="\$XDSDocumentEntryCreationTimeTo">
                 <ValueList>
                   <Value>$currenttime</Value>
                 </ValueList>
               </Slot>
EOH
	}

$metadata .=<<"EOH";
         </AdhocQuery>
       </query:AdhocQueryRequest>
    </soapenv:Body>
</soapenv:Envelope>
EOH
	## reset $option hash values
	##
	$self->_reset();

	return $self->_strip_xml_chars($metadata);
}

## Parameter
## 	$AUTOLOAD - global
##
sub AUTOLOAD {
	my ( $self, $xml ) = @_;
	
	if ( $AUTOLOAD eq 'HIE::FindDocuments::_reset' ) {
		## reset results hash and status hash 
		##
		map{ $options->{$_} = ''; } keys %{$options};
	} elsif ( $AUTOLOAD =~ /HIE\:+FindDocuments\:+_get_(.*)/ ) {
		return $options->{$1};
	} elsif ( $AUTOLOAD =~ /HIE\:+FindDocuments\:+_strip_xml_chars/i ) {
		## removes all carriage return x0D, line feed x0A and multiple spaces from xml content
		##
		$xml =~ s/\x0D|\x0A/ /g;
		$xml =~ s/>\s+</></g;
		$xml =~ s/\s+/ /g;
		return $xml;
	} elsif ( $AUTOLOAD =~ /HIE\:+FindDocuments\:+_set_uuid/ ) {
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
