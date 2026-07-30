use strict;

## Package: IBEX::XSL
##
## Purpose:
##
## Methods: new
##          add_imports
##          file
##          init
##          org
##          render_xsl
##          transform
##          type
##          _get_attrib
##          _get_xsl_root
##          _layout_template
##          _make_xsl_root
##          _set_attrib
##          _xsl_output
##
## Tests: IBEX_XSL.t

package IBEX::XSL;

## Method: new
##
## Purpose: Create a new IBEX::XSL object 
##
## Parameters: none
##
## Returns: an IBEX::XSL object
sub new {
  my $class = shift;
  my $options = shift;

  my $self = {};
  bless $self, $class;

  ## set these values to empty array refs so we don't get a run-time error
  $self->clear_imports();
  $self->clear_includes();
  $self->clear_variables();

  return $self;
}

## Method: add_imports
##
## Purpose: add a list of other templates to import
##
## Parameters: 0+ - an array of files to get listed
##                  in <xsl:import> tags
##
## Returns: none
sub add_imports {
  my $self = shift;
  my @imports = _clean_dir_backslashes(@_);

  $self->_append_attrib('imports', \@imports);
  return;
}

## Method: add_includes
##
## Purpose: add a list of other templates to include
##
## Parameters: 0+ - an array of files to get listed
##                  in <xsl:include> tags
##
## Returns: none
sub add_includes {
  my $self = shift;
  my @includes = _clean_dir_backslashes(@_);

  $self->_append_attrib('includes', \@includes);
  return;
}

## Method: add_variables
##
## Purpose: Add xsl:variables to the xsl
##
## Parameters: 0+ - an array of hash references (in the form {var_name => var_value}) of
##                  variables to add.  Multiple variables can get set in each hash reference
##                  (i.e., {'name1' => 'val1', 'name2' => 'val2'} will set the name1 and
##                  name2 variables the same as ({'name1' => 'val1'}, 'name2' => 'val2'}).)
##
## Returns: none
##
## Note: Make sure a variable that's a literal is quoted ("'variable'") because the parser
##       will try to find a tag <variable> otherwise.
sub add_variables {
  my $self = shift;
  my @vars = @_;

  $self->_append_attrib('variables', \@vars);
  return;
}

## Method: clear_imports
##
## Purpose: clears the list of files the xsl should import
##
## Parameters: None
##
## Returns: None
sub clear_imports {
  my $self = shift;
  $self->{'_attribs'}->{'imports'} = [];
  return;
}

## Method: clear_includes
##
## Purpose: clears the list of files the xsl should include
##
## Parameters: None
##
## Returns: None
sub clear_includes {
  my $self = shift;
  $self->{'_attribs'}->{'includes'} = [];
  return;
}

## Method: clear_variables
##
## Purpose: clears the list of variables the xsl should set
##
## Parameters: None
##
## Returns: None
sub clear_variables {
  my $self = shift;
  $self->{'_attribs'}->{'variables'} = [];
  return;
}

## Method: file
##
## Purpose: set/get the xsl output file
##
## Parameters: 0 (optional) - a string for the file location
##
## Returns: a string of the file location
sub file {
  my $self = shift;
  if (my $file = shift) {
    $self->_set_attrib('file', $file);
    
    ## clear the render when setting a new file
    $self->_clear_render;
  }

  return $self->_get_attrib('file');
}

## Method: init
##
## Purpose: initialize the object with known attributes
##
## Parameters: 0 - a hash reference with any or all of the following:
##                 org  - an IBEX::Org object or a refrence to %org (which would get converted)
##                 file - a string for the xsl output file location
##                 type - the desired output type (must be one fop can handle)
##
## Returns: none
sub init {
  my $self = shift;
  my $options = shift;

  return unless ref $options eq ref {};

  ## set the attributes we know and care about
  foreach my $attrib (qw(org file type)) {
    $self->$attrib($options->{$attrib}) if exists $options->{$attrib};
  }

  return;
}

