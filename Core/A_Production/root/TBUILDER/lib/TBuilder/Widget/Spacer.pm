package TBuilder::Widget::Spacer;
use strict;
use IBEX::RenderObject;
use IBEX::RenderObject::Element;
use TBuilder::Widget;
use base qw(TBuilder::Widget);

sub render {
  my $self = shift;
  my $row  = new IBEX::RenderObject::Element( 'div',
                          { 'class' => 'row', innerhtml => '&nbsp;' } );
  return $row;
}

1;
