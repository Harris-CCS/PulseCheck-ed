use strict;

# Package: IBEX::Table
#
# Purpose: Ajax table
#
# Methods: new
#          add_buttons
#          add_columns
#          add_groups
#          add_links
#          add_rows
#          column_span
#          editable
#          filtered_values
#          filters
#          find_column
#          get_buttons
#          get_columns
#          get_display
#          get_group_buttons
#          get_groups
#          get_links
#          get_table_body
#          get_table_footer
#          get_table_header
#          get_table_title_row
#          group
#          group_by
#          group_expanded
#          group_indicator
#          group_sort_reverse
#          group_switch
#          group_title
#          id_field
#          is_filtered
#          query_add
#          query_refresh
#          query_remove
#          query_save
#          row
#          row_buttons
#          row_class
#          row_editable
#          row_indicator
#          save_label
#          sort_order
#          sort_rank
#          sorts
#          table_id
#          table_title
#          url
#
# Tests: IBEX_Table.t

package IBEX::Table;

use IBEX::RenderObject;
use IBEX::RenderObject::Element;
use IBEX::Table::Constants qw(:all);
use IBEX::Table::Column;
use IBEX::Table::Format;
use IBEX::Table::Row;
use IBEX::Table::Row::Group;

use constant PARAMS => [
  'editable',
  'id_field',
  'query_add',
  'query_refresh',
  'query_remove',
  'query_save',
  'table_id',
  'table_title',
  'url',
  'url_add',
  'url_refresh',
  'url_remove',
  'url_save',
];

use constant ROW_PARAMS => {
  'buttons'   => 'row_buttons',
  'class'     => 'row_class',
  'editable'  => 'row_editable',
  'indicator' => 'row_indicator',
};

use constant GROUP_PARAMS => {
  'by'           => 'group_by',
  'expanded'     => 'group_expanded',
  'indicator'    => 'group_indicator',
  'sort_reverse' => 'group_sort_reverse',
  'switch'       => 'group_switch',
  'title'        => 'group_title',
};

use constant GROUP_TOGGLE_OPTIONS => [
  # 0 for off
  {
    'src'   => '/rmi/images/button_expand_all.gif',
    'title' => 'Group All',
  },
  # 1 for on
  {
    'src'   => '/rmi/images/button_collapse_all.gif',
    'title' => 'Expand All',
  },
];

use constant {
  FILTERED_TITLE_ADD_ON  => ': Filtered',
};


# Method:  new
# Purpose: Create a new IBEX::Table object
# Params:  0: parameters hash or hashref
#             keys: columns, rows, and values in PARAMS constant
#             (all are optional because they can be set with methods)
# Returns: self
sub new {
  my $class = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  my $self = bless {
    'columns' => [],
    'groups'  => [],
    'rows'    => [],
    'lookup'  => {},
  }, $class;

  foreach my $param (@{PARAMS()}) {
    if ($params->{$param}) {
      $self->$param($params->{$param});
    }
  }

  if (ref $params->{'columns'} eq ref []) {
    $self->add_columns($params->{'columns'});
  }
  if (ref $params->{'rows'} eq ref []) {
    $self->add_rows($params->{'rows'});
  }

  return $self;
}

# Method:  add_buttons
# Purpose: Add buttons to table
# Params:  0+: array or arrayref of IBEX::RenderObject::Element objects
# Returns: none
sub add_buttons {
  my $self = shift;
  my @buttons = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $button (@buttons) {
    push @{$self->{'buttons'}}, $button;
  }

  return;
}

# Method:  add_columns
# Purpose: Add columns to table
# Params:  0+: array or arrayref of
#               IBEX::Table::Column objects
#                 or
#               hashrefs of parameters for IBEX::Table::Column
# Returns: none
sub add_columns {
  my $self = shift;
  my @columns = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $column (@columns) {
    if (!UNIVERSAL::isa($column, 'IBEX::Table::Column')) {
      $column = IBEX::Table::Column->new($column);
    }
    push @{$self->{'columns'}}, $column;
    $self->{'lookup'}->{$column->get_field_name()} = $column;
  }

  return;
}

# Method:  add_groups
# Purpose: Add user defined groups
# Params:  0+: array or arrayref of
#               IBEX::Table::Row::Group objects
#                 or
#               hashrefs of parameters for IBEX::Table::Row::Group
# Returns: none
sub add_groups {
  my $self = shift;
  my @groups = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $group (@groups) {
    if (ref $group ne 'IBEX::Table::Row::Group') {
      $group = IBEX::Table::Row::Group->new($group);
    }
    $group->table($self);
    push @{$self->{'groups'}}, $group;
  }
  return;
}

