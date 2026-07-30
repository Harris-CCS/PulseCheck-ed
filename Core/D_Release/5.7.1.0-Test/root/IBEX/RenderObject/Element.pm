## Package: IBEX::RenderObject::Element
##
## Purpose: Object used in RenderObject's action tree.
##
## Methods: new
##          action
##          add_children
##          append_child
##          create
##          get_children
##          get_element_by_id
##          get_html
##          get_jsonable
##          get_parent
##          get_style
##          get_tag
##          insert_after
##          insert_before
##          remove_children
##          set_attribs
##          set_style
##          _insert_sibling
##          _set_parent
##
## Tests: IBEX_RenderObject_Element.t
package IBEX::RenderObject::Element;

use strict;
use Scalar::Util qw( weaken );

use constant {
  TRUE  => 'true',
  FALSE => 'false',
};

use constant NO_CLOSE => {
  'img'   => 1,
  'input' => 1,
  'br'    => 1,
  'hr'    => 1,
};

use constant FLAG_ATTRIBUTE => {
  'checked'  => 1,
  'disabled' => 1,
  'selected' => 1,
  'async'    => 1,
};

## Method: new
##
## Purpose: Create a new IBEX::RenderObject::Element
##
## Parameters:  0: html tag (optional)
##            1-n: list of hash refs containing html attributes (optional)
##
## Returns: a new IBEX::RenderObject::Element
sub new {
  my $class = shift;
  my $tag   = shift;
  my @att   = @_;

  my $self  = bless {
    'newline' => '',
    'style'   => {},
  }, $class;

  if ($tag) {
    $self->create( $tag, @att );
  }
  return $self;
}

## Method: action
##
## Purpose: Adds an IBEX::RenderObject::Element to the actions list
##
## Parameters: 0: action to take (insertBefore,insertAfter,update,delete,append, replace)
##             1: IBEX::RenderObject::Element or id
##             2: html tag (required for insert and append)
##            n+: list of hash refs containing html attributes
##
## Returns: IBEX::RenderObject::Element
sub action {
  my $self = shift;
  $self->{'action'} = shift;
  $self->{'element'} = ( ref $_[0] ) ? shift : { 'id' => shift };

  if ( $self->{'action'} eq 'append' ) {
    $self->{'tag'} = shift;
    if ( ref $self->{'element'} eq __PACKAGE__ ) {
      $self->{'element'}->add_children($self);
    }
  }
  elsif ( $self->{'action'} eq 'insertBefore' || $self->{'action'} eq 'insertAfter' ) {
    $self->{'tag'}      = shift;
    $self->{'location'} = ( $self->{'action'} =~ /before/i ) ? 'before' : 'after';
    $self->{'action'}   = 'insert';
    if ( ref $self->{'element'} eq __PACKAGE__ ) {
      $self->{'element'}->_insert_sibling( $self->{'location'}, $self );
    }
  }
  elsif ( $self->{'action'} eq 'replace' ) {
    if ( my $tag = shift ) {
      $self->{'tag'} = $tag;
    }
  }

  $self->set_attribs(@_) if ( $self->{'action'} ne 'delete' );

  return $self;
}

## Method: add_children
##
## Purpose: adds elements to list of children
##
## Parameters: 0-n: list of IBEX::RenderObject:Element objects
##                  or list of array refs that feed to new()
##
## Returns: None
sub add_children {
  my $self = shift;
  while ( my $child = shift ) {
    if ( !ref $child ) {
      $child = __PACKAGE__->new( '#text', { 'text' => $child } );
    }
    elsif ( ref $child eq ref [] ) {
      $child = __PACKAGE__->new( @{$child} );
    }
    next if ( ref $child ne __PACKAGE__ );
    $child->_set_parent($self);
    push @{ $self->{'children'} }, $child;
  }
  return;
}

## Method: append_child
##
## Purpose:
##
## Parameters: 0: IBEX::RenderObject::Element
##                or
##             0: html tag
##           1-n: list of hash refs containing html attributes
##
## Returns: child IBEX::RenderObject::Element
sub append_child {
  my $self = shift;
  my $child = ( !ref $_[0] ) ? __PACKAGE__->new(@_) : shift;
  $self->add_children($child) if ( ref $child eq __PACKAGE__ );
  return $child;
}

