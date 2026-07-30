use strict;

# Package: IBEX::RenderObject
#
# Purpose: Object that can read actions and output html or JSON.
#          JSON output can be used with ajaxJsonHander in utilities.js.
#
# Methods: new
#          add_status
#          add_message
#          add_script
#          create_element
#          get_element_by_id
#          insert_before
#          insert_after
#          update
#          delete
#          append
#          append_tree
#          get_json
#          get_html
#          get_tree
#          send_json
#          _add_action

package IBEX::RenderObject;
use IBEX::RenderObject::Element;

# Method:  new
# Purpose: Create a new IBEX::RenderObject
# Params:  none
# Returns: an empty IBEX::RenderObject
sub new {
  my $class = shift;
  my $self  = {
    'status'   => '',
    'messages' => [],
    'actions'  => [],
  };
  bless $self, $class;
  return $self;
}

# Method:  add_status
# Purpose: Adds status message for JSON output
# Params:  0: Status text or Boolean
# Returns: none
sub add_status {
  my $self   = shift;
  my $status = shift;
  if ( $status =~ /^\d*$/ ) {
    $status = ($status) ? 'pass' : 'fail';
  }
  $self->{'status'} = lc($status);
  return;
}

# Method:  add_message
# Purpose: Adds messages for JSON output
# Params:  0-n: list of messages or list ref of messages
# Returns: none
sub add_message {
  my $self = shift;
  while ( my $msg = shift ) {
    if ( !ref $msg ) {
      $msg = [$msg];
    }
    push @{ $self->{'messages'} }, @{$msg};
  }
  return;
}

# Method:  add_script
# Purpose: Adds javascript for JSON output (avoid using double quotes in string)
# Params:  0: js string
# Returns: none
sub add_script {
  my $self = shift;
  my $script = shift;

  if ($script) {
    $self->{'script'} .= $script . "\n";
  }
  return;
}

# Method:  create_element
# Purpose: Creates an IBEX::RenderObject::Element
# Params:  0: html tag
#          1-n: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub create_element {
  my $self    = shift;
  my $tag     = shift;
  my @attribs = @_;

  my $object = new IBEX::RenderObject::Element( $tag, @attribs );
  push @{ $self->{'actions'} }, $object;

  return $object;
}

# Method:  get_element_by_id
# Purpose: Retrieves the element from the tree with id
# Params:  0: id
# Returns: IBEX::RenderObject::Element if found
sub get_element_by_id {
  my $self = shift;
  my $id   = shift;

  foreach my $element ( @{ $self->{'actions'} } ) {
    my $found = $element->get_element_by_id($id);
    return $found if $found;
  }
  return;
}

# Method:  insert_before
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: IBEX::RenderObject::Element or id of dom element to insert before
#          1: html tag for inserted element
#          n+: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub insert_before {
  my $self = shift;
  return $self->_add_action( 'insertBefore', @_ );
}

# Method:  insert_after
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: IBEX::RenderObject::Element or id of dom element to insert after
#          1: html tag for inserted element
#          n+: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub insert_after {
  my $self = shift;
  return $self->_add_action( 'insertAfter', @_ );
}

# Method:  update
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: IBEX::RenderObject::Element or id of dom element to update
#          n+: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub update {
  my $self = shift;
  return $self->_add_action( 'update', @_ );
}

# Method:  delete
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: IBEX::RenderObject::Element or id of dom element to delete
# Returns: a new IBEX::RenderObject::Element
sub delete {
  my $self = shift;
  return $self->_add_action( 'delete', @_ );
}

# Method:  append
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: IBEX::RenderObject::Element or id of dom element to append to
#          1: html tag for appended element
#          n+: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub append {
  my $self = shift;
  return $self->_add_action( 'append', @_ );
}

# Method:  append_tree
# Purpose: Add an IBEX::RenderObject::Element tree to the actions list
# Params:  0-n: list of list refs containing element trees
# Return:  none
sub append_tree {
  my $self = shift;
  while ( my $tree = shift ) {
    if ( ref $tree eq ref [] ) {
      push @{ $self->{'actions'} }, @{$tree};
    }
  }
  return;
}

# Method:  get_json
# Purpose: Create JSON that ajaxJsonHandler understands
# Params:  none
# Returns: JSON text
sub get_json {
  my $self   = shift;
  my $object = {
    status  => $self->{'status'},
    actions => []
  };
  if ( @{ $self->{'messages'} } ) {
    $object->{'messages'} = $self->{'messages'};
  }
  if ($self->{'script'} =~ /\S/) {
    $object->{'script'} = $self->{'script'};
  }

  foreach my $action ( @{ $self->{'actions'} } ) {
    push @{ $object->{'actions'} }, $action->get_jsonable;
  }

  require JSON;
  return JSON::to_json($object);
}

# Method:  get_html
# Purpose: Render to html
# Params:  none
# Returns: HTML text
sub get_html {
  my $self = shift;
  my @html;

  foreach my $action ( @{ $self->{'actions'} } ) {
    push @html, $action->get_html;
  }
  return join '', @html;
}

# Method:  get_tree
# Purpose: Get tree of elements
# Params:  none
# Returns: list ref of elements
sub get_tree {
  my $self = shift;
  return $self->{'actions'};
}

# Method:  replace
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: IBEX::RenderObject::Element or id of dom element to replace
#          n+: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub replace {
  my $self = shift;
  return $self->_add_action( 'replace', @_ );
}

# Method:  send_json
# Purpose: Print JSON that ajaxJsonHandler understands
# Params:  none
# Returns: none
sub send_json {
  my $self = shift;

  require IBEX::MasterPage::Constants;
  print IBEX::MasterPage::Constants::HTTP_CONTENT_JSON()."\n".IBEX::MasterPage::Constants::HTTP_NO_CACHE()."\n\n".$self->get_json();
  return;
}

# Method:  _add_action
# Purpose: Adds an IBEX::RenderObject::Element to the actions list
# Params:  0: action to take (insertBefore,insertAfter,update,delete,append,replace)
#          1: IBEX::RenderObject::Element or id of dom element to apply the action
#          2: html tag (required for insert and append)
#          n+: list of hash refs containing html attributes
# Returns: a new IBEX::RenderObject::Element
sub _add_action {
  my $self   = shift;
  my $action = shift;
  my $id     = shift;

  my $object;

  if ( $action eq 'update' && ref $id eq 'IBEX::RenderObject::Element' ) {
    $object = $id;
  }
  else {
    $object = new IBEX::RenderObject::Element();
    push @{ $self->{'actions'} }, $object if ( !ref $id );
  }
  $object->action( $action, $id, @_ );
  return $object;
}

1;
