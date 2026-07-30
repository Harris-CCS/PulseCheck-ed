package IBEX::ChartSection::Order::Details;
use strict;

use IBEX::EMR;
use IBEX::Time;
use IBEX::MakeTableMarkup;

use parent 'IBEX::ChartSection::Order';


# Method: new
# Purpose: Create a new Order Details Object
# Params: chart_lines  - Hash of EMR Chart lines
#         options      - Order details options
#         user         - id of currently logged in user
#         order_users  - Hash of user details for each user in order
# Returns: New Order Details object
sub new {
    my ($class, $args) = @_;
    
    my $self = {};

    $self->{'chart_lines'} = $args->{'chart_lines'};
    $self->{'options'} = $args->{'options'};
    $self->{'user'} = $args->{'logged_in_user'};
    $self->{'order_users'} = $args->{'order_users'};



    bless $self, $class;

    $self->_init();
    return $self;
}


# Method: init
# Purpose: run init logic
# Params: None
# Returns: Nothing
sub _init {
    my $self = shift;

    $self->{'order_details_table'} = IBEX::MakeTableMarkup->new();

}

# Method: set_order
# Purpose: set the object's order reference
# Params: 0  - order object
# Returns: Nothing
sub set_order {
    my $self = shift;
    my $order = shift;

    $self->{'order'} = $order;
}

# Method: get_options
# Purpose: get the order options
# Params: None
# Returns: options
sub get_options {
    my $self = shift;
    return $self->{'options'};
}

# Method: _get_order_details_table
# Purpose: Return the order details render object
# Params: None
# Returns: Handle to the order details table render object
sub _get_order_details_table {
    my $self = shift;

    return $self->{'order_details_table'};
}

# Method: get_count
# Purpose: return the number of rows in the table
# Params: None
# Returns: return the number of rows in the table
sub get_count {
    my $self = shift;

    return $self->_get_order_details_table()->get_count();
}


# Method: render
# Purpose: render the order details table
# Params: None
# Returns: Nothing
sub render {
    my $self = shift;

    my $render_info = $self->_setup_render();

    my $order = $self->get_order();
    my $users = $self->{'order_users'};
    my $options = $self->get_options();
    my $order_details_table = $self->{'order_details_table'};
    
    $self->_add_order_overview_row($render_info);


    if ( $self->_order_has_ordered_for_user() ) {
        $self->_add_ordered_for_user_row($render_info);
    }


    $self->_add_ordered_by_user_row($render_info);


    if ( $self->_order_has_cancel_reason() ) {
        $self->_add_cancel_reason_row($render_info);
    }


    if ( $self->_order_has_quantity() ) {
        $self->_add_order_quantity_row();  
    }

    if ( $self->_order_should_display_comment() ) {
       $self->_add_order_comment_row();
    }

    if ( $self->_order_should_display_reason() ) {
        $self->_add_order_reason_row();
    }

    $self->_process_order_queries();

    return;
}

# Method: _add_order_overview_row
# Purpose: Add the order overview row
# Params: 0   - Render info from setup
# Returns: Nothing
sub _add_order_overview_row {
    my $self = shift;
    my $render_info = shift;

    my $order_details_table = $self->{'order_details_table'};


    $order_details_table->add_row(
                 [
                   { value => $self->get_order()->{'name'}, bold => 1 },
                   { value => $render_info->{'order_details_status'} },
                   { value => $render_info->{'order_details_time'} },
                   { value => $render_info->{'ordered_by_user'} },
                 ]
    );
    return;

}


# Method: _add_ordered_by_user_row
# Purpose: add ordered by user row to table
# Params: 0   - Render info object from setup
# Returns: Nothing
sub _add_ordered_by_user_row {
    my $self = shift;
    my $render_info = shift;

    my $order = $self->get_order();

    $self->_get_order_details_table()->add_row(
      [
        {
          value => "Entered by: $render_info->{'ordered_by_user'} - " . IBEX::Time::date2str( $order->{'trxdate'} ),
          col_span       => 4,
          keep_row_color => 1,
          query          => 1
        }
      ]
    );

    return;
}

# Method: _process_order_queries
# Purpose: Do the render logic for displaying order queries
# Params: None
# Returns: Nothing
sub _process_order_queries {
    my $self = shift;

    my @sorted_order_details = $self->_sort_order_details_by_sequence_and_description();

    foreach my $query (@sorted_order_details) {
        if ($self->_is_query_comment_or_reason($query)) {
            next;
        } 

        if (!$self->_should_show_query($query)) {
            next;
        }

        if ($self->_show_deletes()) {
            $self->_show_delete_rows($query);
        }
        else {
            $self->_show_active_rows($query);
        }

    }

    return;
}

