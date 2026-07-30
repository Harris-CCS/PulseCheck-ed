use strict;

# Package: TBuilder::Meta::Tag
#
# Purpose: Object to create html attributes
#
# Methods: new
#          _init
#          id
#          layer
#          get_attribs

package TBuilder::Meta::Tag;
use base 'TBuilder::Utils::AutoLoader';

use constant JS_EVENTS => [
    '_on_click',
    '_on_mouse_over',
    '_on_mouse_out',
    '_on_focus',
    '_on_blur',
    '_on_change',
    '_on_context_menu',
];

# Method:  new
# Purpose: Create a new tag object
# Params:  none
# Returns: self
sub new {
  my $class = shift;
  my $self  = {};
  bless( $self, $class );
  $self->_init;

  return $self;
}

# Method:  _init
# Purpose: Initialize attributes
# Params:  none
# Returns: none
sub _init {
  my $self = shift;
  $self->{'_PARENT'} = undef;
  $self->{ CLASS }  = '';   #only save the manually added class!!!
  $self->{ LAYER }  = '';   # layer, needs to be sub-class of renderable
}

# Method:  layer
# Purpose: Set or retrieve a layer
# Params:  0: layer
# Returns: layer
sub layer {
  my $self = shift;
  if ( @_ ) {
    $self->{ LAYER } = shift;
    $self->{ LAYER }->tag->{ CLASS } .= ' Layer';
    $self->{ LAYER }->{ _PARENT }  = $self;
    $self->{ LAYER }->{ IS_LAYER } = 1;
  }
  else {
    return $self->{ LAYER };
  }
}

# Method:  get_attribs
# Purpose: Build attributes hashref
# Params:  0: markup index
# Returns: hashref
sub get_attribs {
  my $self = shift;
  my $index = shift;

  #TODO make sure parent gets associated in constructor. for now:
  die 'No parent associated' unless ( ref $self->_parent );
  my $parent = $self->_parent;
  my $hash = {};
  if (my $id = $parent->name()) {
    $hash->{ 'id' } = $id;
    $hash->{ 'id' } .= '.'.$index if $index =~ /^\d+$/;
  }

  # Get the parent object class and add some custom/database stored
  # class value for the tag
  $hash->{ 'class' } = $parent->_class;
  $hash->{ 'class' } .= ' ' . $self->class if ( $self->class );

  foreach my $event (@{JS_EVENTS()}) {
    if (my $js_func = $parent->$event()) {
      my $js_event = $event;
      $js_event =~ tr/_//d;
      if ($parent->_parent->is_layer || $js_func =~ /\(.*\)/) {
        $hash->{$js_event} = $js_func;
      }
      else {
        $hash->{$js_event} = 'return '.$js_func.'(event);';
      }
    }
  }

  return $hash;
}

1;
