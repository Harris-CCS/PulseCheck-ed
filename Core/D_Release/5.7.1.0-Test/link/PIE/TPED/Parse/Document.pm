## Creates all reference and clinical document data access methods
##
##  public methods
##    new()            -  creates instance of class
##    parse_document() - parses document returns class object
##
##  private methods
##    _map_references()   - finds all references in XML document sets properties
##    _map_section()      - maps xml clinical document section i.e. ( allergies, medications, problems )
##    _map_header()       - maps xml clinical document header data
##    _reference_check()  - checks section data values to see if it is a reference and translate to the correct value 
##    _check_section_id() - used to verify that sections template root ID value
##
package TPED::Parse::Document;

use strict;
use XML::XPath;
use File::Path;
use base 'Exporter';
use TPED::Exception;
use base 'TPED::Parse';

## Constants boolean
##
use constant {
  'FAIL'    => 0,
  'SUCCESS' => 1,
  'BLANK'   => ''
};

## Exported class methods
##
our @EXPORT = qw( parse_document );

## new() - creates a instance of TPED::Parse::Document
##
## Parameters
##   1. class name ( TPED::Parse::Document )
##
## return
##   TPED::Parse::Document instance
##
sub new {
  my ( $class, %args ) = @_;
  my $self = bless( {}, $class );

  return $self;
}

## parse_document() - maps xml data using TPED::Parse::Map object with XML content
##
## Parameters
##   1. object ( TPED::Parse::Document )
##   2. HASH
##     a. map - TPED::Parse::Map object 
##     b. xml_content - XML string
##     c. interface - i.e. ccd, cda or ccr
##
## returns TPED::Parse::Document object
##
sub parse_document {
  my ( $self, %args ) = @_;

  unless ( $args{ 'map' }->is_interface_mapped( 'interface' => $args{ 'interface' } ) ) {
    die TPED::Exception->new( 'error_message' => __PACKAGE__.'::parse_document() parameter interface: ' . $args{ 'interface' } . ' not defined in mapping');
  }

  my $document     = {}; ## all mappings ##
  my $xpath_object = XML::XPath->new( 'xml' => $args{ 'xml_content'} );
  my %parameters   = ( 'interface' => $args{ 'interface' }, 'section' => $args{ 'section' } );
 
  ## Map all references
  ## 
  $self->set( 'reference' => $self->_map_references(
                                                     'map'            => $args{ 'map' },
                                                     'interface'      => $args{ 'interface' },
                                                     'xpath_object'   => $xpath_object )
                                                   );

  ## Map and create all document section data values
  ##
  my $template_rules = $args{ 'map' }->get_template_rules( %parameters );
  my $map_rules      = $args{ 'map' }->map_rules( %parameters );

  ## Map all document section data values
  ##
  for my $section_name ( keys % { $template_rules } ) {
    if ( $section_name =~ /references/i ) {
      next;
    }

    my $map_rules = $args{ 'map' }->map_rules(
                                               'interface' => $args{ 'interface' },
                                               'section'   => $section_name
                                             );

    my $template_rule = $template_rules->{ $section_name };
    my $root_list     = $template_rule->get_root_xpath_list();

    for my $root ( sort keys % { $root_list } ) {
      my $section_xpath = $root_list->{ $root }->{ 'root_xpath' };
      for my $template_id ( @ { $template_rule->get_template_id_list() } ) {
        for my $section ( $xpath_object->find( $section_xpath )->get_nodelist ) {
          ## Document headers are mapped every time 
          ##
          if ( $section_name =~ /header/ ) {
            $document->{ $section_name } = $self->_map_header(
                                             'section_name'  => $section_name,
                                             'xpath_object'  => $xpath_object,
                                             'section_xpath' => $section_xpath,
                                             'map_rules'     => $map_rules
                                            );

            ## Set object property with section name key header
            ##
            $self->set( $section_name => $document->{ $section_name } );
            last;
          }

          ## Validates that the section allergies, medications, problems, ... has been mapped
          ##
          unless ( $self->_check_section_id(
                                             'section'           => $section,
                                             'template_id'       => $template_id,
                                             'template_id_xpath' => $template_rule->template_id_node_path() )
                                           ) {
            next;
          }
          ## Map clinical document section data
          ##
          $document->{ $section_name } = $self->_map_section(
                                            'root'            => $root,
                                            'section'         => $section,
                                            'map_rules'       => $map_rules,
                                            'section_name'    => $section_name,
                                            'root_node_xpath' => $root_list->{ $root }->{ 'node_xpath' }
                                           );

         ## Set object property with section name key
         ##
         $self->set( $section_name => $document->{ $section_name } );
        }
      }
    }
  }

  ## This is for previous logic from hie parser
  ##
  $self->_set_parsed_document_property( 'template_rules' => $template_rules );

  ## Return ...::Document object
  ##
  return $self;
}

