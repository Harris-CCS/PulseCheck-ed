## Loads HL7 and HIE CCD/CDA XML mapping 
##
##  public methods
##    new() - constructor creates TPED::Parse::Map instance
##    parse() - public will use mapping object to parse data into array of hashes
##
##  private methods
##    _init() - creates TPED::Parse properties 
##
package TPED::Parse;

use strict;
use TPED;
use base 'TPED';
use XML::XPath;
use XML::Simple;
use TPED::Parse::Map;
use TPED::Parse::Document;
use Scalar::Util qw(blessed);

## OID's that identify document type i.e. CCD, CCDA
use constant DOCUMENT_TYPES => {
                                 '2.16.840.1.113883.10.20.1'      => 'ccd',
                                 '2.16.840.1.113883.10.20.22.1.1' => 'ccda'
                               };

## this xpath is the same for all documents derived from CDA
use constant XPATH_TO_DOCUMENT_OIDS => '/ClinicalDocument/templateId/@root';

## new() - constructor creates TPED::Parse::Map instance
##
## parameters
##   1. class ( TPED::Parse )
##   2. hash
##     c. interface_type - ( hie or hl7 ) indicates interface version being mapped 
##
## return
##  TPED::Parse instance
##
sub new {
  my ( $class, %args ) = @_;
  my $self = bless( {}, $class );
  return $self->_init( %args );
}

## sub _init() - creates TPED::Parse properties 
## 
## parameters
##   1. object ( TPED::Parse )
##   2. HASH
##     a. interface_type ( hl7 or hie )
##
## returns TPED::Parse instance
##
sub _init {
  my ( $self, %args ) = @_;

  if ( $args{ 'interface_type' } =~ /hl7/ ) {
    ## reserved for loading hl7 mapping
    ##
  } elsif ( $args{ 'interface_type' } =~ /hie/ ) {
      $self->set( 'interface_type' => 'hie' );
      $self->set( 'map' => TPED::Parse::Map->new( %args ) );
  } else {
      die TPED::Exception->new( 'error_message' => __PACKAGE__ . '::_init() invalid parameter interface_type: ' . $args{ 'interface_type' } );
    }

  return $self;
}

## parse() - public will use mapping object to parse data into array of hashes
##
## parameters
##   1. object ( TPED::Parse )
##   2. HASH
##     a. interface   - ( ccd,ccda,... )
##     b. section     - ( "OPTIONAL" - allergies, medications, ... OR empty returns hash of all sections)
##     c. xml_content -  XML ( ccd, ccr, cda ) content from XML::Simple parse or HASH ref
##
## returns
##  TPED::Parse::Document instance
##
sub parse {
  my ( $self, %args ) = @_;

  my $document_object;

  if ( $self->get_interface_type() =~ /hl7/ ) {
    ## reserve for load hl7 mapping
    ##
  } elsif ( $self->get_interface_type() =~ /hie/ ) {
    ## Parse XML clinical data content
    ##
    $document_object = TPED::Parse::Document->new();

    unless ( exists $args{ 'interface' } && $args{ 'interface' } =~ /\S/ ) {
      ## Get document type dynamically
      $args{ 'interface' } = $self->_get_document_type(%args);
      unless( defined $args{ 'interface' } ) {
        die TPED::Exception->new( 'error_message' => __PACKAGE__ . '::Parse() failed to get document type undef value returned' );
      }
    }

    eval {
      $document_object->parse_document(
                                       %args,
                                       'interface_type' => $self->get_interface_type(),
                                       'map'            => $self->map()
                                      );
    };
  }

  return $document_object;

}

## _get_document_type() - This function will determine what type of documet was retrieved i.e. CCD, CCDA
##
## parameters
##   1. object ( TPED::Parse )
##   2. HASH
##     a. xml_content -  XML ( ccd, ccda ) content from XML::Simple parse or HASH ref
##
## returns 
##   success - string
##   failure - undef
##
sub _get_document_type {
  my ( $self, %args ) = @_;

  my $xpath_object = XML::XPath->new( 'xml' => $args{ 'xml_content'} );

  unless( ref $xpath_object eq 'XML::XPath' ) {
    die TPED::Exception->new( 'error_message' => __PACKAGE__ . '::_get_document_type() failed to create XML::XPath object' );
  }

  ## find all root template ids
  my $nodeset = $xpath_object->find( XPATH_TO_DOCUMENT_OIDS() );

  ## loop through results and return document type for matching OID
  foreach my $node ( $nodeset->get_nodelist ) {
    my $document_oid_id = $node->string_value;
    if ( exists DOCUMENT_TYPES->{ $document_oid_id } ) {
      return DOCUMENT_TYPES->{ $document_oid_id };
    }
  }

  return undef;
}

1;
