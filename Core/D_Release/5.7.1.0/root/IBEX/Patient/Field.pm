use strict;
package IBEX::Patient::Field;

# Package: IBEX::Patient::Field
#
# Purpose: Build the Patient header bar field
#
# Methods: new
#          cell
#          class
#          get_colspan
#          get_display
#          label
#          not_table
#          params
#          this_tag
#          value_tag
#          values
#          wrap
#
# Test:    IBEX_Patient_Field.t

use IBEX::Patient::Value;
use IBEX::RenderObject;
use IBEX::Patient::Constants qw(:all);

# input parameters
use constant DEFAULT => {
    CELL()      => NULL(),
    LABEL()     => NULL(),
    CLASS()     => [],
    VALUES()    => [],
    PARAMS()    => {},
    NOT_TABLE() => NULL(),
    VALUE_TAG() => NULL(),
    WRAP()      => NULL(),
};

# Method:  new
# Purpose: Create a IBEX::Patient::Field object
# Params:  0: input param hash or hashref
#
#               The following apply to the entire Field element
#             cell      => number of cells to fill
#             label     => text label
#             not_table => flag to not use td tags
#             values    => arrayref of Value objects or text data
#
#               The following apply to the element surrounding all the values
#             value_tag => html tag surrounding the values
#             class     => class around all the values
#             params    => hashref of html attribs around all the values
#             wrap      => flag to allow wrapping
# Returns: self
sub new {
    my $class = shift;
    my $input = (ref $_[0] eq ref {}) ? shift : {@_};

    my $self = bless {}, $class;

    foreach my $key (keys %{DEFAULT()}) {
        # set the defaults first
        if (ref DEFAULT->{$key} eq ref []) {
            $self->{$key} = [];
        }
        elsif (ref DEFAULT->{$key} eq ref {}) {
            $self->{$key} = {};
        }
        else {
            $self->{$key} = DEFAULT->{$key};
        }

        # populate if the input exists
        if (exists $input->{$key}) {
            my @params;
            if (ref $input->{$key} eq ref []) {
                @params = @{$input->{$key}};
            }
            else {
                push @params, $input->{$key};
            }
            $self->$key(@params);
        }
    }

    return $self;
}

# Method:  cell
# Purpose: Set and get number of cells to fill
# Params:  0: cells (optional)
# Returns: cells
sub cell {
    my $self = shift;
    my $cell = shift;
    if ($cell) {
        $self->{CELL()} = $cell;
    }
    return $self->{CELL()};
}

# Method:  class
# Purpose: Add and get class list
# Params:  0: class to add (optional)
# Returns: classes as string
sub class {
    my $self = shift;
    my $class = shift;
    if ($class =~ /\S/) {
        push @{$self->{CLASS()}}, $class;
    }
    return join SPACE(), @{$self->{CLASS()}};
}

# Method:  get_colspan
# Purpose: Get column span from cell parameter
# Params:  none
# Returns: colspan
sub get_colspan {
    my $self = shift;
    my $colspan = 1;
    if ($self->cell > 1) {
        # 3 columns per cell (divider,label,value)
        #   minus 2 for included columns for the current field
        $colspan = (3*$self->cell)-2;
    }
    return $colspan;
}