## _set_parsed_document_property() - private,  creates parsed_document property
##
## parameters
##   1. object
##   2. hash 
##     a. template rules hash ref
##
## no return
##
sub _set_parsed_document_property {
  my ( $self, %args ) = @_;

  ## This is for previous logic from hie parser where one global entry
  ## pointing to all sections must be defined
  ##
  my $all_sections = {};

  for my $section_name ( keys % { $args{ 'template_rules' } } ) {
    my $function = 'get_' . $section_name;
    if ( exists $self->{ $section_name } && scalar( keys % { $self->{ $section_name } } ) ) {
      $all_sections->{ $section_name } = $self->${function}()->{ $section_name };
      $self->set( $section_name => $self->${function}()->{ $section_name } );
    } else {
       $all_sections->{ $section_name } = [];
      } 
  }

  ## Set parsed_docuemnt property
  ##
  $self->set( 'parsed_document' => $all_sections );
}

## _map_references() - private, finds all defined references creates hash 
##
## parameters
##   1. object
##   2. hash 
##     a. map_rules object
##     b. template_rules object
##     c. XPATH object
##
## returns hash ref
##
##
sub _map_references {
  my ( $self, %args ) = @_;

  ## Section in hiemap.xml 
  ##
  my $section_name = 'references';

  my $template_rules = $args{ 'map' }->get_template_rules( 'interface' => $args{ 'interface' },
                                                           'section'   => $section_name );

  my $map_rules = $args{ 'map' }->map_rules( 'interface' => $args{ 'interface' },
                                             'section'   => $section_name );


  my $root_list = $template_rules->{ $section_name }->get_root_xpath_list();

  ## return value
  ##
  my $references = {};

  for my $root ( sort keys % { $root_list } ) {
    my $section_xpath = $root_list->{ $root }->{ 'root_xpath' };
    for my $section ( $args{ 'xpath_object' }->find( $section_xpath )->get_nodelist ) {
      my $node_xpath = $root_list->{ $root }->{ 'node_xpath' };
      for my $nodepath_section ( $section->find( $node_xpath )->get_nodelist ) {
        for my $rule ( @ { $map_rules } ) { ## array list of map rules
          unless ( $rule->root_xpath eq $root ) {
            next;
          }

          ## table tr looking for attribute ID
          ## also finds all td elements
          ##
          my $id_value  = $nodepath_section->find( $rule->nodepath )->string_value;
	  if ( $root eq 'root1' || $root eq 'root3' ) {
            if ( $id_value =~ /\S/ ) {
              for my $nodepath_section ( $nodepath_section->find( 'td' )->get_nodelist ) {
                 $references->{ $id_value } .= $nodepath_section->string_value . ' - ';
              }
            }
          } else {
            if ( $id_value =~ /\S/ ) {
              $references->{ $id_value } = $nodepath_section->string_value;
            }
          }
        }
      }
    }
  }

  return $references;
}