# Method: _show_active_rows
# Purpose: Add active order queries to the table
# Params: 0   - Order query object
# Returns: Nothing
sub _show_active_rows {
    my $self = shift;
    my $query = shift;

    if (!$self->_is_query_active($query)) {
        return;
    }


    my $value = "$query->{'description'}: $query->{'display_value'}";


    if ($self->_query_matches_order_time_and_user($query)) {
        my $query_username = $self->get_order_user($query->{'query_usr'})->{'name'};

        $value .= " " . IBEX::Time::date2str( $query->{'query_ts'} )
                . " " . $query_username;
    }

    $self->_get_order_details_table()->add_row(
                [
                  {
                    value => $value,
                    col_span       => 4,
                    keep_row_color => 1,
                    query          => 1
                  }
                ]
    );

    return;
}


# Method: _is_query_active
# Purpose: Determine if the order query is active or not
# Params: 0   - Query object
# Returns: 1 if active, 0 otherwise
sub _is_query_active {
    my $self = shift;
    my $query = shift;

    if ($query->{'query_status'} == 'A') {
        return 1;
    }
    return 0;
}

# Method: _show_delete_rows
# Purpose: Render the deleted order queries rows
# Params: 0   - Query object
# Returns: Nothing
sub _show_delete_rows {
    my $self = shift;
    my $query = shift;

    my $order = $self->get_order();

    if ($self->_query_matches_order_time_and_user($query)) {
        $self->_add_deleted_query_description_row($query);
    } else {
        $self->_add_deleted_query_description_other_user_row($query);
    }
    return;
}

# Method: _query_matches_order_time_and_user
# Purpose: Compare the order user and time to see if they match
# Params: 0   - Order query object
# Returns: 1 if both match, 0 otherwise
sub _query_matches_order_time_and_user {
    my $self = shift;
    my $query = shift;

    my $order = $self->get_order();

    my $matches = 0;

    if ($self->compare_users($order->{'usrorder'}, $query->{'query_usr'})) {
        $matches++;
    }

    my $query_time = substr( $query->{'query_ts'}, 0, 12);

    if (IBEX::Time::compare_timestamps($order->{'trxdate'}, $query_time) ){
        $matches++;
    }

    return $matches == 2;
}


# Method: _add_deleted_query_description_other_user_row
# Purpose: Render the deleted query descriptions other user row
# Params: 0   - Order query object
# Returns: Nothing
sub _add_deleted_query_description_other_user_row {
    my $self = shift;
    my $query = shift;

    my $query_username = $self->get_order_user($query->{'query_usr'})->{'name'};

    my $value = "$query->{'description'}: $query->{'display_value'} "
                    . IBEX::Time::date2str($query->{'query_ts'})
                    . " " . $query_username;

    if (!$self->_is_query_active($query)) {
        $value .= "^^I";
    }

    $self->_get_order_details_table()->add_row(
                [
                  {
                    value => $value,
                    col_span       => 4,
                    keep_row_color => 1,
                    query          => 1
                  }
                ]
    );
    return;
}


# Method: _add_deleted_query_description_row
# Purpose: Render the deleted query description row
# Params: 0   - Order query object
# Returns: Nothing
sub _add_deleted_query_description_row {
    my $self = shift;
    my $query = shift;

    my $value = "$query->{'description'}: $query->{'display_value'}";

    if (!$self->_is_query_active($query)) {
        $value .= "^^I";
    }

    $self->_get_order_details_table()->add_row(
               [
                 {
                   value    => $value,
                   col_span => 4,
                   keep_row_color => 1,
                   query          => 1
                 }
               ]
    );
    return;

}

# Method: _show_deletes
# Purpose: Determine if the options for the query want to show deletes
# Params: None
# Returns: 1 if true, 0 otherwise
sub _show_deletes {
    my $self = shift;
    my $options = $self->get_options();

    if (exists $options->{'show_deletes'} && $options->{'show_deletes'}) {
        return 1;
    }
    return 0;
}

# Method: _should_show_query
# Purpose: Determine if the order query wants to display on chart and has a display value
# Params: 0   - Order query object
# Returns: 1 if true, 0 otherwise
sub _should_show_query {
    my $self = shift;
    my $query = shift;

    if ($query->{'display_on_chart'} eq 'Y' && $query->{'display_value'} =~ /\S/) {
        return 1;
    }
    return 0;
}

# Method: _is_query_comment_or_reason
# Purpose: Determine if the order query is a comment or reason
# Params: 0   - Order query object
# Returns: 1 if either is true, 0 otherwise
sub _is_query_comment_or_reason {
    my $self = shift;
    my $query = shift;

    if ($query->{'mnemonic'} eq 'COMMENT' || $query->{'mnemonic'} eq 'REASON') {
        return 1;
    }
    return 0;
}