# Method:  add_links
# Purpose: Add links to table
# Params:  0+: array or arrayref of IBEX::RenderObject::Element objects
# Returns: none
sub add_links {
  my $self = shift;
  my @links = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $link (@links) {
    push @{$self->{'links'}}, $link;
  }

  return;
}
# Method:  add_rows
# Purpose: Add rows to table
# Params:  0: array or arrayref of
#              IBEX::Table::Row objects
#                or
#              hashrefs of parameters for IBEX::Table::Row
# Returns: none
sub add_rows {
  my $self = shift;
  my @rows = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $row (@rows) {
    if (ref $row ne 'IBEX::Table::Row') {
      $row = IBEX::Table::Row->new(
        'fields'   => $row,
      );
    }
    push @{$self->{'rows'}}, $row;
  }

  return;
}

# Method:  column_span
# Purpose: get the number of columns the table spans
# Params:  none
# Returns: columns
sub column_span {
  my $self = shift;
  return @{$self->get_columns()} + $self->editable();
}

# Method:  editable
# Purpose: set and get parameter to make the table editable
# Params:  0: boolean (optional)
# Returns: boolean
sub editable {
  my $self = shift;
  my $edit = shift;

  if ($edit && !$self->{'editable'}) {
    $self->{'editable'} = 1;
  }
  return $self->{'editable'};
}

# Method:  filtered_values
# Purpose: get filters for field requested
# Params:  0: IBEX::Table::Field object
# Returns: arrayref of filter values
sub filtered_values {
  my $self = shift;
  my $field_name = shift;

  my @values;
  if (my $filters = $self->filters()) {
    if (exists $filters->{$field_name}) {
      my $column = $self->find_column($field_name);
      foreach my $value (@{$filters->{$field_name}}) {
        push @values, grep {$value eq $_->{'value'}} @{$column->filters()};
      }
    }
  }

  return \@values;
}

# Method:  filters
# Purpose: set and get filters for table
# Params:  0: hash or hashref where
#              keys are field names (not objects)
#                and
#              values are arrayrefs of the values to match
# Returns: filters hashref
sub filters {
  my $self = shift;
  my $filters = ref $_[0] eq ref {} ? shift : {@_};

  if (keys %{$filters}) {
    $self->{'filters'} = $filters;
  }
  return $self->{'filters'} || {};
}

# Method:  find_column
# Purpose: get the column that matches the field name
# Params:  0: field name (not object)
# Returns: IBEX::Table::Column object
sub find_column {
  my $self = shift;
  my $field_name = shift;
  return $self->{'lookup'}->{$field_name};
}

# Method:  get_buttons
# Purpose: Add buttons to table
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_buttons {
  my $self = shift;

  my $buttons = IBEX::RenderObject::Element->new('th', {
    'colSpan' => $self->column_span(),
    'id'      => $self->table_id() . '_buttons',
  });

  $buttons->append_child('button', {
      'id'        => $self->table_id().'_save_all',
      'name'      => 'save_all',
      'innerHTML' => ($self->save_label() || 'Enter'),
    });
  if (my $additional = $self->{'buttons'}) {
    foreach my $button (@{$additional}) {
      $buttons->append_child($button);
    }
  }
  return $buttons;
}

# Method:  get_columns
# Purpose: get columns array
# Params:  none
# Returns: columns arrayref
sub get_columns {
  my $self = shift;
  return $self->{'columns'};
}

# Method:  get_display
# Purpose: Build the table for display
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_display {
  my $self = shift;

  my $table = IBEX::RenderObject::Element->new('table',{
    'id'           => $self->table_id(),
    'class'        => 'grid',
    'onmouseover'  => 'new AjaxTable(this);',    
    'queryRefresh' => $self->query_refresh(),
    'url'          => $self->url(),
    'urlRefresh'   => $self->url_refresh(),
  });

  $table->append_child($self->get_table_header());
  my $tbodies = $self->get_table_body();
  foreach my $tbody (@{$tbodies}) {
    $table->append_child($tbody);
  }

  if ($self->editable()) {
    $table->append_child($self->get_table_footer());
    $table->set_attribs({
      'editable'    => 1,
      'queryAdd'    => $self->query_add(),
      'querySave'   => $self->query_save(),
      'queryRemove' => $self->query_remove(),
      'urlAdd'      => $self->url_add(),
      'urlSave'     => $self->url_save(),
      'urlRemove'   => $self->url_remove(),
    });
  }

  return $table;
}

