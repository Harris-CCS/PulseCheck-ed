use strict;

# Package: TBuilder::Widget
#
# Purpose: Base class for Widgets
# 
# Methods: new
#          label
#          _init
#          find
#          get_height
#          get_javascript
#          get_width
#          get_num
#          _set_layer
#          _set_input
#          _set_javascript
#          _short_type
#          get_cbd
#          markups

package TBuilder::Widget;
use POSIX qw(ceil floor);
use IBEX::RenderObject::Element;
use base qw(TBuilder::Utils::Renderable
            TBuilder::Utils::Tagable
            TBuilder::Utils::Serializable
            TBuilder::Utils::Riskifiable
            TBuilder::Database::Persistent);

use constant {
    HEIGHT  => 15,
    RLINDEX => 0,

    TABLE_NAME   => 'tpl_widget',
    CLASS_COLUMN => 'type',
};

use constant CHILD_INFO => {
    'children' => 'markups',
    'relation' => TBuilder::Database::Persistent::MULTIPLE(),
    'class'    => 'TBuilder::Meta::Markup',
};

use constant FIELDS => [
    'name',
    'label',
    'type',
    'part_id',
    'parent_id',
    'parent_type',
    'seq',
    'status',
];

use constant EXPORT_FIELDS => [
  'name',
  'label',
];


# Method:  new
# Purpose: Create a new TBuilder::Widget::*
# Params:  0: name
#          1: label
# Returns: self
sub new {
    my $class = shift;
    my $name = shift;
    my $label = shift;
    my $self  = {};
    bless( $self, $class );
    $self->_init;
    $self->{ 'SHOW_LABEL' } = 1;
    $self->{ CHECK_ALL } = undef;
    $self->name( $name ) if ( $name );
    $self->label( $label ) if ( $label );
    $self->_create_tag;
    return $self;
}

# Method:  label
# Purpose: Set/Get label
# Params:  0: label (optional)
# Returns: label with double single quotes inplace of double quotes
sub label {
    my $self = shift;
    my $word = shift;
    if ( $word ) {
        $self->{ LABEL } = $word;
    }
    $word = $self->{ LABEL };
    $word =~ s/\"/\'\'/g;
    return $word;
}

# Method:  _init
# Purpose: Sets default values
# Params:  none
# Returns: none
sub _init {
    my $self = shift;
    $self->SUPER::_init;
    $self->{ NAME }        = undef;
    $self->{ LABEL }       = '';
    $self->{ PART_ID }     = undef;
    $self->{ PARENT_ID }   = undef;
    $self->{ PARENT_TYPE } = undef;
    $self->{ STATUS }      = 'A';
    $self->{ SHOW_LABEL }  = 1;
    $self->{ TAG }         = undef;
    $self->{ MARKUPS }     = [];
    $self->{ JAVASCRIPT }  = undef;
    $self->{ SEQ }         = undef;
    $self->{ WIDTH }       = 200;
    $self->{ HAS_LAYER }   = undef;
    $self->{ INPUTS }      = [];
    return;
}

# Method:  find
# Purpose: Find widgets matching search text (only RadioGroup,DropDown,SelectBox)
# Params:  0: search text
# Returns: arrayref of hashrefs
sub find {
    my ( $self, $inputs ) = @_;
    my $part_table  = TBuilder::Element::Part->TABLE_NAME();
    my $widget_table = $self->TABLE_NAME();
    my $search;
    my $other_constraints;
    if (ref $inputs eq ref {}) {
      foreach my $field (keys %$inputs) {
        if ($field eq 'name') {
          $search = $inputs->{$field};
        } elsif ($field eq 'site') {
          $other_constraints .= <<EOSQL;
   AND p.site = '$inputs->{$field}'
EOSQL
        }
      }
    } else {
      $search = $inputs;
    }

    my $sql = "
SELECT w.id AS id,
       w.label AS name,
       p.name AS part,
       p.modification_date,
       'Widget' AS type
  FROM " . $widget_table . " w
 INNER JOIN " . $part_table . " p
    ON w.part_id = p.id
 WHERE p.status = 'A'
   AND w.status = 'A'
   AND w.type IN ('TBuilder::Widget::RadioGroup','TBuilder::Widget::DropDown','TBuilder::Widget::SelectBox')";
    $sql .= $other_constraints if defined $other_constraints;
    if ( length $search ) {
        $sql .= "
   AND w.label LIKE '%" . $search . "%'";
    }
    $sql .= "
 ORDER BY w.label";

    my @data;
    while ( my $data = $self->db->select_rows($sql) ) {
        push @data, $data;
    }
    return \@data;
}

# Method:  get_height
# Purpose: Get the html height of the widget in pixels (estimate)
# Params:  none
# Returns: estimate of pixel height
sub get_height {
    my $self      = shift;
    my $rowLength = ( $self->HEIGHT() == 18 ) ? 30 : 35;
    my $rowHeight = ( $self->HEIGHT() == 18 ) ? 18 : 15;
    my $length    = $self->weighted_length();
    my $height    = $self->HEIGHT() - $rowHeight;
    my $layer     = 0;
    my $rf        = 0;
    my $ra        = 0;

    foreach my $markup ( @{ $self->markups } ) {
        $layer = 2 if ( $markup->layer );
        $rf = 2 if ( $markup->risk_factor );
        $ra = 2 if ( $markup->risk_alert );
    }

    my $lines = ceil( ( $length + $layer + $rf + $ra ) / $rowLength ) || 1;
    return ( $height + ( $rowHeight * $lines ) );
}

