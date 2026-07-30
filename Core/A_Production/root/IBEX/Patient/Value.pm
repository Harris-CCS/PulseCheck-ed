use strict;
package IBEX::Patient::Value;

# Package: IBEX::Patient::Field
#
# Purpose: Build the Patient header bar field
#
# Methods: new
#          class
#          data
#          get_display
#          params
#          title
#          type
#
# Test:    IBEX_Patient_Value.t

use IBEX::RenderObject;
use IBEX::Patient::Constants qw(:all);

use constant {
    # internal parameters
    TAG  => 'tag',
    DATA => 'data',
    TYPE => 'type',

    # default image path
    IMG_PATH => '/rmi/images/',
};

# input parameters
use constant DEFAULT => {
    TITLE()  => NULL(),
    CLASS()  => [],
    PARAMS() => {},
};

# data fields
use constant TYPE_MAP => {
    IMAGE() => {
        TAG()  => 'img',
        DATA() => 'src',
    },
    TEXT()  => {
        TAG()  => 'span',
        DATA() => 'innerHTML',
    },
};

# Method:  new
# Purpose: Create a new IBEX::Patient::Value object
# Params:  (all fields and hash params are optional)
#          0: text data
#           or
#          0: input param hash or hashref
#             title  => html title
#             class  => html class
#             params => hashref of other html attribs
#               (the next 2 fields are mutually exclusive)
#             image  => file name
#             text   => text data
# Returns: self
sub new {
    my $class = shift;
    my $input = (ref $_[0] eq ref {}) ? shift :
                (@_ == 1)             ? {TEXT()=>shift} :
                                        {@_};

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
            $self->$key($input->{$key});
        }
    }

    my $type = (exists $input->{IMAGE()}) ? IMAGE() : TEXT();
    $self->type($type);
    $self->data($input->{$type});

    return $self;
}

# Method:  class
# Purpose: Add and get class list
# Params:  0: class to add
# Returns: classes as string
sub class {
    my $self = shift;
    my $class = shift;
    if ($class =~ /\S/) {
        push @{$self->{CLASS()}}, $class,
    }
    return join(SPACE(), @{$self->{CLASS()}});
}

# Method:  data
# Purpose: Set and get data field
# Params:  0: data field
# Returns: hashref of html data attrib
sub data {
    my $self = shift;
    my $data = shift;
    if (length $data) {
        $self->{DATA()} = $data;
    }
    else {
        $data = $self->{DATA()};
    }
    if ($self->type eq IMAGE() && $data !~ /^\//) {
        # img data does not start with "/", assume it's not a full path
        $data = IMG_PATH() . $data;
    }
    return {TYPE_MAP->{$self->type}->{DATA()}=>$data};
}

# Method:  get_display
# Purpose: Build the value cell
# Params:  0: output type (html, json, or IBEX::RenderObject::Element)
# Returns: Value cell
sub get_display {
    my $self = shift;
    my $output = shift;

    my $tag = TYPE_MAP->{$self->type}->{TAG()};

    # build it on a IBEX::RenderObject so it can be html or json
    my $obj = IBEX::RenderObject->new();
    my $elem = $obj->create_element($tag, $self->params, $self->data,
        {
            'class' => $self->class,
            'title' => $self->title,
        }
    );
    if ($output eq HTML()) {
        return $obj->get_html();
    }
    elsif ($output eq JSON()) {
        return $obj->get_json();
    }
    else {
        return $elem;
    }
}

# Method:  params
# Purpose: Set and get html attributes
# Params:  0+: hash or hashref of html attributes
# Returns: hashref of parameters
sub params {
    my $self = shift;
    while (my $params = shift) {
        if (!ref $params) {
            $params = {$params=>shift};
        }
        foreach my $param (keys %{$params}) {
            if ($params->{$param} =~ /\S/) {
                $self->{PARAMS()}->{$param} = $params->{$param};
            }
        }
    }
    return $self->{PARAMS()};
}

# Method:  title
# Purpose: Set and get title attribute
# Params:  0: title
# Returns: stored title
sub title {
    my $self = shift;
    my $title = shift;
    if ($title =~ /\S/) {
        $self->{TITLE()} = $title;
    }
    return $self->{TITLE()};
}

# Method:  type
# Purpose: Set and get Value object type
# Params:  0: one of TYPE_MAP keys (IMAGE ('image') or TEXT ('text'))
# Returns: stored type
sub type {
    my $self = shift;
    my $type = shift;
    if (exists TYPE_MAP->{$type}) {
        $self->{TYPE()} = $type;
    }
    return $self->{TYPE()};
}

1;
