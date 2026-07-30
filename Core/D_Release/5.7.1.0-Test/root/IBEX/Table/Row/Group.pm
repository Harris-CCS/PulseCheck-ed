use strict;

# Package: IBEX::Table::Row::Group
#
# Purpose: Group rows together
#
# Methods: add_rows
#          filter_rows
#          get_add_more
#          get_display
#          get_first_row
#          get_group_id
#          get_title
#          group_key
#          sort_rows
#          table
#          _sort
#

package IBEX::Table::Row::Group;

use Scalar::Util qw(weaken);
use IBEX::die_handler;
use IBEX::RenderObject::Element;
use IBEX::Table::Constants qw(:all);
use IBEX::Table::Row;
use base 'IBEX::Table::Common';

use constant PARAMS => {
  'group_key' => 'ungrouped',
  'rows'      => ['IBEX::Table::Row'],
  'table'     => '',
  'title'     => 'IBEX::Table::Format',
  'indicator' => 'IBEX::Table::Format',
};

# Method:  add_rows
# Purpose: add rows to the group
# Params:  0: array or arrayref of IBEX::Table::Row objects
# Returns: none
sub add_rows {
  my $self = shift;
  my @rows = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $row (@rows) {
    if (ref $row ne 'IBEX::Table::Row') {
      $row = IBEX::Table::Row->new(
        'fields' => $row,
      );
    }
    push @{$self->rows()}, $row;
  }
  return;
}

