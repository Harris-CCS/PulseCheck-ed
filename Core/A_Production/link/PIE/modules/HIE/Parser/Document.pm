## this package is designed to parse HTTP response
## from the XDS retrieve document query.  It will 
## create an array of hash refs and each hash will
## be unique to the document that was retrieved
##
package HIE::Parser::Document;

our $AUTOLOAD;

## Global declarations
## 
my $document;
my $singleton;

## Global Hash refs
##
my $status = {};

use strict;
use HIE::Parser;
use CGI qw/unescape/;
use XML::XPath;
use MIME::Base64;

use constant {
	'NO'      => 0,
	'YES'     => 1,
	'FAIL'    => 0,
	'SUCCESS' => 1,
};

## Constructor - creates object
##
## Parameters 1
## 1. class
##
## returns (object or undef)
##
sub new {
	my $class = shift;

	unless ( ref $singleton eq 'HIE::Parser::Document' ) {
		$singleton  = {};
		eval {
			bless( $singleton, $class );
		};
		die $@ if $@;
	}

	return $singleton;
}

## parameters - 2
##	1. object
##	2. document content
##
## returns
##	success - returns hash ref
##	failure - undef
##
sub parse {
	my ( $self, $cont ) = @_;

	## reset status hash and $document variable
	##
	$self->reset();

	## finds envelope content and parses document
	##
	my $response = $self->_parse_response_content($cont);

	my $return_val = undef;

	if ( $response && $document && $self->_get_mimetype_setting() ) {
		$return_val = {
			'document' => $document,
			'mimetype' => $self->_get_mimetype_setting()
		};
	}

	return $return_val;
		
}

## This will parse the response from the retrieve document query.
## It will determine how the document was sent back which is 
## embedded in metadata response or as an attachment linked by
## a UUID value
##
## parameters 2
## 	1. object
## 	2. xml content
##
## returns boolean  
##
sub _parse_response_content {
	my ( $self, $cont ) = @_;

	## Find envelope content and file attachment 
	##
	my ($response, $attachment) = $cont =~ /(<\w+\:envelope.*?envelope>)(.*)/is;

	## Envelope response with stripped name spaces
	##
	$response = $self->strip($response);

	## Call back set the envelope response
	##
	HIE::Parser::set_metadata($response);

	eval {
		## Sets the $status hash flags query, mimetype and decode  
		##
		$self->_set_status($response);
	};

	unless ( $@ ) {
		my $doc_content = ( $self->_get_decode_status() ? $document : $attachment );

		eval {
			## this will populate the package variable $document
			##
			unless ( $self->_parse_document($doc_content) ) {
				return FAIL;
			};
		};
	}

	if ( $@ ) {
		print STDERR __PACKAGE__."::_parse_response_content() failed - $@\r\n";
		$self->reset();
		return FAIL;
	}

	return SUCCESS;
}

## Sets the status of query and the decode -> success or fail - boolean
## This is used with a retrieve document query.  It will set two 
## boolean flags (status & decode) in the $status hash.
##
## Parameters
##	1. object
## 	2. xml query results
##
## results - sets status key values in $status global hash
##	1. decode   boolean
##	2. mimetype (document mimeType)
##
sub _set_status {
	my ( $self, $cont ) = @_;

	## XPATHs to document meta data
	##
	my $xpath_status   = '/Envelope/Body/RetrieveDocumentSetResponse/RegistryResponse/@status';
	my $xpath_include  = '/Envelope/Body/RetrieveDocumentSetResponse/DocumentResponse/Document/Include';
	my $xpath_mimetype = '/Envelope/Body/RetrieveDocumentSetResponse/DocumentResponse/mimeType';

	my $parser_obj = $self->_get_xpath_parser($cont);

	## Parses status of query either success or failure
	##
	unless ( $parser_obj->find($xpath_status)->string_value =~ /success/i ) {
		print STDERR __PACKAGE__."::_set_status() -> Retrieve document query failed"."\r\n$cont\r\n";
		die __PACKAGE__."::_set_status() Retrieve document query failed";
	};

	## This setting determines if the document has a include path which
	## means that it will not have to be base64 decoded  
	##
	my $node_object = ($parser_obj->find($xpath_include)->get_nodelist)[0];

	## If include is present get the UUID value linked to document
	## use to deterimine if document is an attachemnt or if the 
	## document has to be base64 decoded
	##
	if ( defined $node_object ) {
		$status->{'decode'}     = NO;
		$status->{'attachment'} = CGI::unescape(($node_object->getAttributes())[0]->string_value);
		$status->{'attachment'} =~ s/^.*?\:(.*)/$1/;
	} else {
		$status->{'decode'} = YES;

		## XPath to document contents
		##
		my $xpath      = '/Envelope/Body/RetrieveDocumentSetResponse/DocumentResponse/Document';
		my $doc_object = ($parser_obj->find($xpath)->get_nodelist)[0];

		## set global package variable 
		##
		$document = $doc_object->string_value;
	  }

	## parse and set document type i.e. xml, text, pdf ...
	##
	$status->{'mimetype'} = $parser_obj->find($xpath_mimetype)->string_value;

	return SUCCESS;
}