## Method: org
##
## Purpose: get/set the object's org
##
## Parameters: 0 (optional) - an IBEX::Org object, hash reference to %org, or site number
##
## Returns: an IBEX::Org object
sub org {
  my $self = shift;
  my $org  = shift;

  ## if we were given an IBEX::Org object, use that; otherwise create a new one
  if (ref $org eq 'IBEX::Org') {
    $self->_set_attrib('org', $org);
  }
  elsif ($org || !defined $self->_get_attrib('org')) {
    require IBEX::Org;
    $self->_set_attrib('org', IBEX::Org->new($org));
  }

  return $self->_get_attrib('org');
}

## Method: render_xsl
##
## Purpose: render the XSL file
##
## Parameters: none
##
## Returns: boolean indicating success of writing the rendered file
sub render_xsl {
  my $self = shift;

  ## make sure we have a file for rendering
  return unless $self->file;

  open my $output, '>', $self->file or die 'Could not open ' . $self->file . ": $!";
  print $output $self->_xsl_output;
  close $output;
  
  return 1;
}

## Method: transform
##
## Purpose: apply an XSLT to a given XML file
##
## Parameters: 0 - location of the XML file which will be transformed by the XSL
##             1 - the output file for the transformed XML
##
## Returns: Error string on failure, undef otherwise
sub transform {
  my $self = shift;
  my $xml_input = shift;
  my $output_file = shift;

  ## we need to know org.root before transforming
  my $root_dir = $self->org->get_field('root');
  return unless $root_dir;

  ## if we have a rendered XSL file, call fop to apply it to the XML
  ## otherwise, we need to render the XSL
  unless ($self->{'has_rendered'}) {
    $self->render_xsl();
  }
  
  ## call fop, passing in the xsl file, xml file, output type, and output file
  my $command =  $root_dir. 'fop\fop -xsl ' . $self->file .
                                   " -xml $xml_input" .
                                   ' -' . $self->type . " $output_file";
  my $result = `$command 2>&1`;

  ## If the only message we got was a warning, the transform worked, otherwise
  ## something went wrong.
  return "Unable to transform $xml_input" if $result && $result !~ /WARNING/i;
  
  return;
}

## Method: type
##
## Purpose: get/set the output type of the transformation
##
## Parameters: 0 (optional) - the output type (must be one fop can handle)
##
## Returns: the object's transformation output type (pdf if none is set)
sub type {
  my $self = shift;

  if (my $type = shift) {
    $self->_set_attrib('type', $type);
  }

  ##default to pdf if we don't have a type
  return $self->_get_attrib('type') || 'pdf';
}

## Method: _append_attrib
##
## Purpose: allows adding additional values to an attribute that is an array ref
##
## Parameters: 0 - the attribute who's getting the values appended
##             1 - an array ref of additional values which will be appended
##                 to the attribute
##
## Returns:
sub _append_attrib {
  my $self   = shift;
  my $attrib = shift;
  my $values = shift;
  
  ## make sure we were given an array
  return unless ref $values eq ref [];
  
  push @{$self->{'_attribs'}->{$attrib}}, @{$values}; 
  
  return $self->{'_attribs'}->{$attrib};
}

## Method: _clean_dir_backslashes
##
## Purpose: Changes backslashes into slashes so Apache fop can properly find the
##          files included or imported
##
## Parameters: 0+ - the list of files which will have the backslashes converted
##
## Returns: the array of modified file strings
##
## Note: this can get called as either an OO or a regular function
sub _clean_dir_backslashes {
  shift if ref $_[0] eq __PACKAGE__;
  
  ## imported/included files need / instead of \ for directory separators
  ## or fop becomes upset
  foreach (@_) {
    tr/\\/\//; 
  }
  
  return @_; 
}

## Method: _clear_render
##
## Purpose: clears the flag indicating the xsl has been rendered
##
## Parameters: None
##
## Returns: None
sub _clear_render {
  my $self = shift;
  
  undef $self->{'has_rendered'};
  
  return;
}

## Method: _get_attrib
##
## Purpose: used to get attributes of the object
##
## Parameters: 0 - the name of the attribute
##
## Returns: The value of the attribute
sub _get_attrib {
  my $self   = shift;
  my $attrib = shift;

  return $self->{'_attribs'}->{$attrib};
}

