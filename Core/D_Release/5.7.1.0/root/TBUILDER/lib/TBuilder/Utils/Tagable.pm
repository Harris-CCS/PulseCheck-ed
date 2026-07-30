package TBuilder::Utils::Tagable;
use strict;
use TBuilder::Meta::Tag;

# make sure whenever tag is called that the tag
# carries a reference back to its parent object
sub tag {
  my $self = shift;
  if ( @_ ) {
    $self->{ TAG } = shift;
    $self->{ TAG }->_parent( $self );
  }
  else {
    return $self->{ TAG };
  }
}

sub _create_tag {
  my $self = shift;

  unless ( $self->tag ) {
    my $t = TBuilder::Meta::Tag->new();
    $t->_parent( $self );
    $self->tag( $t );
  }
}

sub _class {
  my $self = shift;
  my @cls = split /::/, $self->type;
  return ( join ' ', @cls );
}

# these methods get called by Tag to get
# widget or group depended javascript behavior
# overwrite in sub class
sub _on_click           { return ''; }
sub _on_mouse_over      { return ''; }
sub _on_mouse_out       { return ''; }
sub _on_focus           { return ''; }
sub _on_blur            { return ''; }
sub _on_context_menu    { return ''; }
sub _on_change          { return ''; }
sub _on_property_change { return ''; }
sub _on_select_start    { return ''; }

1;