# Method:  filter_rows
# Purpose: filter rows based on table filters
# Params:  0: array or arrayref of rows
# Returns: arrayref of rows
sub filter_rows {
  my $self = shift;
  my $rows = ref $_[0] eq ref [] ? shift : [@_];

  my $table = $self->table();
  if (my $filters = $table->filters()) {
    foreach my $field_name (keys %{$filters}) {
      my $filtered_values = $table->filtered_values($field_name);
      next if !@{$filtered_values};

      my $filter_on = $table->find_column($field_name)->filter_on();

      my @filtered_rows = grep {
        my $value = $filter_on->format_text($_);
        scalar grep {
          my $match = $_->{'match'} || $_->{'value'};
          (ref $match eq ref qr//) ? $value =~ $match : lc $value eq lc $match;
        } @{$filtered_values};
      } @{$rows};
      $rows = \@filtered_rows;
    }
  }

  return $rows;
}

# Method:  get_add_more
# Purpose: get display for add more row
# Params:  none
# Returns: IBEX::RenderObject::Element object
sub get_add_more {
  my $self = shift;
  my $table = $self->table();

  return IBEX::RenderObject::Element->new('tr', {
    'id'       => $self->get_group_id().'_add_more',
    'children' => [
      ['td', {
        'class'     => 'link',
        'colSpan'   => $table->column_span(),
        'name'      => 'add',
        'innerHTML' => 'Add More',
        'style'     => 'border-top:white;text-align:center;',
      }]
    ]
  });
}

# Method:  get_display
# Purpose: get display for the group
# Params:  0: row count (0 or 1)
# Returns: IBEX::RenderObject::Element object
sub get_display {
  my $self = shift;
  my $row_count = shift;

  my $total_rows = $self->rows();
  my $filtered_rows = $self->filter_rows($total_rows);

  my $table = $self->table();
  my $grouped = $table->group_switch();
  my $title = $self->title();

  return if !@{$filtered_rows} && $grouped && $title;

  my $group_id = $self->get_group_id();
  my $editable = $table->editable();
  my $expanded = $table->group_expanded();
  my $group = IBEX::RenderObject::Element->new('tbody', {
    'id'          => $group_id,
    'onmouseover' => 'new AjaxTableGroup(this);',
  });
  if ($grouped) {
    my $title_row = $group->append_child('tr', {
      'id'       => $group_id.'_title',
      'class'    => ROW_CLASS()->[$row_count],
      'style'    => $title ? '' : 'display:none',
    });
    my $title_cell = $title_row->append_child('td', {
      'class'    => 'grid_bordered hand',
      'colSpan'  => $table->column_span(),
      'children' => [
        ['img', {
          'id'  => $group_id.'_image',
          'src' => 'rmi/images/' . ($expanded ? 'down' : 'up' ) . '.gif',
        }],
        ['span', {
          'innerHTML' => '&nbsp;',
        }],
      ]
    });
    if ($title) {
      $title_cell->append_child('span', {
        'style'     => 'padding-left:10px;font-weight:bold;',
        'innerHTML' => $self->get_title($filtered_rows),
      });
      my $count_display = %{$table->filters()} ? @{$filtered_rows}.'/'.@{$total_rows} : scalar @{$total_rows};
      $title_cell->append_child('span', {
        'id'        => $group_id.'_count',
        'style'     => 'padding-left:10px;',
        'innerHTML' =>  '('.$count_display.')',
      });
    }
  }

  my $id_field = $table->id_field();
  my $columns = $table->get_columns();
  my $table_id = $table->table_id();
  my $row_buttons = $table->row_buttons();
  my $row_class = $table->row_class();
  my $row_editable = $table->row_editable();
  my $row_indicator = $table->row_indicator();

  my $sorted_rows = $self->sort_rows($filtered_rows);  
  foreach my $row (@{$sorted_rows}) {
    $row->id_field($id_field);
    $row->set_columns($columns);
    $row->table_editable($editable);
    $row->table_id($table_id);
    $row->group_id($group_id);

    $row->buttons($row_buttons);
    $row->class($row_class);
    $row->editable($row_editable);
    $row->indicator($row_indicator);

    my $row_display = $row->get_display(ROW_CLASS()->[$row_count]);
    if ($grouped && !$expanded) {
      $row_display->set_style('display'=>'none');
    }
    else {
      $row_count = $row_count ? 0 : 1;
    }
    $group->append_child($row_display);
  }

  if ($editable) {
    my @row_classes = $grouped && !$expanded ? (ROW_CLASS()->[$row_count]) :
                      $row_count ? reverse @{ROW_CLASS()} : @{ROW_CLASS()};
    $group->set_attribs({'rowClasses'=>"['".join("','", @row_classes)."']"});
    if (!$title && $table->query_add()) {
      $group->append_child($self->get_add_more());
    }
  }
  return $group;
}

# Method:  get_first_row
# Purpose: get the first row of the group
# Params:  none
# Returns: IBEX::Table::Row object or undef if none
sub get_first_row {
  my $self = shift;
  return $self->rows()->[0];
}

# Method:  get_group_id
# Purpose: get html id for group
# Params:  none
# Returns: html id
sub get_group_id {
  my $self = shift;
  return $self->table()->table_id().'_group_'.$self->group_key();
}

# Method:  get_title
# Purpose: get group title to display based on self->title
# Params:  none
# Returns: group title text
sub get_title {
  my $self = shift;
  my $rows = shift;

  my $title_text;
  if (my $title = $self->title()) {
    $title_text = $title->format_text($self->get_first_row(),1);
  }
  if (my $indicator = $self->indicator()) {
    foreach my $row (@{$rows}) {
      if (my $icon = $indicator->format_text($row,1)) {
        $title_text .= $icon;
        last;
      }
    }
  }

  return $title_text;
}

# Method:  group_key
# Purpose: set and get the unique key for the group
#          (replaces quotes and spaces)
# Params:  0: the cheat string
# Returns: unique key for the group
sub group_key {
  my $self = shift;
  my $group_key = shift;

  $group_key = $self->SUPER::group_key($group_key);
  $group_key =~ tr/"' /___/;

  return $group_key;
}

# Method:  sort_rows
# Purpose: sort rows based on table->sorts
# Params:  0: array or arrayref of row objects
# Returns: arrayref of IBEX::Table::Row objects
sub sort_rows {
  my $self = shift;
  my $rows = ref $_[0] eq ref [] ? shift : [@_];

  @{$rows} = sort { $self->_sort() } @{$rows};
  return $rows;
}

# Method:  table
# Purpose: Set and get parent table object
# Params:  0: IBEX::Table object
# Returns: parent table
sub table {
  my $self = shift;
  my $table = shift;

  if ($table) {
    weaken($self->{'table'} = $table);
  }
  return $self->{'table'};
}

# Method:  _sort
# Purpose: sort routine
# Params:  none ($a, $b are passed from sort)
# Returns: Value suitable for a call to sort {}
sub _sort {
  my $self = shift;

  my $table = $self->table();
  my $compare = 0;
  foreach my $sort (@{$table->sorts()}) {
    my ($field) = keys %{$sort};
    my $column = $table->find_column($field);
    next unless $column;    
    my $a_text = $a->get_sort_text($column);
    my $b_text = $b->get_sort_text($column);
    if ($column->isa('IBEX::Table::Column::Date')) {
      $a_text = '0' if $a_text =~ /\D/;
      $b_text = '0' if $b_text =~ /\D/;
    }
    $compare = lc $a_text cmp lc $b_text;
    if ($compare) {
      my ($order) = values %{$sort};
      $compare = $order * $compare;
      last;
    }
  }
  return $compare;
}

1;