## parameters 2
## 	1. object
## 	2. xml content
##
## return boolean
##	1. SUCCESS (1)
##	2. FAIL    (0)
##
sub _parse_document {
	my ( $self, $cont ) = @_;

	## Parse xml doc and return it
	##
	if ( $self->_get_decode_status() ) {
		## this means base64 content appeared
		## between the <document ../> tags
		##
		$document = $self->_base64_decode();
	} else {
		## this is for the document attachment
		##
		my $cid = $self->_get_attachment_cid();
		$cont   =~ /(^.*$cid.*?\x0D)(.*)--.*--/si;
		$document  = $2;

		## Just in case get rid of any mime boundaries
		## some XDS systems return mime boundaries without -- signs
		##
		$document =~ s/-+$//ig;
		$document =~ s/^\s+//;

		## make sure parse was successful, somehow regex failed
		## and soap envelope is still part of message
		##
		if ($document =~ /<.*envelope.*envelope>/ig) { 
			print STDERR __PACKAGE__."::_parse_document() -> Failed to parse document contents".$self->_get_mimetype_setting()."\r\n$cont\r\n";
			HIE::Parser::set_error({'0' => {'doctype' => $self->_get_mimetype_setting(),'error' => 'Failed to parse document contents'}});
			$document = '';
			return FAIL;
		}

		$status->{'attachmentheader'} = $1;
		$status->{'attachmentheader'} =~ /(^.*)Content-Transfer-Encoding\:(.*)?content/si;

		## encoding type binary, base64
		##
		my $transfer_encoding = $2;

		## if encoding is base64 contents need to be decoded
		## otherwise it should be binary in which case the 
		## document content returned should just be written out
		## in binary mode
		##
		if ( $transfer_encoding =~ /base64/ig ) {
			$document = $self->_base64_decode();
		}
	}

	return SUCCESS;
}

## parameters 2
## 	1. object
## 	2. xml content
##
## returns decoded contents of global $document variable  
##
sub _base64_decode {
	my ( $self ) = @_;
	return decode_base64($self->_get_document());
}

## parameters 2
##	1. object
##	2. xml
##
## returns XML::XPath object
##
sub _get_xpath_parser {
	my ( $self, $xml ) = @_;

	my $parser;

	eval{
		$parser = XML::XPath->new(xml => $xml);
	};

	if ($@) {
		die __PACKAGE__."::_get_xpath_parser() failed to create xpath object $@";
	}

	return $parser;
}

## Parameters 2
##	1 - object
##
sub AUTOLOAD {
	my ( $self, $xml ) = @_;
	
	if ( $AUTOLOAD eq 'HIE::Parser::Document::reset' ) {
		## reset results hash and status hash 
		##
		$document = '';
		map{ $status->{$_} = ''; } keys %{$status};
	} elsif ( $AUTOLOAD =~ /HIE\:+Parser\:+Document\:+_get_(mimetype|decode|attachment|attachmentheader)_/ ) {
		return $status->{$1};
	} elsif ( $AUTOLOAD =~ /HIE\:+Parser\:+Document\:+_get_document/ ) {
		return $document;
	} elsif ( $AUTOLOAD eq 'HIE::Parser::Document::strip' ) {
		$xml =~ s/<\w+:(.*?)>/<$1>/g;
		$xml =~ s/<\/\w+:(.*?)>/<\/$1>/g;
		$xml =~ tr/\x0D|\x0A//d;
		return $xml;
	} else {
		die "\$AUTOLOAD undefined";
	  }
}

## Destroys SINGLETON "object"
##
sub DESTROY {
	my $self   = undef;
	$singleton = undef;
	1;
};

1;