## Method: create
##
## Purpose: sets tag and attributes
##
## Parameters:   0: html tag
##             1-n: list of hash refs containing html attributes
##
## Returns: self
sub create {
  my $self = shift;
  my $tag  = shift;
  my @att  = @_;
  $self->{'tag'} = $tag;
  $self->set_attribs(@att);
  return $self;
}

## Method: get_children
##
## Purpose: get list of children
##
## Parameters: None
##
## Returns: list ref of children
sub get_children {
  my $self = shift;
  return ( exists $self->{'children'} ) ? $self->{'children'} : [];
}

## Method: get_element_by_id
##
## Purpose: Retrieves the element from the tree with id
##
## Parameters: 0: id
##
## Returns: IBEX::RenderObject::Element if found
sub get_element_by_id {
  my $self = shift;
  my $id   = shift;

  return $self if ( $self->{'attribs'}->{'id'} eq $id );
  foreach my $element ( @{ $self->{'children'} } ) {
    my $found = $element->get_element_by_id($id);
    return $found if $found;
  }
  return;
}

## Method: get_html
##
## Purpose: Create html for element if it has a tag
##
## Parameters: None
##
## Returns: HTML text
sub get_html {
  my $self = shift;
  return if ( !exists $self->{'tag'} );
  return $self->{'attribs'}->{'text'} if $self->{'tag'} eq '#text';
  my $tag  = $self->{'tag'};
  my $html = '<' . $tag;
  my $body;

  if ( exists $self->{'attribs'} ) {
    foreach my $att ( keys %{ $self->{'attribs'} } ) {
      my $val = $self->{'attribs'}->{$att};
      if ( $att eq 'className' ) {
        $att = 'class';
      }
      elsif ( lc $att eq 'innerhtml' || lc $att eq 'text' ) {
        $body .= $self->{'newline'} . $val;
        next;
      }
      if (exists FLAG_ATTRIBUTE()->{lc $att}) {
        $html .= ' '.$att if $val eq TRUE();
        next;
      }
      $html .= ' ' . $att . '="' . $val . '"';
    }
  }
  if (my $styles = $self->get_style()) {
    $html .= ' style="'.$styles.'"';
  }
  $html .= '>';
  my $children = $self->get_children;
  foreach my $child ( @{$children} ) {
    $body .= $self->{'newline'} . $child->get_html;
  }

  $html .= $body . $self->{'newline'} if $body =~ /\S/;
  $html .= '</' . $tag . '>' if !exists NO_CLOSE()->{ lc $tag };
  return $html;
}

## Method: get_jsonable
##
## Purpose: create an object that can be used with JSON.pm
##
## Parameters: None
##
## Returns: unblessed object ref
sub get_jsonable {
  my $self = shift;

  require JSON;

  my $obj = {};
  if ( exists $self->{'action'} ) {
    $obj->{'action'} = $self->{'action'};
  }
  if ( ref $self->{'element'} eq ref {} ) {
    $obj->{'id'} = $self->{'element'}->{'id'};
  }
  if ( exists $self->{'attribs'} ) {
    $obj->{'attribs'} = {};
    foreach my $attrib (keys %{$self->{'attribs'}}) {
      my $value = $self->{'attribs'}->{$attrib};
      if (exists FLAG_ATTRIBUTE()->{lc $attrib}) {
        $value = $value eq TRUE() ? JSON::true() : JSON::false();
      }
      $obj->{'attribs'}->{$attrib} = $value;
    }
  }
  if (my $styles = $self->get_style()) {
    $obj->{'attribs'}->{'style'} = $styles;
  }
  if ( exists $self->{'tag'} ) {
    $obj->{'tag'} = $self->{'tag'};
    if ( exists $self->{'location'} ) {
      $obj->{'location'} = $self->{'location'};
    }
    my $children = $self->get_children;
    foreach my $child ( @{$children} ) {
      push @{ $obj->{'children'} }, $child->get_jsonable;
    }
  }

  return $obj;
}

## Method: get_parent
##
## Purpose: Get the element's parent
##
## Parameters: None
##
## Returns: parent element
sub get_parent {
  my $self = shift;
  return ( exists $self->{'parent'} ) ? $self->{'parent'} : 0;
}