# Method:  get_javascript
# Purpose: Get javascript string for widget
# Params:  none
# Returns: javascript string
sub get_javascript {
    my $self = shift;
    my $js = $self->SUPER::get_javascript();

    foreach my $m ( @{ $self->markups } ) {
        if ( my $layer = $m->layer ) {
            $js .= $layer->get_javascript();
        }
    }
    return $js;
}

# Method:  get_width
# Purpose: probably dont need this
# Params:  none
# Returns: width
sub get_width {
    my $self = shift;
    return $self->{ WIDTH };
}

# Method:  get_num
# Purpose: probably dont need this
# Params:  none
# Returns: 1
sub get_num {
    my $self = shift;
    return 1;
}

# Method:  _set_layer
# Purpose: Sets layer parameters
# Params:  0: markup seq number (only for RadioGroup)
# Returns: none
sub _set_layer {
    my $self = shift;
    my $i    = shift;
    my $input = $self->markups->[$i]->layer->get_layer();
    $self->inputs( @{ $input } );
    $self->has_layer( 1 );
    return;
}

# Method:  _set_input
# Purpose: Create a hidden input box
# Params:  0: markup seq number (only for SelectBox)
# Returns: none
sub _set_input {
    my $self = shift;
    my $i = $self->type eq 'TBuilder::Widget::SelectBox' ? shift : $self->RLINDEX();

    my $type = ( $self->type eq 'TBuilder::Widget::TextBox' ) ? 'textarea' : 'input';
    my $markup = $self->markups->[$i];
    my $input = IBEX::RenderObject::Element->new( $type, { id => $markup->get_id.'.h', name => $markup->get_name_attr } );
    $self->inputs( $input );
    return;
}

# Method:  _set_javascript
# Purpose: Sets javascript variables for the widget
# Params:  none
# Returns: none
sub _set_javascript {
    my $self = shift;

    my $type = $self->type;
    my ( @values, @layers, @units, @clinids );
    foreach my $markup (@{$self->markups}) {
        if ($type eq 'TBuilder::Widget::RadioGroup' ||
            $type eq 'TBuilder::Widget::DropDown' ||
            $type eq 'TBuilder::Widget::SelectBox' ||
            $type eq 'TBuilder::Widget::SuperCheckbox' ||
            $type eq 'TBuilder::Widget::Checkbox' ||
            $type eq 'TBuilder::Widget::Title' ||
            $type eq 'TBuilder::Widget::SubTitle') {

            my $value = $markup->get_value_attr;
            push @values, $value;
            if (my $clinid = $markup->identifier) {
                push @clinids, {
                    'clinid' => $clinid,
                    'value'  => $value,
                    'name'   => $markup->get_id,
                };
            }
            push @units, $markup->wording if $self->name =~ /\.u$/;
        }
        my $layer_id = $markup->layer ? $markup->layer->name() : '';
        push @layers, $layer_id;
    }

    my $widget_id = $self->name();
    my $js = 'WidgetType["'.$widget_id.'"] = "'.$type.'";'."\n";
    $js .= 'ValueAttrs["'.$widget_id.'"] = ["'.(join '","', @values).'"];'."\n" if @values;
    $js .= 'Layers["'.$widget_id.'"] = ["'.(join '","', @layers).'"];'."\n";
    $js .= 'Units["'.$widget_id.'"] = ["'.(join '","', @units).'"];'."\n" if @units;

    foreach my $map (@clinids) {
        $js .= 'addToList(ClinicalIds, "'.$map->{'clinid'}.'", {"'.$map->{'name'}.'":"'.$map->{'value'}.'"});'."\n";
    }

    $js .= $self->get_risk_light_js;
    $js .= $self->get_risk_content_js;
    $self->add_javascript( $js );
    return;
}

# Method:  _short_type
# Purpose: Returns the Widget type
# Params:  none;
# Returns: widget type
sub _short_type {
    my $self = shift;
    my @class = split '::', ref $self;
    return $class[-1];
}

# Method:  get_cbd
# Purpose: Append CBD links to widget
# Params:  0: RenderObject::Element
# Returns: none
sub get_cbd {
    my $self = shift;
    my $row  = shift;
    my $cbd  = $self->get_part->cbd();

    if ( $cbd ) {
        foreach my $markup ( @{ $self->markups } ) {
            my $charge = $markup->_get_charge;
            if ( $charge =~ /QX/ ) {
                my $opt = $row->append_child('div', {'class' => 'cbd_row',
                        'children' => [
                        ['img', {'class' => 'cbd_img'}, $cbd->get_status( $charge ) ],
                        ['span', {'class' => 'cbd_text', 'innerHTML' => $markup->get_label}]
                        ]
                    });
            }
        }
    }
    return;
}

# Method:  markups
# Purpose: Append and return markups
# Params:  0+: markups
# Returns: arrayref of markups
sub markups {
    my $self = shift;
    my @markups = @_;

    foreach my $m ( @markups ) {
        $m->_parent( $self );
    }
    return $self->SUPER::markups( @markups );
}

1;
