use strict;

# Package: TBuilder::Element::Group
#
# Purpose: Class for Groups
# 
# Methods: new
#          _init
#          widgets
#          find
#          _set_javascript
#          render
#          get_layer
#          get_javascript

package TBuilder::Element::Group;
use IBEX::RenderObject;
use base qw(TBuilder::Utils::Renderable
            TBuilder::Utils::Tagable
            TBuilder::Utils::Serializable
            TBuilder::Database::Persistent);

use constant {
    TABLE_NAME     => 'tpl_group',
};

use constant CHILD_INFO => {
    'children' => 'widgets',
    'relation' => TBuilder::Database::Persistent::MULTIPLE(),
    'class'    => 'TBuilder::Widget',
};

use constant FIELDS => [
  'name',
  'part_id',
  'parent_id',
  'parent_type',
  'seq',
  'status',
];

use constant EXPORT_FIELDS => [
  'name',
];


# Method:  new
# Purpose: Create a new TBuilder::Element::Group
# Params:  0: name
# Returns: self
sub new {
  my $class = shift;
  my $self  = {};
  bless( $self, $class );
  $self->_init;
  $self->name( $_[0] ) if ( $_[0] );
  $self->_create_tag;
  return $self;
}

# Method:  _init
# Purpose: Sets default values
# Params:  none
# Returns: none
sub _init {
  my $self = shift;
  $self->SUPER::_init;
  $self->{ WIDGETS }     = [];
  $self->{ TAG }         = undef;
  $self->{ NAME }        = undef;
  $self->{ PART_ID }     = undef;
  $self->{ PARENT_ID }   = undef;
  $self->{ PARENT_TYPE } = undef;
  $self->{ STATUS }      = 'A';
  $self->{ IS_LAYER }    = '0';
  $self->{ SEQ }         = undef;
  $self->{ CHECKBOXES }  = [];
  $self->{ JAVASCRIPT }  = undef;
  $self->{ _PARENT }     = undef;
  return;
}

# Method:  widgets
# Purpose: Append and return widgets
# Params:  0+: widgets
# Returns: arrayref of widgets
sub widgets {
  my $self = shift;

  #set reference back to parent
  foreach my $o ( @_ ) {
    $o->_parent( $self );
  }
  return $self->SUPER::widgets( @_ );
}

# Method:  find
# Purpose: Find groups matching search text
# Params:  0: search text
# Returns: arrayref of hashrefs
sub find {
    my $self = shift;
    my $inputs = shift;
    my $part_table   = TBuilder::Element::Part->TABLE_NAME();
    my $group_table  = $self->TABLE_NAME();
    my $widget_table = TBuilder::Widget->TABLE_NAME();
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
SELECT g.id AS id, 
       w.label AS name,
       p.name AS part,
       p.modification_date,
       'Group' AS type
  FROM " . $group_table . " g
 INNER JOIN " . $part_table . " p
    ON g.part_id = p.id
 INNER JOIN " . $widget_table . " w
    ON g.id = w.parent_id
   AND w.seq = 0
 WHERE p.status = 'A'
   AND g.status = 'A'
   AND w.status = 'A'";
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

# Method:  _set_javascript
# Purpose: Sets javascript variables for the group
# Params:  0: javascript string
# Returns: none
sub _set_javascript {
    my $self = shift;
    my $js = shift;
    my $id   = $self->name;
    my $markup = $self->_parent;
    my $opener_id = $markup->get_id(1);

    my $wstr = '';
    foreach my $w ( @{ $self->widgets } ) {
        $wstr .= ',' if $wstr;
        $wstr .= "'".$w->name."'";
    }

    $js .= 'LayerElements[\'' . $id . '\'] = [' . $wstr . '];' . "\n";
    $js .= 'LayerOpener[\'' . $id . '\'] = \'' . $opener_id . '\';' . "\n";
    $self->add_javascript( $js );
    return;
}
 
# Method:  render
# Purpose: Add child widgets to be rendered
# Params:  0: IBEX::RenderObject
# Returns: arrayref of inputs and javascript string
sub render {
    my $self = shift;
    my $obj  = shift;

    my @inputs;
    my $javascript = '';
    foreach my $widget (@{$self->widgets}) {
        my ( $row, $input ) = $widget->render;
        if ($widget->type !~ /Checkbox/) {
            $self->{'CHECKBOXES'} = [];
        }
        next if !$row;
        push @inputs, @{$input} if $input;
        my $group = $obj;
        if ( !$self->is_layer ) {
            my $cols = $obj->get_children;
            my $num = $self->_parent->get_div_block( $widget );
            if ( @{$cols} < $num ) {
                $group = $obj->append_child('span', {
                        'class' => 'block',
                        'id'    => 'group',
                    });
            }
            else {
                $group = $cols->[-1];
            }
            if ( $widget->type =~ /Title/ ) {
                $self->_parent->stop_div_block();
            }
        }
        $group->append_child( $row );
    }
    return \@inputs;
}

# Method:  get_layer
# Purpose: Process a group that exists on a layer
# Params:  0: parent markup index
# Returns: hidden inputs arrayref and javascript string
sub get_layer {
    my $self     = shift;
    my $markup = $self->_parent;
    my $widget = $markup->_parent;
    my $title = ( $widget->type eq 'TBuilder::Widget::RadioGroup' ||
                  $widget->type eq 'TBuilder::Widget::DropDown' ||
                  $widget->type eq 'TBuilder::Widget::SelectBox' ) ? $markup->label :
                                                                     $widget->label;

    my $class = '';
    if ($widget->type eq 'TBuilder::Widget::SuperCheckbox' && $widget->markups->[2] eq $markup) {
        $class = 'negative';
    }
    my $obj = IBEX::RenderObject->new();
    my $layer = $obj->create_element('div');
    my $inputs = $self->render( $layer );

    my $jsonvar = 'window["layer_' . $self->name() . '"] = {';
    $jsonvar =~ s/\./_/g;
    $jsonvar .= 'title:"'.$title.'",';
    $jsonvar .= 'titleClass:"'.$class.'",' if $class;
    $jsonvar .= 'obj:'.$obj->get_json;
    $jsonvar .= "};\n";
    $self->_set_javascript($jsonvar);
    return $inputs;
}

# Method:  get_javascript
# Purpose: Get javascript string for group
# Params:  none
# Returns: javascript string
sub get_javascript {
    my $self = shift;
    my $js = $self->SUPER::get_javascript();

    foreach my $w ( @{ $self->widgets } ) {
        $js .= $w->get_javascript;
    }
    return $js;
}

1;
