package TBuilder::Widget::SuperCheckbox;
use strict;
use TBuilder::Widget;
use base qw(TBuilder::Widget::Checkbox);

sub get_wording {
  my $self = shift;
  my $wording =
    $self->markups->[1]->wording . " / " . $self->markups->[2]->wording;
  $wording =~ s/\'/\\\'/g;
  return $wording;
}

1;