## _map_section() - private, creates map hash all discrete section values
##
## parameters
##   1. object
##   2. hash 
##     a. root             - defined in hiemap.xml for the section root1, root2, ...
##     b. section          - XML::XPath::Node::Element object 
##     c. section_name     - e.g. medications, allergies, problems, ... 
##     d. root_node_xpath  - XPATH to section in hiemap.xml 
##     e. map_rules object - array list of TPED::Parse::Map objects
##
## return
##   1. success hash ref either empty or populated
##
sub _map_section {
  my ( $self, %args ) = @_;

  my $entry_ctr = 0;
  my $property  = 'get_' . $args{ 'section_name' };
  my $results   = $self->${property}() || {};

  $args{ 'root_node_xpath' } =~ s/entry\///i;

  for my $entry_section ( $args{ 'section' }->find( 'entry' )->get_nodelist ) {
    for my $map_rule ( @ { $args{ 'map_rules' } } ) { ## array list of map rules
      unless( $map_rule->root_xpath() eq $args{ 'root' } ) {
        next;
      }

      my ( $xpath_uri, $map_value, $rule_ctr ) = ( '', '', 0 );

      my ( $key1, $key2 ) = split( /\./, $map_rule->fields(), 2);

      $key1 =~ tr/@//d;

      if ( $map_rule->fields() =~ /^@/ ) {
        ## Multiple entries
        ##
        unless (ref $results->{ $args{ 'section_name' } }->[$entry_ctr]->{ $key1 }->[$rule_ctr] eq 'HASH') {
          $results->{$args{ 'section_name' } }->[$entry_ctr]->{ $key1 }->[$rule_ctr] = {};
        }
      } else {
        ## Single entries
        ##
        unless (ref $results->{ $args{ 'section_name' } }->[$entry_ctr]->{ $key1 } eq 'HASH') {
          $results->{ $args{ 'section_name' } }->[$entry_ctr]->{ $key1 }->{ $key2 } = '';
        }
      }

      if ( $map_rule->fields() =~ /^@/ ) {
        for my $nodepath_section ( $entry_section->find( $args{ 'root_node_xpath' } )->get_nodelist ) {
          $map_value = $nodepath_section->find( $map_rule->nodepath )->string_value;
          if ( $results->{ $args{ 'section_name' } }->[ $entry_ctr ]->{ $key1 }->[ $rule_ctr ]->{ $key2 } =~ /\S/ ) {
            next;
          }

          if ( $map_value =~ /\S/ ) {
            $map_value = $self->_reference_check( 'value' => $map_value );
            $results->{ $args{ 'section_name' } }->[ $entry_ctr ]->{ $key1 }->[ $rule_ctr ]->{ $key2 } = $map_value;
          } else {
              $results->{ $args{ 'section_name' } }->[ $entry_ctr ]->{ $key1 }->[ $rule_ctr ]->{ $key2 } = '';
            }
          $rule_ctr++;
        }
      } else {
          $map_value = $entry_section->find( $args{ 'root_node_xpath' } . "/" . $map_rule->nodepath )->string_value;
          if ( $map_value =~ /\S/ ) {
            $map_value = $self->_reference_check( 'value' => $map_value );
            unless ( $results->{ $args{ 'section_name' } }->[ $entry_ctr ]->{ $key1 }->{ $key2 } =~ /\S/ ) {
              $results->{ $args{ 'section_name' } }->[ $entry_ctr ]->{ $key1 }->{ $key2 } = $map_value;
            }
          }
        }
    }
    $entry_ctr++;
  }

  return $results;
}

## _map_header() - private, xml clinical document header mapping 
##
## parameters
##   1. object
##   2. hash 
##     a. xpath_object     - XML::XPath object 
##     b. section_name     - e.g. medications, allergies, problems, ... 
##     c. map_rules object - array list of TPED::Parse::Map objects
##     d. section_xpath    - xpath to header values
##
## return
##   1. success hash ref either empty or populated
##
sub _map_header {
  my ( $self, %args ) = @_;

  ## Get any current mappings or set to empty hash ref
  ##
  my $results = $self->get_header() || {};

  ## array list of map rules
  ##
  for my $map_rule ( @ { $args{ 'map_rules' } } ) { ## array list of map rules
    unless( $map_rule->root_xpath() eq 'root' ) {
      next;
    }
    my ( $key1, $key2 ) = split( /\./, $map_rule->fields(), 2);
    my $xpath_uri = $args{ 'section_xpath' } . ( $args{ 'section_xpath' } !~ /.*\/$/ ? '/' : '' ) . $map_rule->nodepath() ;
    my $map_value = $self->_reference_check( 'value' => $args{ 'xpath_object' }->find( $xpath_uri )->string_value );
    $results->{ $args{ 'section_name' } }->[ 0 ]->{ $key1 }->{ $key2 } = $map_value;
  }

  return $results;
}

