use strict;

# Package: TBuilder::Utils::Renderable
#
# Purpose: Make an object renderable. Force render to be declared in the subclass.
#
# Methods: add_javascript
#          get_javascript
#          render
#          transform
#          type
#          weighted_length

package TBuilder::Utils::Renderable;

# Method:  add_javascript
# Purpose: Add javascript to internal string
# Params:  0+: javascript string
# Returns: none
sub add_javascript {
    my $self = shift;
    my @js = @_;

    if (!exists $self->{'JAVASCRIPT'}) {
        $self->{'JAVASCRIPT'} = '';
    }
    $self->{'JAVASCRIPT'} .= join '', @js;
    return;
}

# Method:  get_javascript
# Purpose: Get javascript string for object
# Params:  none
# Returns: javascript string
sub get_javascript {
    my $self = shift;
    
    if ( my $js = $self->javascript ) {
        return '// JS for '.$self->type.' '.$self->name."\n".$js."\n";
    }
    return;
}

# Method:  render
# Purpose: Stub to force overwrite in subclass
sub render {
  die "sub class of Renderable needs to provide render method!\n";
}

# Method:  transform
# Purpose: Recursively run and replace with transform
#          Overwrite this method in the subclass to return widgets
# Params:  none
# Returns: none
sub transform {
    my $self = shift;

    if (my $info = $self->CHILD_INFO()) {
        my $children = $info->{'children'};
        my $relation = $info->{'relation'};

        my $list = ($relation eq '1:N') ? $self->$children:
                   ($self->$children)   ? [$self->$children]: [];
        for (my $i=0; $i<@{$list}; $i++) {
            if (my $replace = $list->[$i]->transform) {
                foreach my $widget (@{$replace}) {
                    $widget->_parent($self);
                }
                splice @{$list}, $i, 1, @{$replace};
                $i += @{$replace} -1;
            }
        }
    }
    return;
}

# Method:  type
# Purpose: returns ref type
# Params:  none
# Returns: ref type
sub type {
  my $self = shift;
  return ref $self;
}

# Method:  weighted_length
# Purpose: Get the length of the label string weighted by wide/narrow characters
# Params:  none;
# Returns: length estimate
sub weighted_length {
    my $self   = shift;
    my $total_length;
    my @lengths;

    foreach my $line ( split( /<LI>|<BR>/i, $self->label )) {
      $line =~ s/\s+/ /g;
      my $length = length( $line );
      my $veryl  = $line =~ tr/CDGMOQTUWmw//;
      my $long   = $line =~ tr/A-Zmw//;
      my $short  = $line =~ tr/frt //;
      my $verys  = $line =~ tr/Iil:,//;
      $length += $veryl / 5;
      $length += $long / 5;
      $length -= $short / 5;
      $length -= $verys / 3;
      $total_length += $length;
      push @lengths, $length;
    }

    # $total_length should probably be deprecated; it is a poor estimate of the number of lines if there are multiple <LI> or <BR>,
    # and if there are no <LI> or <BR>, then @lengths has a single element with the total length.
    return wantarray ? @lengths : $total_length;
}

1;