## Method: get_style
##
## Purpose: Get the css style string
##
## Parameters: None
##
## Returns: style string
sub get_style {
  my $self = shift;

  my $styles;
  foreach my $style (keys %{$self->{'style'}}) {
    $styles .= $style.':'.$self->{'style'}->{$style}.';';
  }
  return $styles;
}

## Method: get_tag
##
## Purpose: Get the tag of the object
##
## Parameters: None
##
## Returns: element tag
sub get_tag {
  my $self = shift;
  return $self->{'tag'};
}

## Method: insert_after
##
## Purpose: insert element as sibling after current element
##
## Parameters: 0: IBEX::RenderObject::Element
##               or
##             0: html tag
##           1-n: list of hash refs containing html attributes
##
## Returns: inserted element
sub insert_after {
  my $self = shift;
  return $self->_insert_sibling( 'after', @_ );
}

## Method: insert_before
##
## Purpose: insert element as sibling before current element
##
## Parameters: 0: IBEX::RenderObject::Element
##                or
##             0: html tag
##           1-n: list of hash refs containing html attributes
##
## Returns: inserted element
sub insert_before {
  my $self = shift;
  return $self->_insert_sibling( 'before', @_ );
}

## Method: remove_children
##
## Purpose: removes the object's children
##
## Parameters: None
##
## Returns: self
sub remove_children {
  my $self = shift;
  $self->{'children'} = [];
  return $self;
}

## Method: set_attribs
##
## Purpose: sets attributes
##
## Parameters: 0-n: list of hash refs containing html attributes
##
## Returns: self
sub set_attribs {
  my $self = shift;
  while ( my $attrib = shift ) {
    if ( ref $attrib eq ref {} ) {
      foreach my $att ( keys %{$attrib} ) {
        if ( $att eq 'children' && ( ref $attrib->{$att} eq ref [] ) ) {
          $self->add_children( @{ $attrib->{$att} } );
        }
        elsif ( $att eq 'newline' ) {
          $self->{'newline'} = "\n" if $attrib->{'newline'};
        }
        elsif ( $att eq 'style' ) {
          $self->set_style( $attrib->{$att} );
        }
        else {
          my $val = $attrib->{$att};
          if (exists FLAG_ATTRIBUTE()->{lc $att}) {
            $val = !$val || $val eq FALSE() ? FALSE() : TRUE();
          }
          $self->{'attribs'}->{$att} = $val;
        }
      }
    }
  }
  return $self;
}

## Method: set_style
##
## Purpose: Set the css style
##
## Parameters: 0+ hash or hashref of css style elements
##                 or
##                single string of css style (overwrites all other styles)
##
## Returns: none
sub set_style {
  my $self = shift;
  my @styles = @_;

  if (@styles == 1 && !ref $styles[0]) {
    $self->{'style'} = {};
    my @style = split /\s*;\s*/, $styles[0];
    foreach my $item (@style) {
      my ($field, $value) = split /\s*:\s*/, $item;
      $self->{'style'}->{$field} = $value;
    }
  }
  else {
    if (!ref $styles[0]) {
      my $style = {@styles};
      @styles = ($style);
    }
    foreach my $style (@styles) {
      foreach my $field (keys %{$style}) {
        $self->{'style'}->{$field} = $style->{$field};
      }
    }
  }

  return;
}

## Method: _insert_sibling
##
## Purpose: insert element before or after current element
##
## Parameters: 0: 'before' or 'after'
##             1: IBEX::RenderObject::Element
##
## Returns: inserted IBEX::RenderObject::Element
sub _insert_sibling {
  my $self = shift;
  my $loc  = shift;
  my $add  = ( !ref $_[0] ) ? __PACKAGE__->new(@_) : shift;
  return if ( ref $add ne __PACKAGE__ );
  my $parent = $self->get_parent;

  if ($parent) {
    for ( 0 .. $#{ $parent->{'children'} } ) {
      if ( $parent->{'children'}->[$_] == $self ) {
        $_++ if ( $loc eq 'after' );
        splice @{ $parent->{'children'} }, $_, 0, $add;
        $add->_set_parent($parent);
        return $add;
      }
    }
  }
  return;
}

## Method: _set_parent
##
## Purpose: sets the parent with weaken so Perl garbage collector works
##
## Parameters: parent element
##
## Returns: None
sub _set_parent {
  my $self = shift;
  weaken( $self->{'parent'} = shift );
  return;
}

1;
