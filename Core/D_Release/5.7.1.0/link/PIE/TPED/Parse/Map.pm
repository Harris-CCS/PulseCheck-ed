## This class will create a TPED:Parse::Map object with properties
## that can access map rules defined in either the hiemap.xml or n.xml
## configuration files.  Each map object has access methods for retrieving
## property values.
##
##
## Public methods
##   new - creates instance of TPED::Parse::Map
##   get_template_rules - access method for returning list of template map rule objects
##   is_interface_mapped - checks current argument to see if mapping was configured
##
## Private methods
##   _get_xml_simple - local access method for package global variable
##   _get_hie_map_rules - local access method for map rule list
##   _map_hie_rules - local access method for creating TPED::Parse::Map::Rule object 
##   _set_hie_template_rules - local access method for sets template rule list 
##   _set_hie_map_rules - local access method for creating list of ...::Rule objects 
##   _set_xml_simple - local access method for creating XML::Simple object
##
##
package TPED::Parse::Map;

use strict;
use TPED;
use XML::Simple;
use base 'TPED::Parse';
use TPED::Parse::Map::Rule;


## Package Globals
##
##  1. XML::Simple object ( $xml_simple )
##  2. hiemap.xml parsed by XML::Simple object ( $hie_map_rules )
##
my $xml_simple;
my $hie_map_rules;

## Local private access methods for package globals
##
sub _get_xml_simple    { $xml_simple };
sub _get_hie_map_rules { $hie_map_rules };

## Boolean constants used for function returns
##
use constant {
  'FAIL'    => 0,
  'SUCCESS' => 1
};

## new() - constructor creates TPED::Parse::Map instance
##
## parameters
##   1. class ( TPED::Parse::Map )
##   2. hash
##     a. rules_file     - ( optional ) file system path to hiemap.xml configuration file
##     c. interface_type - ( hie or hl7 ) indicates interface version being used 
##
## return
##  FAIL    - TPED::Excepetion object
##  SUCCESS - TPED::Parse::Map object
##
sub new {
  my ( $class, %args ) = @_;

  ##
  ## interface_type - ( hl7 | hie )
  ##
  unless ( exists $args{ 'interface_type' } && $args{ 'interface_type' } =~ /hie|hl7/i ) {
    die TPED::Exception->new( 'error_message' => __PACKAGE__.'::new() - parameter interface_type invalid: ' . $args{ 'interface_type' } );  
  }

  ## Create object instance
  ##
  my $self = bless( {}, $class );

  return ( $args{ 'interface_type' } =~ /hie/i ?
           $self->_map_hie_rules( 'interface' => $args{ 'interface' } ) :
           $self->_map_hl7_rules( 'interface' => $args{ 'interface' } ) );
}

## _map_hie_rules() - sets properties for map rules
##
## parameters - 2
##
##   1. object ( TPED::Parse::Map )  
##   2. hash  
##     a. rules_file - ( optional ) full path to hiemap.xml file 
##
## return
##  success - TPED::Parse::Map object
##  failure - TPED::Exception object
##
sub _map_hie_rules {
  my ( $self, %args ) = @_;

  ## Is XML::Simple set?
  ##
  unless( ref $self->_get_xml_simple() eq 'XML::Simple' ) {
    unless( $self->_set_xml_simple() ) {
      die TPED::Exception->new( 'error_message' => __PACKAGE__ . ' - Failed to create XML::Simple instance' );
    }
  }

  my $hie_map_rules_file = $args{ 'rules_file' } || TPED::SHARE_ROOT() . "\\link\\pie\\config\\hiemap.xml";

  eval {
    ## package global variable setting
    ##
    $hie_map_rules = $self->_get_xml_simple()->XMLin( $hie_map_rules_file );
  };

  ## If exception here throw it
  ##
  if ( $@ ) {
    die TPED::Exception->new( 'error_message' => __PACKAGE__ . $@ );
  }

  ## Create a section and interface list and add to object properties
  ##   $interface - ccd, cda, ccr
  ##   $section - problems, medications, allergies, ...
  ##
  my $properties     = {};
  my $interface_list = [];

  for my $interface ( keys % { $hie_map_rules->{ 'instance' }->{ 'path' } } ) {
    my $section_list = [];
    push ( @ { $interface_list }, $interface );
    for my $section ( keys % { $hie_map_rules->{ 'instance' }->{ 'path' }->{ $interface } } ) {
      push ( @ { $section_list }, $section );
    }
    $properties->{ $interface } = $section_list;
    $self->set( 'section_list' => $properties );
  }
  
  $self->set( 'interface_list' => $interface_list );

  ## Creates all template and map rule objects for each interface and section
  ##  1. map rules      - hold xpath data and key/value pair names representing data
  ##  2. template rules - hold xpath root data and section OID identifiers 
  ## 
  for my $interface ( keys % { $hie_map_rules->{ 'instance' }->{ 'path' } } ) {
    $self->_set_hie_map_rules( 'interface' => $interface );
    $self->_set_hie_template_rules( 'interface' => $interface );
  }
  return $self;
}