# Method:  get_group_buttons
# Purpose: Get the grouping buttons
# Params:  none
# Returns: IBEX::RenderObject::Element object
sub get_group_buttons {
  my $self = shift;

  my $buttons;
  if ($self->group()) {
    my $expanded = $self->group_switch() && !$self->group_expanded();
    $buttons = IBEX::RenderObject::Element->new('span', {'style'=>'float:left;'});

    $buttons->append_child('img', GROUP_TOGGLE_OPTIONS()->[$expanded], {
      'id'     => $self->table_id().'_group_expand',
      'toggle' => $expanded,
    });
  }
  return $buttons;
}

# Method:  get_groups
# Purpose: Get the groups after filtering and sorting rows
# Params:  none
# Returns: arrayref of IBEX::Table::Row::Group objects
sub get_groups {
  my $self = shift;

  if (!@{$self->{'groups'}}) {
    my $rows = $self->{'rows'};
    if ($self->group_switch()) {
      my $group_by = $self->group_by();
      my $group_title = $self->group_title();
      my $group_indicator = $self->group_indicator();

      my @groups;
      my $row_groups = {};
      foreach my $row (@{$rows}) {
        my $group_key = lc $group_by->format_text($row);
        if (!exists $row_groups->{$group_key}) {
          my $row_group = IBEX::Table::Row::Group->new(
            'group_key' => $group_key,
            'title'     => $group_title,
            'indicator' => $group_indicator,
          );
          push @groups, $row_group;
          $row_groups->{$group_key} = $row_group;
        }
        $row_groups->{$group_key}->add_rows($row);
      }
      my $sort_function = $self->group_sort_reverse() ? 
      sub {lc $b->get_title() cmp lc $a->get_title()} :
      sub {lc $a->get_title() cmp lc $b->get_title()};

      @groups = sort $sort_function @groups;
      push @groups, IBEX::Table::Row::Group->new();
      $self->add_groups(@groups);
    }
    else {
      $self->add_groups(
        IBEX::Table::Row::Group->new(
          'rows'  => $rows,
        )
      );
    }
  }

  return $self->{'groups'};
}

# Method:  get_links
# Purpose: Build the links for the table title bar
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_links {
  my $self = shift;
  
  my $links = IBEX::RenderObject::Element->new('span',{'style'=>'float:right;'});
  foreach my $link (@{$self->{'links'}}) {
    $links->append_child($link);
  }

  return $links;
}

# Method:  get_table_body
# Purpose: Build the table body
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_table_body {
  my $self = shift;

  my @tbodies;
  my $row_count = 0;
  foreach my $group (@{$self->get_groups()}) {
    if (my $tbody = $group->get_display($row_count)) {
      push @tbodies, $tbody;
      $row_count = $row_count ? 0 : 1;
    }
  }
  return \@tbodies;
}

# Method:  get_table_footer
# Purpose: Build the table footer row
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_table_footer {
  my $self = shift;

  my $footer = IBEX::RenderObject::Element->new('tfoot', {
      'children' => [
        ['tr', {
            'id'       => $self->table_id().'_footer',
            'children' => [$self->get_buttons()],
          },
        ],
      ],
    });
  return $footer;
}

# Method:  get_table_header
# Purpose: Build the table header rows
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_table_header {
  my $self = shift;

  my $header = IBEX::RenderObject::Element->new('thead', {
    'id' => $self->table_id().'_header',
  });
  $header->append_child('script',{'text'=>'loadJS("/javascript/ajax_table.js");'});

  if (my $table_title_row = $self->get_table_title_row()) {
    $header->append_child($table_title_row);
  }

  my $title_row = $header->append_child('tr', {'id' => $self->table_id().'_header_title'});
  
  my $filter_row = IBEX::RenderObject::Element->new('tr',{
    'id' => $self->table_id().'_header_filter',
  });
  $filter_row->append_child('script',{'text'=>'loadJS("client05.js");'});
  
  my $filterable;
  foreach my $column (@{$self->get_columns()}) {
    $title_row->append_child($column->get_title_display($self));
    $filter_row->append_child($column->get_filter_display($self));
    $filterable = 1 if $column->filters();
  }

  if ($self->editable()) {
    $title_row->append_child('th');
    $filter_row->append_child('th', {'class'=>'filter_none'});
  }

  if ($filterable) {
    $header->append_child($filter_row);
  }

  return $header;
}