## _reference_check() - private, check and translate mapped values if value is a reference which starts with # 
##
## parameters
##   1. object
##   2. hash 
##     a. value - value found from XML::XPATH
##
## return ( always true )
##   a. mapped value from XML::XPATH
##   b. translated reference value
##
sub _reference_check {
  my ( $self, %args ) = @_;

  if ( $args{ 'value' } =~ /^#/ ) {
    $args{ 'value' } =~ tr/#//d;
    if ( $self->reference( 'reference' => $args{ 'value' } ) =~ /\S/ ) {
      return $self->reference( 'reference' => $args{ 'value' } );
    }
    return BLANK();
  }
 
  return $args{'value'};
}

## _check_section_id() - private, check to make sure document section id value is correct before mapping 
##
## parameters
##   1. object
##   2. hash 
##     a. section           - XML::XPath::Node::Element object 
##     b. template_id       - XML document sections template id value, identifies section i.e. allergies,medications, ... 
##     c. template_id_xpath - xpath root to element 
##
## return ( boolean )
##
sub _check_section_id {
  my ( $self, %args ) = @_;

  ## Find all templateId/root values for section
  ##
  for my $template_id_node ( $args{ 'section' }->find( $args{ 'template_id_xpath' } )->get_nodelist ) {
    if ( $template_id_node->string_value eq $args{ 'template_id' } ) {
      return SUCCESS;
    }
  }
  return FAIL;
}

## save() - public, saves content to a directory 
##
## parameters
##   1. object
##   2. hash 
##     a. content   - file content 
##     b. file_name - file content 
##     c. directory - directory where content is written to 
##     d. personid  - ( optional ) patients pulsecheck person id 
##
## return ( boolean )
##
sub save {
  my ( $self, %args ) = @_;

  unless( -d $args{ 'directory' } ) {
    unless( $self->_create_directory( %args ) ) {
      die TPED::Exception->new( 'error_message' => __PACKAGE__ . "::save() - Failed to create directory $args{ 'directory' }" );
    }
  }

  my $fo;
  unless ( open ( $fo, ">$args{ 'directory' }\\$args{ 'file_name' }" ) ) {
    print STDERR '[' . $self->error_time() . '] ' . __PACKAGE__ . "::save() personID: $args{ 'personid' } -- Failed to save file $args{ 'directory' }\\$args{ 'file_name' } $!\r\n";
    die TPED::Exception->new( 'error_message' => __PACKAGE__ . "::save() - Failed to save patients document personID: $args{ 'personid' } -- Failed to save file $args{ 'directory' }\\$args{ 'file_name' } $!" );
    return FAIL;
  }

  binmode $fo;
  print $fo $args{ 'content' };
  close $fo;
}

## Creates a directory path
##
## parameters
##  1. object
##  2. hash
##    a. directory - directory path
##
##  returns 1 for success
##  returns 0 for failure
##
sub _create_directory {
  my ( $self, %args ) = @_;

  unless( -d $args{ 'directory' } ) {
    eval{
      mkpath( $args{ 'directory' } );
    };

    if ( $@ ) {
      print STDERR '[' . $self->error_time() . '] ' . __PACKAGE__. '::_create_directory() Error - Failed to create directory ' . $args{ 'directory' } . "\r\n";
      return FAIL;
    }
  }

  return SUCCESS;
}

1;

__END__
