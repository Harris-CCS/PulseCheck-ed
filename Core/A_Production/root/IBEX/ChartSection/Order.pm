package IBEX::ChartSection::Order;
use strict;

use IBEX::ChartSection::Section;
use IBEX::EMR;
use IBEX::Time;


use parent 'IBEX::ChartSection::Section';

sub new {
    my ($class, $args) = @_;
    
    my $self = {};

    $self->{'chart_lines'} = $args->{'chart_lines'};
    $self->{'order'} = $args->{'order'};
    $self->{'user'} = $args->{'user'};
    $self->{'order_users'} = $args->{'order_users'};

    $self->{'for_printing'} = defined $args->{'for_printing'} ? $args->{'for_printing'} : 0;


    bless $self, $class;

    return $self;
}


sub get_order {
    my $self = shift;

    return $self->{'order'};
}


sub get_order_users {
    my $self = shift;

    return $self->{'order_users'};
}


sub get_order_user {
    my ($self, $user) = @_;

    return $self->{'order_users'}->{$user};
}

sub user_needs_to_sign_order {
    my $self = shift;
    my $user = shift;

    unless(defined $user) {
        $user = $self->{'user'};
    }

    my $order = $self->get_order();
    
    my $last_signature_time = $self->get_last_signature_time_for_user($user);


    
    if ($self->compare_users($user, $order->{'usrorder'})) {
        if ($last_signature_time < $self->_get_order_time()) {
            return 1;
        }
    }

    if ($self->compare_users($user, $order->{'doctor'})) {
        if ($last_signature_time < $self->_get_order_time()) {
            return 1;
        }
    }

    if ($self->_is_order_cancelled() && $self->compare_users($user, $order->{'usrchg'})) {
        if ($last_signature_time < $order->{'thrudate'}) {
            return 1;
        }
    }

    return 0;

}

sub order_is_unsigned {
    my $self = shift;

    my $order = $self->get_order();
    my $order_users = $self->get_order_users();

    for my $user ( @{$order->{'users'}} ) {
        if ($self->user_needs_to_sign_order($user)) {
            return 1;
        }
    }
    return 0;
}

sub render {
    my ($self) = @_;

    my $render_info = $self->_setup_render();

    my @output;

    push @output, $self->_get_ordered_by_user_line($render_info);

    if ($self->_order_has_ordered_for_user()) {
        push @output, $self->_get_ordered_for_user_line($render_info);
    }


    push @output, $self->_get_order_status_line($render_info);

    if ($self->_order_has_cancel_reason($render_info)) {
        push @output, $self->_get_cancel_reason_line($render_info);
    } 

    if ($self->_order_has_quantity_greater_than_one()) {
        push @output, $self->_get_order_quantity_line();
    }

    if ($self->_order_should_display_comment()) {
        push @output, $self->_get_order_comment_line();
    } 


    if ($self->_order_should_display_reason()) {
        push @output, $self->_get_order_reason_line();
    }

    return @output;
}



sub _order_has_ordered_for_user {
    my $self = shift;

    my $order = $self->get_order();

    if (defined $order->{'doctor'} && $order->{'doctor'} =~ /^\d+$/) {
        return 1;
    }
    return 0;
}

sub _get_ordered_for_user_line {
    my $self = shift;
    my $render_info = shift;

    my $order = $self->get_order();
    my $ordered_for_user_line = "Ordered for: $render_info->{'ordered_for_user'}";

    # If currently logged in user is the ordered by user, display signature info
    return $self->_prepend_signature_status($ordered_for_user_line, $order->{'trxdate'}, $order->{'doctor'});
}

sub _get_order_status_line {
    my $self = shift;
    my $render_info = shift;

    my $status_line = "Status: $render_info->{'status'}";
    my $order = $self->get_order();



    return $self->_prepend_signature_status($status_line, $order->{'thrudate'}, $order->{'usrchg'});
}

sub _get_timestamp_correct_length {
    my $self = shift;
    my $time = shift;
    my $target_time = shift;

    my $time_length = length($time);
    my $target_time_length = length($target_time);

    if ($time_length == $target_time_length) {
        return $time;
    }
    elsif ($time_length < $target_time_length) {
        # Pad the original time to make the length equal to the target time
        my $pad = '0' x ($target_time_length - $time_length);
        return $time . $pad;
    }
    elsif ($time_length > $target_time_length) {
        # Trim the original time to take the length equal to the target time
        return substr $time, 0, -1 * ($time_length - $target_time_length);
    }

}