# Method:  get_table_title_row
# Purpose: Build the table title row
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_table_title_row {
  my $self = shift;

  my $row = IBEX::RenderObject::Element->new('tr', {
    'id' => $self->table_id().'_header_table_title',
  });
  my $table_title_cell = $row->append_child('th', {
    'colSpan' => $self->column_span(),
  });

  if (my $group_buttons = $self->get_group_buttons()) {
    $table_title_cell->append_child($group_buttons);
  }

  $table_title_cell->append_child('span', {
    'style'    => 'float:left;',
    'children' => [
      ['img', {
        'id'     => $self->table_id().'_refresh',
        'src'    => '/rmi/images/refresh.gif',
        'title'  => 'Refresh',
      }],
    ],
  });
  $table_title_cell->append_child($self->get_links());

  my $table_title = $self->table_title();
  if ($table_title) {
    $table_title_cell->append_child('span', {
      'innerHTML' => $table_title,
    });
  }

  return $row;
}

# Method:  group
# Purpose: set and get the group params
# Params:  0: hash or hashref of group params (by,title)
# Returns: hashref of group params (or undef if not set)
sub group {
  my $self = shift;
  my $group = ref $_[0] eq ref {} ? shift : {@_};

  foreach my $param (keys %{$group}) {
    if (exists GROUP_PARAMS()->{$param}) {
      my $method = GROUP_PARAMS()->{$param};
      $self->$method($group->{$param});
    }
  }
  return $self->{'group'};
}

# Method:  group_by
# Purpose: set and get the group by format object
# Params:  0: IBEX::Table::Format object or hashref for the format object
# Returns: IBEX::Table::Format object (or undef if not set)
sub group_by {
  my $self = shift;
  my $by = shift;

  if ($by) {
    if (!UNIVERSAL::isa($by,'IBEX::Table::Format')) {
      $by = IBEX::Table::Format->new($by);
    }
    $self->{'group'}->{'by'} = $by;
  }
  return $self->{'group'}->{'by'};
}

# Method:  group_expanded
# Purpose: set and get the boolean to expand the group
# Params:  0: boolean (optional)
# Returns: true if on
sub group_expanded {
  my $self = shift;
  my $expanded = shift;

  if (defined $expanded) {
    $self->{'group'}->{'expanded'} = $expanded;
  }
  return $self->{'group'}->{'expanded'};
}

# Method:  group_indicator
# Purpose: set and get the group indicator format object
# Params:  0: IBEX::Table::Format object or hashref for the format object
# Returns: IBEX::Table::Format object (or undef if not set)
sub group_indicator {
  my $self = shift;
  my $indicator = shift;

  if ($indicator) {
    if (!UNIVERSAL::isa($indicator,'IBEX::Table::Format')) {
      $indicator = IBEX::Table::Format->new($indicator);
    }
    $self->{'group'}->{'indicator'} = $indicator;
  }
  return $self->{'group'}->{'indicator'};
}

# Method:  group_sort_reverse
# Purpose: set and get the switch to sort the groups reversely
# Params:  0: boolean (optional)
# Returns: true if groups should sort z .. a
sub group_sort_reverse {
  my $self = shift;
  my $sort_reverse = shift;

  if (defined $sort_reverse) {
    $self->{'group'}->{'sort_reverse'} = $sort_reverse;
  }
  return $self->{'group'}->{'sort_reverse'};
}

# Method:  group_switch
# Purpose: set and get the group on/off switch
# Params:  0: boolean (optional)
# Returns: true if on
sub group_switch {
  my $self = shift;
  my $switch = shift;

  if (defined $switch) {
    $self->{'group'}->{'switch'} = $switch;
  }
  return $self->{'group'}->{'switch'};
}

# Method:  group_title
# Purpose: set and get the group title format object
# Params:  0: IBEX::Table::Format object or hashref for the format object
# Returns: IBEX::Table::Format object (or undef if not set)
sub group_title {
  my $self = shift;
  my $title = shift;

  if ($title) {
    if (!UNIVERSAL::isa($title,'IBEX::Table::Format')) {
      $title = IBEX::Table::Format->new($title);
    }
    $self->{'group'}->{'title'} = $title;
  }
  return $self->{'group'}->{'title'};
}