# Method: _sort_order_details_by_sequence_and_description
# Purpose: Sort the order details by sequence and description
# Params: None
# Returns: Sorted array of order details
sub _sort_order_details_by_sequence_and_description {
    my $self = shift;
    
    my @order_details = @ {$self->get_order()->{'details'} };

    my @sorted_order_details =  
        sort {
            $a->{'sequence'} <=> $b->{'sequence'} || lc $a->{'description'} cmp lc $b->{'description'}
        } @order_details;

    return @sorted_order_details;
}

# Method: _add_ordered_by_user_row
# Purpose: Render ordered for user row
# Params: 0   - Render info object from setup
# Returns: Nothing
sub _add_ordered_for_user_row {
    my $self = shift;
    my $render_info = shift;

    $self->_get_order_details_table()->add_row(
               [
                 {
                   value          => "Ordered for: $render_info->{'ordered_for_user'}",
                   col_span       => 4,
                   keep_row_color => 1,
                   query          => 1
                 }
               ]
    );
    return;
}

# Method: _add_cancel_reason_row
# Purpose: Render the cancel reason row
# Params: 0   - Render info object from setup
# Returns: Nothing
sub _add_cancel_reason_row {
    my $self = shift;
    my $render_info = shift;

    $self->_get_order_details_table()->add_row(
           [
             {
               value          => "Reason for Cancel: $render_info->{'cancel_reason'}",
               col_span       => 4,
               keep_row_color => 1,
               query          => 1
             }
           ]
    );
    return;
}

# Method: _add_order_quantity_line
# Purpose: Render the order quantity line
# Params: 0   - Render info object from setup
# Returns: Nothing
sub _add_order_quantity_row {
    my $self = shift;

    my $order = $self->get_order();

    $self->_get_order_details_table()->add_row(
             [ { value => "Quantity: $order->{'qty'}", 
                 col_span => 4, 
                 keep_row_color => 1, 
                 query => 1 
                } 
             ] 
    );
    return;
}

# Method: _add_order_comment_row
# Purpose: Render the order comment row
# Params: None
# Returns: Nothing
sub _add_order_comment_row {
    my $self = shift;

    my $order = $self->get_order();
    
    $self->_get_order_details_table()->add_row(
                  [ 
                    { value => "Comment: $order->{'riskred'}", 
                      col_span => 4, 
                      keep_row_color => 1, 
                      query => 1 
                    }
                  ] 
    );
    return;
}

# Method: _add_order_reason_row
# Purpose: Render order reason row
# Params: None
# Returns: Nothing
sub _add_order_reason_row {
    my $self = shift;

    my $order = $self->get_order();

    $self->_get_order_details_table()->add_row(
                 [ 
                    { value => "Reason: $order->{'riskgreen'}", 
                      col_span => 4, 
                      keep_row_color => 1, 
                      query => 1 
                    } 
                 ] 
    );
    return;
}

# Method: _order_has_quantity
# Purpose: Determine if the order has quantity
# Params: None
# Returns: 1 if true, 0 otherwise
sub _order_has_quantity {
    my $self = shift;

    if ($self->get_order()->{'qty'}) {
        return 1;
    }
    return 0;
}


# Method: _add_table_header
# Purpose: Render the table header if there are rows
# Params: None
# Returns: Nothing
sub _add_table_header {
    my $self = shift;
    
    my $order_details_table = $self->{'order_details_table'};

    if ($order_details_table->get_count()) {
            $order_details_table->add_header_row(
              [ 
                { value => 'Order Name' }, 
                { value => 'Status' }, 
                { value => 'Time' }, 
                { value => 'User' }, 
              ] 
            );
    }

    return;
}

# Method: get_output
# Purpose: Get the chart string of the order details table
# Params: None
# Returns: String output of the chart string containing the order details table
sub get_output {
    my $self = shift;

    $self->_add_table_header();

    return $self->_get_order_details_table()->get_chart_string();
}

# Method: order_has_user_in_filter
# Purpose: Determine if the order has at least 1 of the users in the filter
# Params: 0   - hash of filter users
# Returns: 1 if at least 1 user exists in order, 0 otherwise
sub order_has_user_in_filter {
  my ($self, %filter_users) = @_;

  my $order = $self->get_order();

  for my $user_field (qw/usr doctor usrorder usrsend usrdone usrchg/) {
    if ($order->{$user_field} =~ /\S/ && exists $filter_users{$order->{$user_field}}) {
      return 1;
    }
  }

  return 0;
}



1;