## Method: _get_xsl_root
##
## Purpose: gets the root tag of the xsl (an IBEX::RenderObject::Element object)
##
## Parameters: None
##
## Returns: The xsl root tag, which will be created if one does not exist
##
## Note: if the root has any children, they will be removed
sub _get_xsl_root {
  my $self = shift;
  
  my $root = $self->_get_attrib('xsl_root') || $self->_make_xsl_root;
  $root->remove_children;
  
  return $root;
}

## Method: _layout_template
##
## Purpose: creates the master template 
##
## Parameters: none
##
## Returns: a generic template for a page laid out in portrait
sub _layout_template {
  my $self = shift;

  ## The layout won't change between print views
  unless (defined $self->_get_attrib('layout')) {    
    require IBEX::RenderObject::Element;
    my $tmpl = IBEX::RenderObject::Element->new('xsl:template', {'match' => '/', 'name' => 'layout'});
    my $fo_root = $tmpl->append_child('fo:root');
        
    $fo_root->append_child('fo:layout-master-set')
              ->append_child('fo:simple-page-master', {
                                'master-name' => 'A4-portrait',
                                'page-height' => '29.7cm',
                                'page-width'  => '21.0cm',
                                'margin'      => '2cm',
                                'children'    => [['fo:region-body',{}]],
                             }
                            );
    
     $fo_root->append_child('fo:page-sequence', {
                              'master-reference' => 'A4-portrait',
                              'children' => [[
                                'fo:flow', {
                                  'flow-name'   => 'xsl-region-body',
                                  'font-size'   => '14pt',
                                  'font-family' => 'Arial',
                                  'children' => [[
                                    'fo:block', {
                                      'children' => [
                                        ['xsl:apply-templates', {}]
                                      ],
                                    }
                                  ]],
                                },
                              ]],
                            }
                           );
                             
    $self->_set_attrib('layout', $tmpl);                         
  }
  
  return $self->_get_attrib('layout');
}

## Method: _make_xsl_root
##
## Purpose: Creates the root tag for the xsl
##
## Parameters: None
##
## Returns: And IBEX::RenderObject::Element representing the xsl root tag
sub _make_xsl_root {
  my $self = shift;

  require IBEX::RenderObject::Element;
  my $root = IBEX::RenderObject::Element->new('xsl:stylesheet', 
                                              {'version'   => '1.0',
                                               'xmlns:xsl' => 'http://www.w3.org/1999/XSL/Transform',
                                               'xmlns:fo'  => 'http://www.w3.org/1999/XSL/Format',
                                              }
                                             );

  return $self->_set_attrib('xsl_root', $root);;
}

## Method: _set_attrib
##
## Purpose: used to set attributes of the object
##
## Parameters: 0 - the name of the attribute
##             1 - the value of the attribute (must be a scalar or reference)
##
## Returns: The value of the attribute
sub _set_attrib {
  my $self   = shift;
  my $attrib = shift;
  my $value  = shift;

  $self->{'_attribs'}->{$attrib} = $value;

  return $self->{'_attribs'}->{$attrib};
}

## Method: _xsl_output
##
## Purpose: Create the XSL output
##
## Parameters: none
##
## Returns: The string of the XSL output
sub _xsl_output {
  my $self = shift;

  my $root = $self->_get_xsl_root;

  ## add the imports, includes, and variables
  foreach my $import (@{$self->_get_attrib('imports')}) {
    $root->append_child('xsl:import', {'href' => $import});
  }
  
  foreach my $include (@{$self->_get_attrib('includes')}) {
    $root->append_child('xsl:include', {'href' => $include});
  }
  
  foreach my $var (@{$self->_get_attrib('variables')}) {
    while (my ($name, $value) = each %{$var}) {
      $root->append_child('xsl:variable', {'name' => $name, 'select' => $value});
    }
  }

  ## add the template for how the page should be laid out
  $root->append_child($self->_layout_template);

  return $root->get_html;
}

1;