# Method:  id_field
# Purpose: set and get the ID field for rows
# Params:  0: IBEX::Table::Field object (optional)
# Returns: IBEX::Table::Field
sub id_field {
  my $self = shift;
  my $id_field = shift;

  if ($id_field) {
    $self->{'id_field'} = $id_field;
  }
  return $self->{'id_field'};
}

# Method:  is_filtered
# Purpose: check if the table is filtered
# Params:  none
# Returns: boolean
sub is_filtered {
  my $self = shift;

  if (my $filters = $self->filters()) {
    foreach my $field (keys %{$filters}) {
      return 1 if @{$self->filtered_values($field)};
    }
  }
  return;
}

# Method:  query_add
# Purpose: set and get query string for adds
# Params:  0: query string (optional)
# Returns: query string
sub query_add {
  my $self = shift;
  my $query_add = shift;

  if ($query_add) {
    $self->{'query_add'} = $query_add;
  }
  return $self->{'query_add'};
}

# Method:  query_refresh
# Purpose: set and get query string for filters and sorts
# Params:  0: query string (optional)
# Returns: query string
sub query_refresh {
  my $self = shift;
  my $query = shift;

  if ($query) {
    $self->{'query_refresh'} = $query;
  }

  return $self->{'query_refresh'};
}

# Method:  query_remove
# Purpose: set and get query string for remove
# Params:  0: query string (optional)
# Returns: query string
sub query_remove {
  my $self = shift;
  my $query_remove = shift;

  if ($query_remove) {
    $self->{'query_remove'} = $query_remove;
  }
  return $self->{'query_remove'};
}

# Method:  query_save
# Purpose: set and get query string for saves
# Params:  0: query string (optional)
# Returns: query string
sub query_save {
  my $self = shift;
  my $query_save = shift;

  if ($query_save) {
    $self->{'query_save'} = $query_save;
  }
  return $self->{'query_save'};
}

# Method:  row
# Purpose: Set and get row params
# Params:  0: hash or hashref of parameters
# Returns: row params
sub row {
  my $self = shift;
  my $row = ref $_[0] eq ref {} ? shift : {@_};

  foreach my $param (keys %{$row}) {
    if (exists ROW_PARAMS()->{$param}) {
      my $method = ROW_PARAMS()->{$param};
      $self->$method($row->{$param});
    }
  }
  return $self->{'row'};
}

# Method:  row_buttons
# Purpose: set and get row buttons
# Params:  0: arrayref of buttons
# Returns: buttons if defined
sub row_buttons {
  my $self = shift;
  my $row_buttons = shift;

  if ($row_buttons) {
    $self->{'row'}->{'buttons'} = $row_buttons;
  }
  return $self->{'row'}->{'buttons'};
}

# Method:  row_class
# Purpose: set and get row class format
# Params:  0: IBEX::Table::Format object or hashref of IBEX::Table::Format params hashref
# Returns: IBEX::Table::Format object if defined
sub row_class {
  my $self = shift;
  my $row_class = shift;

  if ($row_class) {
    if (!UNIVERSAL::isa($row_class, 'IBEX::Table::Format')) {
      $row_class = IBEX::Table::Format->new($row_class);
    }
    $self->{'row'}->{'class'} = $row_class;
  }
  return $self->{'row'}->{'class'};
}

# Method:  row_editable
# Purpose: set and get row editable param
# Params:  0: IBEX::Table::Format object or hashref of IBEX::Table::Format params hashref
# Returns: IBEX::Table::Format object if defined
sub row_editable {
  my $self = shift;
  my $row_editable = shift;

  if ($row_editable) {
    if (!UNIVERSAL::isa($row_editable, 'IBEX::Table::Format')) {
      $row_editable = IBEX::Table::Format->new($row_editable);
    }
    $self->{'row'}->{'editable'} = $row_editable;
  }
  return $self->{'row'}->{'editable'};
}

# Method:  row_indicator
# Purpose: set and get indicator format
# Params:  0: IBEX::Table::Format object or hashref for the format object
# Returns: IBEX::Table::Format object (or undef if not set)
sub row_indicator {
  my $self = shift;
  my $indicator = shift;

  if ($indicator) {
    if (!UNIVERSAL::isa($indicator, 'IBEX::Table::Format')) {
      $indicator = IBEX::Table::Format->new($indicator);
    }
    $self->{'row'}->{'indicator'} = $indicator;
  }
  return $self->{'row'}->{'indicator'};
}