## _set_hie_template_rules() - creates properties for all hiemap section template and root key/values
## 
## parameters
##   1. object - ( TPED::Parse::Map )
##   2. HASH
##     a. interface - ( ccd or cda or ccr ) 
##
## no return
##
sub _set_hie_template_rules {
  my ( $self, %args ) = @_;

  my $hie_map_rules       = $self->_get_hie_map_rules();
  my $template_rules_hash = {};

  for my $section ( keys % { $hie_map_rules->{ 'instance' }->{ 'path' }->{ $args{ 'interface' } } } ) {
    my $template_properties = {};

    ## Add XPATH roots to template_properties hash 
    ##
    for my $rule ( @ { $hie_map_rules->{ 'instance' }->{ 'path' }->{ $args{ 'interface' } }->{ $section }->{ 'rule' } } ) {
      if (  exists $rule->{ 'root' } ) { 
        my $root_hash = {};
        my $root_list = {};
        for my $entry ( @ { $rule->{ 'root' } } ) {
          $root_list->{ $entry->{ 'code' } } = {
                                                'root_xpath'  => $entry->{ 'value' },
                                                'node_xpath'  => $entry->{ 'nodepath' } };
        }
        $template_properties->{ 'root_xpath_list' } = $root_list;
        last;
      }
    }

    ## Add section template ID's to template_properties hash as a list
    ##
    for my $rule ( @ { $hie_map_rules->{ 'instance' }->{ 'path' }->{ $args{ 'interface' } }->{ $section }->{ 'rule' } } ) {
      if (  exists $rule->{ 'templateid' } ) { 
        for my $entry ( @ { $rule->{ 'templateid' } } ) {
          unless ( exists $template_properties->{ 'template_id_path' } ) {
            $template_properties->{ 'template_id_node_path' } = $entry->{ 'idxmlpath' };
          } 
          if ( exists $template_properties->{ 'template_id_list' } ) {
            push( @ { $template_properties->{ 'template_id_list' } }, $entry->{ 'value' } );
          } else {
              $template_properties->{ 'template_id_list' } = [];
              push( @ { $template_properties->{ 'template_id_list' } }, $entry->{ 'value' } );
            }
        }
      }
    }

    ## Set TPED::Parse::Map instance property - $section_template
    ##
    $template_rules_hash->{ $section } = TPED::Parse::Map::Rule->new( % { $template_properties } );
  }

  $self->{ 'template_rules' }->{ $args{ 'interface' } } = $template_rules_hash ;

  return;
}

## get_template_rules() - property accessor 
##
## parameters
##   1. object - ( TPED::Parse::Map )
##   2. HASH
##     a. interface - ( ccd or cda or ccr ) 
##     a. section   - ( problems, medications, allergies, ... ) 
##
## return
##  template_rule property value
##
sub get_template_rules {
  my ( $self, %args ) = @_;

  my $interface = $args{'interface'}; ## ccd,cda,ccr
  my $section   = $args{'section'}; ## problems,allergies,medications,...

  my $interface_property = $self->template_rules( 'interface' => $interface );

  if ( exists $args{'section'} && $args{ 'section' } =~ /\S/ ) {
    return { $args{ 'section' } => $interface_property->{ $args{ 'section' } } };
  } else { 
      return $interface_property;
    }
}

## _set_hie_map_rules() - creates section_map property for all hiemap section map rule entries 
##   - section example is proceedures, medications, allergies, problemlist, ...
##
## parameters
##   1. object - ( TPED::Parse::Map )
##   2. HASH
##     a. interface - ( ccd or cda or ccr ) 
##
## no return
##
sub _set_hie_map_rules {
  my ( $self, %args ) = @_;

  my $hie_map_rules = $self->_get_hie_map_rules();

  my $map_rules_hash = {};
  for my $section ( keys % { $hie_map_rules->{ 'instance' }->{ 'path' }->{ $args{ 'interface' } } } ) {
    ## Create TPED::Parse::Map instance property - section_map_rules
    ##
    my $map_rules = [];

    for my $rule ( @ { $hie_map_rules->{ 'instance' }->{ 'path' }->{ $args{ 'interface' } }->{ $section }->{ 'rule' } } ) {
      if (  exists $rule->{ 'type' } && $rule->{ 'type' } eq 'map' ) { 
        push ( @ { $map_rules }, TPED::Parse::Map::Rule->new( 
                                                     'fields'     => $rule->{ 'tofield' },
                                                     'nodepath'   => $rule->{ 'xmlpath' },
                                                     'root_xpath' => $rule->{ 'code' } ) );
      }
    }

    $map_rules_hash->{ $section } = $map_rules;
  }

  $self->{ 'map_rules' }->{ $args{ 'interface'} } = $map_rules_hash;

  return;
}

## _set_xml_simple() - Sets global XML::Simple global variable $xml_simple 
##
## parameters
##   1. TPED::Parse::Map object
##
## return ( boolean )
##
sub _set_xml_simple {
  my ( $self ) = @_;

  eval {
    $xml_simple  = new XML::Simple(
      'KeyAttr'	      => '',
      'KeepRoot'      => 1,
      'ForceArray'    => [ 'rule', 'root', 'templateid', 'drugdb', 'destination' ],
      'SuppressEmpty' => 1
    );
  };


  if ( $@ ) {
    print STDERR '[' . $self->error_time() . '] ' . __PACKAGE__ ."::_set_xml_simple() Failed to create XML::Simple object $@\r\n";
    return FAIL;
  }

  return ( ref $xml_simple eq 'XML::Simple' ? SUCCESS : FAIL );
}

## _is_interface_mapped() - validates parameter 'interface' against index of interfaces mapped from hiemap.xml
##    a. This makes sure that there was mapping configured for the interface about to be processed
## 
## parameters
##   1. object - ( TPED::Parse::Map )
##   2. HASH
##     a. interface - ( ccd, cda, ccr, adt, mfu, results, stats, ... ) 
##
## return ( boolean )
##
sub is_interface_mapped {
  my ( $self, %args ) =  @_;

  for my $interface ( @ { $self->interface_list() } ) {
    if ( index( $interface, $args{ 'interface' } ) > -1 ) {
      return SUCCESS;
    }
  }
  return FAIL;
}

1;

__END__