sub _for_printing {
    my $self = shift;

    if ($self->{'for_printing'} == 1) {
        return 1;
    }
    else {
        return 0;
    }
}

sub _prepend_signature_status {
    my $self = shift;
    my $message_line = shift;
    my $compare_date = shift;
    my $compare_user = shift;

    # Do not add html for printing (will cause the html to show raw)
    if ($self->_for_printing()) {
        return $message_line;
    }

    my $signature_status = "";
    if ($self->compare_users($self->{'user'}, $compare_user)) {
        # User logged in the current user for this order user
        my $last_signature_time = $self->get_last_signature_time_for_user($compare_user);

        # Ensure the times are the same length because compare_date does not always have seconds
        $compare_date = $self->_get_timestamp_correct_length($compare_date, $last_signature_time);

        if ($last_signature_time < $compare_date) {
            # User needs to sign this order
            $signature_status = $self->get_signature_bar_html();
        }
        else {
            # User has signed this order already
            $signature_status = $self->get_signed_bar_html();
        }
    }

    return $signature_status . $message_line;
}

sub _get_ordered_by_user_line {
    my $self = shift;
    my $render_info = shift;

    my $order = $self->get_order();
    my $ordered_by_user_line = "Ordered by: $render_info->{'ordered_by_user'}";

    return $self->_prepend_signature_status($ordered_by_user_line, $self->_get_order_time(), $order->{'usrorder'});
}

sub _get_order_time {
    my $self = shift;

    my $order = $self->get_order();

    my @lines = $self->filter_lines_by_losecs($order->{'losecs'});

    if (scalar @lines){
        return $lines[0]->{'sys_time'};
    } 
    else {
        return 0;
    }
}

sub _get_cancel_reason_line {
    my $self = shift;
    my $order = $self->get_order();

    my $cancel_reason = $order->{'cancelreason'};

    return "Reason for Cancel: $cancel_reason";
}



sub _order_has_cancel_reason {
    my $self = shift;
    my $render_info = shift;


    if (exists $render_info->{'cancel_reason'} && $render_info->{'cancel_reason'} =~ /\S+/) {
        return 1;
    }
    return 0;
}

sub _order_has_quantity_greater_than_one {
    my $self = shift;
    my $order = $self->get_order();

    if (defined $order->{'qty'} && $order->{'qty'} > 1) {
        return 1;
    }
    return 0;
}

sub _get_order_quantity_line {
    my $self = shift;

    my $quantity = $self->get_order()->{'qty'};

    return "Quantity: $quantity";
}

sub _order_should_display_comment {
    my $self = shift;

    my $order = $self->get_order();
    if ($order->{'riskred'} =~ /\S/ && $order->{'reason_on_chart'} eq 'Y') {
        return 1;
    }
    return 0;
}

sub _get_order_comment_line {
    my $self = shift;

    my $comment = $self->get_order()->{'riskred'};

    return "Comment: $comment";
}


sub _order_should_display_reason {
    my $self = shift;

    my $order = $self->get_order();

    if ($order->{'riskgreen'} =~ /\S/ && $order->{'reason_on_chart'} eq 'Y') {
        return 1;
    }

    return 0;
}

sub _get_order_reason_line {
    my $self = shift;

    my $reason = $self->get_order()->{'riskgreen'};

    return "Reason: $reason";
}




sub _setup_render {
    my ($self) = @_;

    my $render_info = {};

    $render_info->{'status'} = 'Active';
    $render_info->{'order_details_status'} = 'Active';

    $render_info->{'order_details_time'} = IBEX::Time::short_time( $self->get_order()->{'trxdate'} )
                                            . ' '
                                            . IBEX::Time::short_date( $self->get_order()->{'trxdate'});


    my %user_details = $self->_get_order_users_details();
    $render_info->{"ordered_for_user"} = $user_details{'ordered_for_user'};
    $render_info->{"ordered_by_user"} = $user_details{'ordered_by_user'};



    my $order_status = $self->get_order()->{'ord_status'} || '';
    my %render_info_details;

    if ($order_status eq IBEX::EMR::SENT()) {
        %render_info_details = $self->_sent_setup();
    }
    elsif ($order_status eq IBEX::EMR::DONE()) {
        %render_info_details = $self->_done_setup();
    }
    elsif ($self->_is_order_cancelled()) {
        %render_info_details = $self->_cancelled_setup();
    }
    elsif ($self->get_order()->{'cr'} eq 'Y') {
        %render_info_details = $self->_credit_setup();
    }


    # merge the results
    while (my ($key, $value) = each(%render_info_details)) {
        $render_info->{$key} = $value;
    }

    return $render_info;
}