# Method:  save_label
# Purpose: set and get the label for the submit ("save") button
# Params:  0 (optional): submit button label
# Returns: submit button label
sub save_label {
  my $self = shift;
  my $save_button_label = shift;

  if ($save_button_label) {
    $self->{'save_label'} = $save_button_label;
  }
  return $self->{'save_label'};
}

# Method:  sort_order
# Purpose: get the current sort order for a field name
# Params:  0: field name (not object)
# Returns: sort order, 0 if none
sub sort_order {
  my $self = shift;
  my $field_name = shift;

  my $order = 0;
  my $rank = $self->sort_rank($field_name);
  if ($rank > NOT_SORTED()) {
    ($order) = values %{$self->sorts()->[$rank]};
  }
  return $order;
}

# Method:  sort_rank
# Purpose: get the current sort rank for a field name
# Params:  0: field name (not object)
# Returns: sort rank, NOT_SORTED (-1) if none
sub sort_rank {
  my $self = shift;
  my $field_name = shift;

  my $rank = NOT_SORTED();
  if (!$self->group_switch() && (my $sorts = $self->sorts())) {
    for my $i (0 .. $#{$sorts}) {
      my ($name) = keys %{$sorts->[$i]};
      if ($name eq $field_name) {
        $rank = $i;
        last;
      }
    }
  }
  return $rank;
}

# Method:  sorts
# Purpose: set and get sorts for table
# Params:  0: array or array ref of
#              hashrefs with a single key value pair
#                {IBEX::Table::Field => order} where order can be SORT_ASC or SORT_DESC 
# Returns: sorts array ref
sub sorts {
  my $self = shift;
  my $sorts = ref $_[0] eq ref [] ? shift : \@_;

  if (@{$sorts}) {
    $self->{'sorts'} = [];
    my $found = {};
    foreach my $sort (@{$sorts}) {
      my ($name) = keys %{$sort};
      next if $found->{$name}++;
      push @{$self->{'sorts'}}, $sort;
    }
  }

  return $self->{'sorts'} || [];
}

# Method:  table_id
# Purpose: set and get the html table ID to use
# Params:  0: table ID (optional)
# Returns: table ID
sub table_id {
  my $self = shift;
  my $table_id = shift;

  if ($table_id) {
    $self->{'table_id'} = $table_id;
  }
  return $self->{'table_id'};
}

# Method:  table_title
# Purpose: set and get the html table title to display
# Params:  0: table title (optional)
# Returns: table title
sub table_title {
  my $self = shift;
  my $table_title = shift;

  if ($table_title) {
    $self->{'table_title'} = $table_title;
  }
  return $self->{'table_title'};
}

# Method:  url
# Purpose: set and get the program to submit updates
# Params:  0: program name (optional)
# Returns: program name
sub url {
  my $self = shift;
  my $url = shift;

  if ($url) {
    $self->{'url'} = $url;
  }
  return $self->{'url'};
}

# Method:  url_add
# Purpose: set and get the program to submit adds
# Params:  0: program name (optional)
# Returns: program name
sub url_add {
  my $self = shift;
  my $url = shift;

  if ($url) {
    $self->{'url_add'} = $url;
  }
  return $self->{'url_add'};
}

# Method:  url_refresh
# Purpose: set and get the program to submit refreshes
# Params:  0: program name (optional)
# Returns: program name
sub url_refresh {
  my $self = shift;
  my $url = shift;

  if ($url) {
    $self->{'url_refresh'} = $url;
  }
  return $self->{'url_refresh'};
}

# Method:  url_remove
# Purpose: set and get the program to submit removals
# Params:  0: program name (optional)
# Returns: program name
sub url_remove {
  my $self = shift;
  my $url = shift;

  if ($url) {
    $self->{'url_remove'} = $url;
  }
  return $self->{'url_remove'};
}

# Method:  url_save
# Purpose: set and get the program to submit saves
# Params:  0: program name (optional)
# Returns: program name
sub url_save {
  my $self = shift;
  my $url = shift;

  if ($url) {
    $self->{'url_save'} = $url;
  }
  return $self->{'url_save'};
}

1;