# Method:  get_display
# Purpose: Build the field and value cells
# Params:  0: type (html, json, or IBEX::RenderObject::Element)
# Returns: Field cell
sub get_display {
    my $self = shift;
    my $type = shift;

    # build it on a IBEX::RenderObject so it can be html or json
    my $obj = IBEX::RenderObject->new();

    # place holder for the value cell
    my $elem;

    # Create the label for the field
    if ($self->label) {
        # build only 1 cell and reuse it for the value
        if ($self->cell == 1) {
            $elem = $obj->create_element($self->this_tag, {
                    'class'     => 'pat_info',
                    'innerHTML' => '<B>'.$self->label.': </B>',
                });
        }
        else {
            # build label cell
            $obj->create_element('td', {
                    'class'     => 'rowlabel_pat',
                    'innerHTML' => $self->label.':',
                });
            # build value cell
            $elem = $obj->create_element('td', $self->wrap, {
                    'class'   => 'PATIENTBAR',
                    'colspan' => $self->get_colspan,
                });
        }

        # wrap the whole value cell
        if (my $tag = $self->value_tag) {
            $elem = $elem->append_child($tag,{'class'=>$self->class},$self->params);
        }
    }
    # no label, just value cell
    else {
        $elem = $obj->create_element('td',{'class'=>$self->class},$self->wrap,$self->params);
    }

    # add each value to the value cell
    foreach my $value (@{$self->values}) {
        if (lc $value eq NEWLINE()) {
            $elem->append_child(NEWLINE());
        }
        else {
            $elem->append_child($value->get_display);
        }
    }

    if ($type eq HTML()) {
        return $obj->get_html();
    }
    elsif ($type eq JSON()) {
        return $obj->get_json();
    }
    else {
        return $obj->get_tree();
    }
}

# Method:  label
# Purpose: Set and get label value
# Params:  0: label value
# Returns: label value
sub label {
    my $self = shift;
    my $label = shift;
    if ($label =~ /\S/) {
        $self->{LABEL()} = $label;
    }
    return $self->{LABEL()};
}

# Method:  not_table
# Purpose: Set and get not_table value
#            (used to indicate span tag instead of td tag)
# Params:  0: true (optional, default is false, cannot be unset)
# Returns: not_table value
sub not_table {
    my $self = shift;
    my $not_table = shift;
    if ($not_table) {
        $self->{NOT_TABLE()} = $not_table;
    }
    return $self->{NOT_TABLE()};
}

# Method:  params
# Purpose: Store and retrieve parameters for the value field
# Params:  0+: hash or hashref of parameters
# Returns: hashref of parameters
sub params {
    my $self = shift;
    my $params = (ref $_[0] eq ref {}) ? shift : {@_};

    foreach my $param (keys %{$params}) {
        $self->{PARAMS()}->{$param} = $params->{$param};
    }
    return $self->{PARAMS()};
}

# Method:  this_tag
# Purpose: Get tag for 1 cell fields based on not_table
# Params:  none
# Returns: span or td
sub this_tag {
    my $self = shift;
    my $tag = $self->not_table ? 'span' : 'td';
    return $tag;
}

# Method:  value_tag
# Purpose: Set and get the value tag if needed
# Params:  0: tag to wrap value cell
# Returns: html tag or none
sub value_tag {
    my $self = shift;
    my $tag = shift;
    if ($tag) {
        $self->{VALUE_TAG()} = $tag;
    }
    $tag = $self->{VALUE_TAG()};
    if (!$tag && ($self->class || keys %{$self->params})) {
        $tag = 'span';
    }
    return $tag;
}

# Method:  values
# Purpose: Add and get values
# Params:  0+: IBEX::Patient::Value
#               or
#              scalar value
#               or
#              NEWLINE ('br')
# Returns: arrayref of values
sub values {
    my $self = shift;
    my @values = @_;

    foreach my $value (@values) {
        # if text and not BR, create a IBEX::Patient::Value object
        if (!ref $value && length $value && lc $value ne NEWLINE()) {
            $value = IBEX::Patient::Value->new($value);
        }
        # add the Value
        if (ref $value eq 'IBEX::Patient::Value' || lc $value eq NEWLINE()) {
            push @{$self->{VALUES()}}, $value;
        }
    }
    return $self->{VALUES()};
}

# Method:  wrap
# Purpose: Allow the Value field to wrap text in a TD
# Params:  0: 'yes' (optional)
# Returns: hashref of nowrap=>1 if wrap is not set
sub wrap {
    my $self = shift;
    my $wrap = shift;

    if ($wrap eq YES()) {
        $self->{WRAP()} = $wrap;
    }
    return $self->{WRAP()} ? {} : {'nowrap'=>1};
}

1;