sub _is_order_cancelled {
    my $self = shift;

    my $order_status = $self->get_order()->{'ord_status'} || '';

    if ($order_status eq IBEX::EMR::CANCELED_TYPE_1() || $order_status eq IBEX::EMR::CANCELED_TYPE_2()) {
        return 1;
    }
    return 0;
}

sub _get_order_users_details {
    my $self = shift;

    my %order_users = ();
    my $order = $self->get_order();

    $order_users{'ordered_for_user'} = IBEX::EMR::SYSTEM();
    $order_users{'ordered_by_user'} = IBEX::EMR::SYSTEM();

    my $ordered_for_user = $self->get_order_user($order->{'doctor'});
    my $ordered_by_user = $self->get_order_user($order->{'usrorder'});


    if ($ordered_for_user) {
        $order_users{'ordered_for_user'} = $ordered_for_user->{'name'};
    }

    if ($ordered_by_user) {
        $order_users{'ordered_by_user'} = $ordered_by_user->{'name'};
    }

    return %order_users; 
}

sub _sent_setup {
    my ($self) = @_;

    my %render_info = ();
    my $order = $self->get_order();


    my $sent_username = IBEX::EMR::SYSTEM();
    my $init_send_username = IBEX::EMR::SYSTEM();

    if ($order->{'usrsend'} && $self->get_order_user($order->{'usrsend'}) ) {
        $sent_username = $self->get_order_user( $order->{'usrsend'} )->{'name'};
        $init_send_username = $self->get_order_user( $order->{'usrsend'} )->{'init'};
    }

    $render_info{'user_init'} = $init_send_username;
    $render_info{'username'} = $sent_username;

    $render_info{'status'} = "Sent by: $sent_username - " . IBEX::Time::date2str( $order->{'dtesend'} );
    $render_info{'order_details_status'} = 'Sent';

    return %render_info;
}


sub _done_setup {
    my ($self) = @_;

    my %render_info = ();
    my $order = $self->get_order();

    my $done_username = IBEX::EMR::SYSTEM();
    my $init_done_username = IBEX::EMR::SYSTEM();


    if ($order->{'usrdone'} && $self->get_order_user($order->{'usrdone'})) {
        $done_username = $self->get_order_user($order->{'usrdone'})->{'name'};
        $init_done_username = $self->get_order_user($order->{'usrdone'})->{'name'};
    }


    $render_info{'user_init'} = $init_done_username;
    $render_info{'username'} = $done_username;
    $render_info{'order_details_time'} = IBEX::Time::short_time( $order->{'thrudate'} ) . ' ' . IBEX::Time::short_date( $order->{'thrudate'} );

    $render_info{'status'} = "Done by: $done_username - " . IBEX::Time::date2str( $order->{'thrudate'} );
    $render_info{'order_details_status'} = 'Done';


    return %render_info;
}

sub _cancelled_setup {
    my ($self) = @_;

    my %render_info = ();
    my $order = $self->get_order();

    my $cancelled_username = IBEX::EMR::SYSTEM();
    my $init_cancelled_username = IBEX::EMR::SYSTEM();

    if ($order->{'usrchg'} && $self->get_order_user($order->{'usrchg'})) {
        $cancelled_username = $self->get_order_user($order->{'usrchg'})->{'name'};
        $init_cancelled_username = $self->get_order_user($order->{'usrchg'})->{'init'};
    }

    $render_info{'status'} = "Canceled by: $cancelled_username - " . IBEX::Time::date2str($order->{'datechg'});
    $render_info{'order_details_status'} = 'Canceled';

    $render_info{'order_details_time'} = IBEX::Time::short_time( $order->{'datechg'} ) . ' ' . IBEX::Time::short_date( $order->{'datechg'} );

    $render_info{'cancel_reason'} = IBEX::Escape::chart_escape($order->{'cancelreason'});

    return %render_info;

}

sub _credit_setup {
    my ($self) = @_;

    my %render_info = ();
    
    $render_info{'status'} = 'Credit';
    $render_info{'order_details_status'} = 'Credit';

    return %render_info;
}



1;