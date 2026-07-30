package TBuilder::Widget::PepidResult;
use strict;
use IBEX::RenderObject;
use IBEX::RenderObject::Element;
use TBuilder::Widget;
use base qw(TBuilder::Widget::TextField);

sub render {
  my $self = shift;

  $self->_set_input;

  my $cid = $self->name();
  $cid =~ /pepid::(.+?)::result/;

  my $get_result_js = "getPepidResult('" . $1 . "','" . $cid . "');";

  $self->_set_javascript;

  my $row =
    new IBEX::RenderObject::Element( 'div', { class => 'row' } );
  my $wid = $row->append_child(
                                'div',
                                {
                                  class     => 'label',
                                  innerHTML => $self->label
                                }
                              );
  $wid->append_child(
                      'span',
                      {
                        class   => 'picis_button size_tiny calc_button',
                        title   => 'Calculate',
                        onClick => $get_result_js
                      }
                    );
  $row->append_child( 'input', { style => 'color:blue' },
                      $self->tag->get_attribs );

  return ( $row, $self->{ INPUTS } );
}

1;
