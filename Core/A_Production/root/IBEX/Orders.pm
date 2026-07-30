use strict;

# Package: IBEX::Orders
#
# Purpose: All things orders
#
# Methods: new
#          get_comment
#          get_error
#          get_losecs
#          get_ordering_doctor
#          get_order_queries
#          get_order_query
#          get_orders
#          get_param_value
#          get_pat
#          get_print_rows
#          get_reason
#          get_service_info
#          get_site_settings
#          get_user_settings
#          is_inbound
#          load_service_info
#          parse_params
#          place_orders
#          queue_messages
#          set_inbound
#          set_order_date
#          set_order_number
#          set_source
#          set_pat
#          set_task_indicator
#          _get_custom_depts
#          _init_settings
#          _insert_order
#          _interface_error
#          _is_valid_hospid
#          _set_site_settings
#          _set_user_settings
#          _sql_insert
#          _update_select_all
#
# Tests: IBEX_Orders.t

package IBEX::Orders;

use IBEX::Queries;
use IBEX::Time;
use IBEX::Transaction;
use IBEX::Utils;
use IBEX::EMR;
use IBEX::EMR::Line;


require 'lib12.ibx';

use constant {
  INTERFACE_ERROR_FORMAT => "error:%s\n",

  INVALID_HOSPID => 'Ordering physician does not have a hospital doctor number',
  ORD_DOC_REQ    => 'Ordering physician is required',

  INBOUND  => 'I',
  OUTBOUND => 'O',

  SUPPLY => 'S',

  SERVICE_PREFIX => 'S',

  ACTIVE_QUERY_FLAG   => 'A',
  INACTIVE_QUERY_FLAG => 'I',

  ## Sources
  INTERFACE => 'I',
  MOBILE => 'M',
  WEB => 'W',
};


## Method: new
##
## Purpose: Create a new IBEX::Orders object
##
## Parameters: 0 - an IBEX::DB handle
##             1 - the site the order is placed for
##             2 - the user placing the order
##             3 - the patient's ibex number
##             4 - a flag indicating the order is inbound
##
## Returns: a new IBEX::Orders object or, if the parameters
##            are incorrect, undef
sub new {
  my $class = shift;
  my ($idb, $user, $inbound) = @_;

  return unless ref($idb) eq 'IBEX::DB';
  my $self;
  $self = { idb  => $idb,
            user => $user,
  };

  bless $self, $class;
  $self->set_inbound()    if $inbound;
  $self->_init_settings() if $user;

  return $self;
}

## Method: get_comment
##
## Purpose: gets the comment for the order
##
## Parameters: None
##
## Returns: the order's comment
sub get_comment {
  my $self = shift;
  return $self->{'comment'};
}

## Method: get_error
##
## Purpose: get the object's error
##
## Parameters: None
##
## Returns: the last error the object had
sub get_error {
  my $self = shift;
  return $self->{'error'};
}

## Method: get_losecs
##
## Purpose: get the last losecs value inserted
##
## Parameters: None
##
## Returns: the losecs value of the last order inserted
sub get_losecs {
  my $self = shift;
  return wantarray ? @{ $self->{'losecs'} } : $self->{'losecs'}->[-1];
}

## Method: get_ordering_doctor
##
## Purpose: get the drs.num of the ordering physician
##
## Parameters: None
##
## Returns: the drs.num of the ordering physician
sub get_ordering_doctor {
  my $self = shift;

  return $self->{'ord_doctor'};
}

## Method: get_order_queries
##
## Purpose: get the ord_queries of the order
##
## Parameters: None
##
## Returns: the hash of arrays, containing queries object reference.
sub get_order_queries {
  my $self = shift;

  my $ord_query_sql = "SELECT query_num, mnemonic, description, req, value, display_value,
                              sequence, query_ts as timestamp, usr, losecs, status
                       FROM ord_queries
                       WHERE ibex=? AND site=?";
  my %hoa;
  while (my $qdat = $self->{'idb'}->select_rows($ord_query_sql, $self->{'pat'}->{'ibex'}, $self->{'pat'}->{'site'})) {
    #create a hash of arrays, using losecs as key
    # { losecs1 => [\$query_object1, \$query_object2, ...],
    #   losecs2 => [\$query_object3, \$query_object4, ...], ... }
    my $ord_query = IBEX::Queries->new($qdat);
    push @{ $hoa{ $qdat->{ 'losecs' } } }, $ord_query;
  }

  $self->{'ord_queries'} = \%hoa;
  return $self->{'ord_queries'};
}

## Method: get_order_query
##
## Purpose: get the ord_query of the order assocaiting to the given losecs
##
## Parameters: The losecs of order query
##
## Returns: An array of query objects.
sub get_order_query {
  my $self = shift;
  my $losecs = shift;

  return $self->{'ord_queries'}->{$losecs};
}

## Method: get_orders
##
## Purpose: get all the base order info
##          this is currently used by the InSight ED Rules Processor
##
## Parameters: None
##
## Returns: A hash of order information for all active orders.
sub get_orders {
  my $self = shift;

  my %orders;
  my $orders_sql = "SELECT * FROM ord_info WHERE ibex=? AND site=? AND status NOT IN (?,?)";
  while (my $odat = $self->{'idb'}->select_rows($orders_sql,
         $self->{'pat'}->{'ibex'}, $self->{'pat'}->{'site'},
         IBEX::OE::CANCELED_ORDER_1(), IBEX::OE::CANCELED_ORDER_2()
  )) {
    $orders{ $odat->{'losecs'} } = $odat;
  }

  return \%orders;
}

## Method: get_param_value
##
## Purpose: gets the value of a parameter sent to parse_params
##
## Parameters: 0 - the name of the parameter whose value should be used
##
## Returns: the parameter's value
sub get_param_value {
  my $self = shift;
  my $name = shift;

  return $self->{'params'}{$name};
}

## Method: get_pat
##
## Purpose: get the patient information
##
## Parameters: None
##
## Returns: a hash reference with the patient information
sub get_pat {
  my $self = shift;
  return $self->{'pat'};
}

## Method: get_print_rows
##
## Purpose: get the list of rows which should appear on the printout
##
## Parameters: None
##
## Returns: an array reference with the name, code, quantity, and comment for the orders
sub get_print_rows {
  my $self = shift;

  return exists $self->{'print_rows'} ? $self->{'print_rows'} : [];
}

## Method: get_reason
##
## Purpose: gets the reason the order was placed
##
## Parameters: None
##
## Returns: the order's reason
sub get_reason {
  my $self = shift;

  return $self->{'reason'};
}

## Method: get_service_info
##
## Purpose: get the hash reference of the services needed for the orders
##
## Parameters: None
##
## Returns: the object's hash reference of service information
sub get_service_info {
  my $self = shift;

  return $self->{'service_info'};
}

## Method: get_site_settings
##
## Purpose: get the org settings for the current site, or a specific org value for the site
##
## Parameters: 0 (optional) - a specific org column
##
## Returns: If a column is passed, the org value for that column, otherwise
##            a hash reference of the org settings needed for placing orders
sub get_site_settings {
  my $self    = shift;
  my $sitecol = shift;

  return
    $sitecol =~ /\S/ ? $self->{'site_settings'}->{$sitecol} :
                       $self->{'site_settings'};
}

## Method: get_user_settings
##
## Purpose: get the drs values for the current user
##
## Parameters: 0 (optional) - a specific drs column
##
## Returns: If a column is passed, the drs value for that column, otherwise
##            a hash reference of the drs values needed for placing orders
sub get_user_settings {
  my $self   = shift;
  my $drscol = shift;

  return
    $drscol =~ /\S/ ? $self->{'user_settings'}->{$drscol} :
                      $self->{'user_settings'};
}

## Method: is_inbound
##
## Purpose: determine if the order being placed is inbound or not
##
## Parameters: None
##
## Returns: a boolean indicating whether the order is inbound or not
sub is_inbound {
  my $self = shift;

  return exists $self->{'inbound'};
}

## Method: load_service_info
##
## Purpose: set the required information for the services being ordered, keyed off service code
##
## Parameters: None
##
## Returns: None
sub load_service_info {
  my $self = shift;

  my (%service_info, @service_codes);
  foreach my $service_code (keys %{ $self->{'orders'} }) {
    foreach my $field (keys %{ $self->{'orders'}{$service_code} }) {
      my $source = $self->{'orders'}{$service_code}{$field}{'source'};
      unless ($source) {
        $source = (keys %{ $self->{'orders'}{$service_code}{$field} })[0];
      }
      $self->{'orders'}{$service_code}{$field} = $self->{'orders'}{$service_code}{$field}{$source};
    }
    unless ($self->{'orders'}{$service_code}{'quantity'}) {
      if ($self->{'orders'}{$service_code}{'leftright'}) {
        $self->{'orders'}{$service_code}{'quantity'} = 1;
      } else {
        delete $self->{'orders'}{$service_code};
        next;
      }
    }

    push @service_codes, $service_code;
  }

  my $service_codes = join ',', map { "'$_'" } @service_codes;

  if ($service_codes =~ /\S/) {

    # retrieve service information
    my $sql = "SELECT code,name,amt,svctype,face,apc,prompt,promptreq,lrreq,specimens,chgcode,hcpcs,task,department,lvlpts,lvlmin,timeout,repeat,maxqty,cpt
               FROM svc WHERE code in ($service_codes) AND site = $self->{'site_settings'}{'svccs'}";

    while (my $res = $self->{'idb'}->select_rows($sql)) {
      $service_info{ $res->{'code'} } = $res;
    }
  }

  $service_info{'CUSTOM'} = { name       => 'custom',
                              amt        => '0',
                              svctype    => '0',
                              face       => 'Q',
                              apc        => '0',
                              prompt     => '',
                              promptreq  => '',
                              lrreq      => '',
                              specimens  => '',
                              chgcode    => '',
                              hcpcs      => '',
                              task       => 'Z',
                              department => 'NUR',
                              lvlpts     => '0',
                              lvlmin     => '0',
                              timeout    => '0',
                              repeat     => '',
  };
  $self->{'service_info'} = \%service_info;

  return;
}

## Method: parse_params
##
## Purpose: Parse the html parameters passed in
##
## Parameters: 0 - the html-encoded parameters
##
## Returns: None
##
## Note: it is possible this routine will be depricated to
##        have the calling programs parse or set values
##        based off the parameters
sub parse_params {
  my $self  = shift;
  my $input = shift;

  foreach (IBEX::Utils::parse_params($input)) {
    my $name  = $_->{'name'};
    my $value = $_->{'val'};

    $self->{'params'}{$name} = $value;
    if ($name eq 'selall') {
      $self->_update_select_all($value);
      next;
    } elsif ($name eq 'p') {
      $self->{'ibex'} = $value if $value =~ /^\d{14}$/;
      next;
    } elsif ($name eq 'flag') {
      $self->set_inbound() if $value eq INBOUND;
      next;
    } elsif ($name eq 'updatestat') {
      $self->{'ioestatus'} = $value;
      next;
    } elsif ($name eq 'drs' || $name eq 'drsoo' || $name eq 'd' || $name eq 'd1') {
      ##make sure we use the first doctor we get, checking for d or d1 from old interfaces
      if ($value != 0 && !exists $self->{'ord_doctor'}) {
        $self->{'ord_doctor'} = $value;
        my $invalid_hospid = $self->_is_valid_hospid();
        if ($invalid_hospid =~ /\S/) {
          $self->{'error'} = $invalid_hospid;
          return;
        }
      }
      next;
    } elsif (index($name, '|') > -1) {
      my (undef, $service_code, $field, $source, $optval) =
        split /\|/, $name;    ##TODO: change all of order entry so the services don't start with S| or S
      my $field_key =
        $field . ($optval =~ /\S/ && $source ne 'other' ? '|' . $optval : '');
      $self->{'orders'}{$service_code}{$field_key}{$source} = $value;
      next;
    } elsif (index($name, ':') > -1) {
      my ($value_type, $field, $optval, $optval1) = split /:/, $name;
      if ($value_type eq 'global') {
        if ($optval =~ /\S/) {
          $optval = $optval1
            if $optval eq 'other';    ##This is for the drop-down or other query types
          $self->{'global_defaults'}{ $field . '|' . $optval } = $value;
        } else {
          $self->{'global_defaults'}{$field} = $value;
        }
        if ($field eq 'REASON') {
          $self->{'reason'} = $value;
        }
      }
    }

    if ($value =~ /\S/) {
      ## Generic orders start with S, which is not part of the service code
      ## All of the orders also come from checkboxes
      my ($service_letter, $service_code) = split //, $name, 2;
      if ($service_letter eq SERVICE_PREFIX && (!$self->{'has_core_oe'} || index($ENV{HTTP_REFERER}, 'hand') > -1)) {
        $self->{'orders'}->{$service_code}->{'quantity'}->{'checkbox'} = $value;
      }
    }
  }
  unless (exists $self->{'ord_doctor'}) {
    $self->{'error'} = ORD_DOC_REQ;
    return;
  }
  return 1;
}

## Method: place_orders
##
## Purpose: place the object's orders
##
## Parameters: None
##
## Returns: 1 if the orders were successfully placed, undef otherwise
sub place_orders {
  my $self = shift;

  my $customdepts = _get_custom_depts($self->{'idb'}, $self->{'site_settings'}{'svccs'});

  $self->load_service_info() unless exists $self->{'service_info'};

  my ($order_defaults, $ord_defaults);
  if ($self->{'has_core_oe'}) {
    my %non_supplies;
    foreach my $service (keys %{ $self->{'orders'} }) {
      $non_supplies{$service} = 1
        if $self->{'service_info'}{$service}{'face'} ne SUPPLY;
    }
    $ord_defaults = IBEX::OE::load_query_defaults($self->{'site_settings'}{'svccs'}, $self->{'idb'}, \%non_supplies);

    my @mnemoniclist;
    foreach my $svc (keys %{$ord_defaults}) {
      push @mnemoniclist, keys %{ $ord_defaults->{$svc} };
    }

    $order_defaults = IBEX::OE::load_query_info($self->{'site_settings'}{'svccs'}, $self->{'idb'}, \@mnemoniclist);
  }
  my $timestamp = IBEX::Time::timestamp();
  my $trxdate =
    $self->is_inbound() ? $self->{'dteorder'} :
                          substr($timestamp, 0, 12);

  my $GOTORDCODES = substr($self->{'site_settings'}{'orderentry'}, 2, 1) eq 'Y';
  my $order_codes =
    $GOTORDCODES ? IBEX::OE::Codeset->new($self->{'site_settings'}{'svccs'}) :
                   IBEX::OE::load_order_codes($self->{'site_settings'}{'root'}, $self->{'site_settings'}{'svccs'});

  my (%order_indicators, @failed_inserts);
SERVICE: foreach my $service_code (keys %{ $self->{'orders'} }) {
    my (%alpha_pages, %order, %custom_fields);
    my $field_count = 0;
    foreach my $field (keys %{ $ord_defaults->{$service_code} }) {
      next
        unless $ord_defaults->{$service_code}{$field}{'required'} &&
          $order_defaults->{$field}->{'status'} eq 'A';

      my (@timefields, $timelength);
      my $query_type = $order_defaults->{$field}{'type'};

      if ($query_type eq 'time') {
        @timefields = ('yy', 'mm', 'dd', 'hh', 'min');
        $timelength = 12;
      } elsif ($query_type eq 'timeonly') {
        @timefields = ('hour', 'minute');
        $timelength = 4;
      } elsif ($query_type eq 'dateonly') {
        @timefields = ('yy', 'mm', 'dd');
        $timelength = 8;
      }

      if (@timefields) {
        $self->{'global_defaults'}{$field} = ''
          if exists $self->{'global_defaults'}{$field};
        $self->{'orders'}{$service_code}{$field} = ''
          if exists $self->{'orders'}{$service_code}{$field};

        foreach (@timefields) {
          if ($self->{'global_defaults'}{ $field . '|' . $_ } =~ /\S/) {
            $self->{'global_defaults'}{$field} .= $self->{'global_defaults'}{ $field . '|' . $_ };
          } elsif ($self->{'orders'}{$service_code}{ $field . '|' . $_ } =~ /\S/) {
            $self->{'orders'}{$service_code}{$field} .= $self->{'orders'}{$service_code}{ $field . '|' . $_ };
          }
        }

        if (length($self->{'orders'}{$service_code}{$field}) != $timelength &&
            exists($self->{'orders'}{$service_code}{$field})) {
          $self->{'orders'}{$service_code}{$field} = '';
        }
        if (length($self->{'global_defaults'}{$field}) != $timelength &&
            exists($self->{'global_defaults'}{$field})) {
          $self->{'global_defaults'}{$field} = '';
        }
      }

      my $drop_down_or_other_field = $self->{'global_defaults'}{ $field . '|radio' };

      if ($ord_defaults->{$service_code}{$field}{'required'} eq 'Y' &&
          $order_defaults->{$field}{'orderspage'} eq 'Y' &&
          !$self->is_inbound() &&
          $query_type ne 'instruction' &&
          $query_type ne 'label' &&
          $query_type ne 'hidden' &&
          $query_type ne 'email' &&
          !($self->{'orders'}{$service_code}{$field} =~ /\S/ || $self->{'orders'}{$service_code}{ $field . '|other' } =~ /\S/ || $self->{'global_defaults'}{$field} =~ /\S/ ||
            ($drop_down_or_other_field =~ /\S/ &&
             $self->{'global_defaults'}{ $field . '|' . $drop_down_or_other_field } =~ /\S/) ||
            !$self->{'has_core_oe'}
          )
        ) {
        $self->{'error'} = "$order_defaults->{$field}{'name'} required for $self->{'service_info'}{$service_code}{'name'} $self->{'orders'}{$service_code}{$field.'|radio'}";
        return;
      }

      my %query = (
        'site'             => $self->{'site'},
        'ibex'             => $self->{'ibex'},
        'status'           => ACTIVE_QUERY_FLAG(),
        'mnemonic'         => $field,
        'description'      => $order_defaults->{$field}->{'name'},
        'value'            => '',
        'display_value'    => '',
        'req'              => $ord_defaults->{$service_code}->{$field}->{'required'},
        'usr'              => $self->{'user'},
        'query_ts'         => $timestamp,
        'sequence'         => $order_defaults->{$field}->{'priority'},
        'display_on_chart' => $ord_defaults->{$service_code}->{$field}->{'default_display_on_chart'},
        'query_num'        => ++$field_count,
      );

      if (exists($self->{'orders'}{$service_code}{$field})) {
        $query{'value'} = $self->{'orders'}{$service_code}{$field};
      } elsif ($self->{'global_defaults'}{$field} =~ /\S/) {
        $query{'value'} = $self->{'global_defaults'}{$field};
      } else {
        my $default_value = $ord_defaults->{$service_code}{$field}{'default_value'};
        if ($order_defaults->{$field}{'gender_defaults'} eq 'Y') {
          if ($self->{'pat'}{'gender'} eq 'M' &&
              length($ord_defaults->{$service_code}{$field}{'default_value_male'})) {
            $default_value = $ord_defaults->{$service_code}{$field}{'default_value_male'};
          } elsif ($self->{'pat'}{'gender'} eq 'F' &&
                   length($ord_defaults->{$service_code}{$field}{'default_value_female'})) {
            $default_value = $ord_defaults->{$service_code}{$field}{'default_value_female'};
          }
        }

        if ($default_value =~ /<complaint>/) {
          $default_value = $self->{'pat'}{'complaint'};
        } elsif (index($default_value, ':') > -1) {
          $default_value = (split /:/, $default_value)[0];
        }
        $query{'value'} = $default_value;
      }

      if ($query{'value'} =~ /\S/) {
        # Set display value. Some query types need special processing to in order
        # to determine the display value
        $query{'display_value'} = $query{'value'};

        if ($query_type eq 'time') {
          $query{'display_value'} = IBEX::Time::short_date_time($query{'value'});
        } elsif ($query_type eq 'timeonly') {
          # Need to include year, month, and day in short_time call, but since
          # all days have the same hours and minutes this should not be a problem
          $query{'display_value'} = IBEX::Time::short_time(substr($timestamp, 0, 8) . $query{'value'});
        } elsif ($query_type eq 'dateonly') {
          $query{'display_value'} = IBEX::Time::short_date($query{'value'});
        }
      }

      if ($query_type eq 'other') {
        if ($self->{'global_defaults'}{ $field . '|radio' } =~ /\S/) {
          my $opt = $self->{'global_defaults'}{ $field . '|radio' };
          $query{'value'} = $self->{'global_defaults'}{ $field . '|' . $opt };
        } elsif ($self->{'orders'}{$service_code}{ $field . '|radio' }) {
          my $opt = $self->{'orders'}{$service_code}{ $field . '|radio' };
          $self->{'orders'}{$service_code}{$field} = $self->{'orders'}{$service_code}{ $field . '|' . $opt };
        }
      } elsif ($query_type eq 'code') {
        my $gettype = $order_defaults->{$field}{'type_options'};
        if ($GOTORDCODES) {
          my $codes = $order_codes->get_values($gettype);
          $custom_fields{$field} = $codes->{ $query{'value'} }{'name'};
        } else {
          $custom_fields{$field} = $order_codes->{$gettype}{ $query{'value'} }{'name'};
        }
        $query{'display_value'} = $custom_fields{$field};
      } elsif ($query_type eq 'email') {
        $alpha_pages{ $self->{'service_info'}{$service_code}{'name'} . '|' . $query{'value'} } = 1;
      } elsif ($query_type eq 'instruction') {
        $query{'value'} = substr($query{'value'}, 0, 75);
      }

      unless ($custom_fields{$field} =~ /\S/) {
        $custom_fields{$field} = $query{'value'};
      }

      push(@{$order{'queries'}}, \%query);
    }

    if ($self->is_inbound()) {
      undef %order;
      undef %custom_fields;
    }
    $order{'dteorder'} = $trxdate;
    $order{'comment'}  = $self->{'orders'}{$service_code}{'COMMENT'} || $custom_fields{'COMMENT'};
    $order{'reason'} = $self->{'reason'} || $custom_fields{'REASON'};
    $order{'site'}     = $self->{'site'};
    $order{'ibex'}     = $self->{'ibex'};
    $order{'face'}     = $self->{'service_info'}{$service_code}{'face'};
    $order{'status'}   = '10';
    $order{'flag'}     = $self->is_inbound() ? INBOUND : OUTBOUND;
    $order{'alienkey'} = $service_code;
    $order{'name'}     = $self->{'service_info'}{$service_code}{'name'};

    if ($self->{'service_info'}{$service_code}{'face'} eq 'Q' &&
        $self->{'orders'}{$service_code}{'name'}) {
      $order{'name'} = $self->{'orders'}{$service_code}{'name'};
    }
    $order{'doctor'}     = $self->{'ord_doctor'};
    $order{'hospid'}     = $self->{'ord_hospid'};
    $order{'unit'}       = $self->{'order_number'};
    $order{'data_source'} = $self->{'source'};
    $order{'usrorder'}   = $self->{'user'};
    $order{'prompt'}     = $self->{'service_info'}{$service_code}{'prompt'};
    $order{'promptreq'}  = $self->{'service_info'}{$service_code}{'promptreq'};
    $order{'department'} = $self->{'service_info'}{$service_code}{'department'};
    $order{'repeat'}     = $self->{'service_info'}{$service_code}{'repeat'};

    if ($self->is_inbound()) {
      if ($self->{'ioestatus'} eq 'S') {
        $self->{'service_info'}{$service_code}{'task'} = 'N';
      } elsif ($self->{'ioestatus'} eq 'O') {
        $self->{'service_info'}{$service_code}{'task'} = 'Y';
      }
    }

    my $quantity = $self->{'orders'}{$service_code}{'quantity'};

    $order{'task'} = $self->{'service_info'}{$service_code}{'task'};

    ##for full OE, and when it's not a supply, insert multiple orders / record qty in trx as 1 for each
    my $inserttimes = 1;
    if ($order{'face'} =~ /\S/ && $order{'face'} ne 'S') {
      $inserttimes = $quantity;
      $quantity    = 1;
    }

    my $interface_color;
    $self->{'idb'}->execute('BEGIN TRANSACTION');
    for (1 .. $inserttimes) {
      $interface_color = $self->_insert_order(\%order, $quantity, $self->{'service_info'}{$service_code}{'task'}, \%alpha_pages);
      ##If we tried to insert multiple copies of one service but failed, we want to go
      ## to the next service and keep track of which service failed.
      unless ($interface_color) {
        push @failed_inserts, $self->{'service_info'}{$service_code}{'name'};
        next SERVICE;
      }
    }
    $self->{'idb'}->execute('COMMIT TRANSACTION');

    my $update_code = $order{'face'};
    if (exists $customdepts->{ $order{'department'} } &&
        $GOTORDCODES &&
        $self->{'has_core_oe'}) {
      $interface_color .= '|' . $customdepts->{ $order{'department'} };
      $update_code = $order{'department'};
    }

    $order_indicators{$update_code} = $interface_color;
  }

  $self->queue_messages() if $self->{'message_count'};

  IBEX::OE::update_order_indicators($self->{'ibex'}, $self->{'site'}, \%order_indicators);

  $self->set_task_indicator();

  if (@failed_inserts) {
    $self->{'error'} = 'The following services were not ordered: ' . (join ', ', @failed_inserts) . '.';
    return;
  }

  return 1;
}

## Method: queue_messages
##
## Purpose: Adds the patient's ibex number to the list sent over the interface
##
## Parameters: None
##
## Returns: None
sub queue_messages {
  my $self = shift;

  my $queue_file = "$self->{'site_settings'}->{'root'}\\link\\snd\\$self->{'ibex'}";
  open my $QUEUE, '>', $queue_file;
  close $QUEUE;

  return;
}

## Method: set_inbound
##
## Purpose: set the object's flag indicating an inbound order is being placed
##
## Parameters: None
##
## Returns: None
sub set_inbound {
  my $self = shift;

  $self->{'inbound'} = 1;

  return;
}

## Method: set_order_date
##
## Purpose: set a specific order date to use for the orders being placed
##
## Parameters: 0 - the order date to use (in the form yyyymmddhhmm)
##
## Returns: None
sub set_order_date {
  my $self = shift;

  $self->{'dteorder'} = shift;

  return;
}

## Method: set_order_number
##
## Purpose: set a specific order number for the order being placed
##
## Parameters: 0 - the order number to use
##
## Returns: None
sub set_order_number {
  my $self = shift;
  my $order_number = shift;

  $self->{'order_number'} = $order_number;

  return;
}

## Method: set_source
##
## Purpose: set a specific source for the order being placed
##
## Parameters: 0 - the source to use ('W'eb, 'M'obile, 'I'nterface, e.g.)
##
## Returns: None
sub set_source {
  my $self = shift;
  my $source = shift;

  $self->{'source'} = $source;

  return;
}


## Method: set_pat
##
## Purpose: internal routine used to set the required information for the current patient
##
## Parameters: 0 (optional) - an ibex number for the patient
##
## Returns: None
##
## Note: the program will exit if the patient does not exist in the system
sub set_pat {
  my $self = shift;
  my $ibex = shift || $self->{'ibex'};

  my $pat = $self->{'idb'}->select_row('SELECT * FROM pat WHERE ibex=?', $ibex);
  unless (exists($pat->{'ibex'})) {
    $pat = $self->{'idb'}->select_row('SELECT * FROM hst WHERE ibex=?', $ibex);
    unless (exists($pat->{'ibex'})) {
      if ($self->is_inbound()) {
        $self->_interface_error("Patient $ibex does not exist in system");
      } else {
        IBEX::Utils::wlr('K');
      }
    }
  }

  $self->{'pat'}  = $pat;
  $self->{'ibex'} = $pat->{'ibex'};

  return;
}

## Method: set_task_indicator
##
## Purpose: set the patient's pat.ord47 value to a flag indicating there are placed orders
##
## Parameters: None
##
## Returns: None
sub set_task_indicator {
  my $self = shift;

  my $SQL;
  if ($self->{'has_core_oe'}) {
    $SQL = "SELECT COUNT(ibex) AS task_count
            FROM $self->{'order_table'}
            WHERE ibex = '$self->{'ibex'}'
              AND site = $self->{'site'}
              AND status = '10'
			  AND face <> 'S'";
  } else {
    $SQL = "SELECT COUNT(ibex) AS task_count
            FROM trx
            WHERE ibex = '$self->{'ibex'}'
              AND site = $self->{'site'}
              AND status <> 'I'
              AND face IN ('X', 'L', 'R', 'E', 'Q', 'D', 'H', 'C', 'N', 'Z')
              AND thrudate = ''";
  }

  my $task_count = $self->{'idb'}->select_row($SQL)->{'task_count'};

  my $ord47 = $task_count ? 'Y' : 'N';
  $self->{'idb'}->execute("UPDATE pat SET ord47 = '$ord47' WHERE ibex = '$self->{'ibex'}' AND site = $self->{'site'}");

  return;
}

## Method: _get_custom_depts
##
## Purpose: internal routine used to select the site's custom departments
##
## Parameters: 0 - an IBEX::DB handle
##             1 - the service code share site
##
## Returns: a new IBEX::Orders object or, if the parameters
##            are incorrect, undef
sub _get_custom_depts {
  my ($idb, $svccs) = @_;

  my %customdepts;
  my $sql = "SELECT id,misc,misc2 FROM idx WHERE site=$svccs AND type='8'";
  while (my $res = $idb->select_rows($sql)) {
    if ($res->{'misc'} =~ /\S/) {
      $customdepts{ $res->{'id'} } = $res->{'misc'} . '|' . $res->{'misc2'};
    }
  }

  return \%customdepts;
}

## Method: _init_settings
##
## Purpose: initializes an IBEX::Orders object's user and site settings
##
## Parameters: None
##
## Returns: None
sub _init_settings {
  my $self = shift;

  ## set user first so $self->{'site'} is set
  $self->_set_user_settings();
  $self->_set_site_settings();

  return;
}

## Method: _insert_order
##
## Purpose: internal routine used to insert a single order
##
## Parameters: 0 - a reference to a hash with the order's information
##             1 - the quantity of the order to place
##             2 - a Y/N flag indicating whether the order should be sent immediately
##                   or wait until sent from the My Tasks screen
##             3 - a hash reference to people who should get alpha pages
##
## Returns: the interface color status for the order placed
##
## Note: if the orders cannot be placed, the program will exit
sub _insert_order {
  my $self = shift;

  my ($order, $quantity, $my_tasks, $alpha_pages) = @_;

  my $service_details = $self->{'service_info'}->{ $order->{'alienkey'} };
  my %transaction = ('ibex'       => $self->{'ibex'},
                     'type'       => 'Q',
                     'name'       => substr($order->{'name'}, 0, 79),
                     'trxdate'    => $order->{'dteorder'},
                     'site'       => $order->{'site'},
                     'alienkey'   => $order->{'alienkey'},
                     'qty'        => $quantity,
                     'cpt'        => $service_details->{'cpt'},
                     'tid'        => $service_details->{'department'},
                     'svctype'    => $service_details->{'svctype'},
                     'lvlpts'     => $service_details->{'lvlpts'},
                     'amt'        => $service_details->{'amt'},
                     'apc'        => $service_details->{'apc'},
                     'face'       => $order->{'face'},
                     'riskred'    => $order->{'comment'},
                     'riskgreen'  => $order->{'reason'},
  );

  $transaction{'service'} = $order->{'face'} eq 'Q' && !$self->{'has_core_oe'} ? 230 : 210;
  $transaction{'amt'} = '.00' unless $transaction{'amt'} =~ /\S/;

  ##We want to make a copy of the patient info to put in the trx table and need to change the doctor to use as the ordering physician,
  ## but don't want to permanently change it for the patient, so that is why a new hash is created.
  my %patient_info = %{ $self->{'pat'} };
  $patient_info{'doctor'} = $self->{'ord_doctor'};

  $order->{'losecs'} = IBEX::Transaction::add_transaction($self->{'idb'}, $self->{'site'}, $self->{'ibex'}, $self->{'user'}, \%patient_info, \%transaction, { yesroll => 1 });

  my $interface_color = 'red';
  if ($self->{'has_core_oe'}) {
    if (($my_tasks eq 'N') &&
        ($self->{'pat'}{'medrec'}  =~ /\S/) &&
        ($self->{'pat'}{'acctnum'} =~ /\S/)
        && (
         ($self->{'check_visitnumber'} ne 'Y') ||
         ($self->{'check_visitnumber'} eq 'Y' &&
          $self->{'pat'}{'unit'} =~ /\S/)
        )
      ) {

      $order->{'status'} = 20;
      $interface_color   = 'purple';

      ## inbound orders that are sent and acknowledged (ioestatus 'S') should be set to blue, status 30
      if ($self->is_inbound() && $self->{'ioestatus'} eq 'S') {
        $order->{'status'} = 30;
        $interface_color   = 'blue';
      }

      $order->{'dtesend'}     = $order->{'dteorder'};
      $order->{'usrsend'}     = $self->{'user'};
      $order->{'dtestart'}    = $order->{'dteorder'};
      $order->{'sendminutes'} = 0;
    }
  }

  # Delete comment, reason, and queries so sql_insert doesn't try to use them.
  # Save them off and restore them later in case of multiple instances of this
  # order being placed.
  my ($comment, $reason, $queries) = delete @{$order}{'comment','reason','queries'};

  if ($self->{'has_core_oe'}) {

    # Add order to order table
    my $error_number = $self->_sql_insert($self->{'order_table'}, $order);
    if ($error_number) {
      $self->{'idb'}->execute('ROLLBACK TRANSACTION');
      return;
    }

    # Add order queries to ord_queries table
    foreach my $query (@{$queries}) {
      $query->{'losecs'} = $order->{'losecs'};
      my $error_number = $self->_sql_insert('ord_queries', $query);
      if ($error_number) {
        $self->{'idb'}->execute('ROLLBACK TRANSACTION');
        return;
      }
    }

    #### alpha-page processing and error update ########
    my $error_txt;
    if (keys %{$alpha_pages}) {
      my $error = 'Alpha Page Failed';
      if ($self->{'site_settings'}->{'smtpserver'} =~ /\S/) {
        require IBEX::Mail::External;
        my $mail = IBEX::Mail::External->new({ 'db'         => $self->{'idb'},
                                               'site'       => $self->{'site'},
                                               'smtpserver' => $self->{'site_settings'}->{'smtpserver'},
                                               'smtpport'   => $self->{'site_settings'}->{'smtpport'},
                                             }
        );
        foreach my $apagekey (keys %{$alpha_pages}) {
          my ($testname, $alpha_page) = split /\|/, $apagekey;
          $error_txt = $error
            unless $mail->send_message({ 'to'      => $alpha_page,
                                         'from'    => $alpha_page,
                                         'subject' => "Contact ED; $testname",
                                         'message' => "Contact ED; $testname"
                                       }
            );
        }
      } else {
        $error_txt = $error;
      }
    }
    if ($error_txt =~ /\S/) {
      my $sql = "UPDATE $self->{'order_table'} SET error='$error_txt' WHERE site=$self->{'site'} AND ibex='$self->{'ibex'}' AND losecs=$order->{'losecs'}";
      unless ($self->{'idb'}->execute($sql)) {
        my $error = $self->{'idb'}->error();
        if ($self->is_inbound()) {
          $self->_interface_error("Cannot update $self->{'order_table'} with error - " . $error->text());
        } else {
          IBEX::Utils::dtfl($sql, $error->text(), $self->{'site_settings'}{'root'}, $self->{'site'});
        }
      }
    }
    #####################################################
  }

  push @{ $self->{'losecs'} }, $order->{'losecs'};

  push @{ $self->{'print_rows'} }, {
      'name'    => $order->{'name'},
      'code'    => $order->{'alienkey'},
      'qty'     => $quantity,
      'comment' => $comment,
    };

  if ($self->{'has_core_oe'} &&
      $my_tasks eq 'N' &&
      $self->{'pat'}{'medrec'}  =~ /\S/ &&
      $self->{'pat'}{'acctnum'} =~ /\S/) {
    $self->{'message_count'}++;
  }

  @{$order}{'comment','reason','queries'} = ($comment, $reason, $queries);

  $self->_write_order_to_chart($order);

  return $interface_color;
}


# Method: _get_emr
# Purpose: Create a singleton emr object and return it
# Parameters: None
# Returns: emr object
sub _get_emr {
  my $self = shift;

  if (!defined $self->{'emr'}) {
    $self->{'emr'} = IBEX::EMR->new($self->{'site'}, $self->{'ibex'}, {'idb' => $self->{'idb'}});
  }

  return $self->{'emr'};
}

# Method: _write_order_to_chart
# Purpose: Write the new order to the chart
# Parameters: 0   - Order object
# Returns: Nothing
sub _write_order_to_chart {
  my ($self, $order) = @_;
  require IBEX::Signatures::AuditEntry;

  my $system_time = IBEX::Time::timestamp();
  my $order_name = $order->{'name'};

  my $emr = $self->_get_emr();
  my $ordering_user = IBEX::Drs->new($order->{'usrorder'});
  my $ordered_for_user = $ordering_user;

  if ($order->{'usrorder'} ne $order->{'doctor'}) {
    # Creating a new Drs object pulls from the db, prevent pulling twice if user is the same
    $ordered_for_user = IBEX::Drs->new($order->{'doctor'});
  }

  my @lines;

  # Ordering only physicians and the interface do not need to sign orders
  if (!$ordering_user->is_ordering_only() && !$self->is_inbound()) {
    my $ordered_by_line = IBEX::EMR::Line->new({
          'sys_time' => $system_time,
          'user' => $order->{'usrorder'},
          'losecs' => $order->{'losecs'},
          'chart_xref' => $order->{'losecs'},
          'header' => '',
          'user_time' => $system_time,
          'nct' => IBEX::EMR::NCT_HIDDEN_SECTION(),
          'section' => IBEX::EMR::SECT_ORDERS(),
          'data' =>  IBEX::EMR::Line::DataSegment->new({'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
                                                        'value' => $order_name,
                                                       }),
                                               });
    push @lines, $ordered_by_line;

    $self->add_signature_audit($self->{'ord_doctor'});
  }

  # Add this user into the sigaud table unless interface user
  unless ($self->is_inbound()) {
    $self->add_signature_audit($order->{'usrorder'});
  }

  ## Make the attending physician sign the chart when an order is placed, regardless of whether they are the ordering physician or not
  if (my $att = $self->{'pat'}->{'doctor'}) {
    $self->add_signature_audit($att);
  }


  # The ordered by user and the ordered FOR user are different, need 2 people to sign this order
  if ($ordering_user != $ordered_for_user && !$ordered_for_user->is_ordering_only()) {
    my $ordered_for_line = IBEX::EMR::Line->new({
          'sys_time' => $system_time,
          'user' => $order->{'doctor'},
          'losecs' => $order->{'losecs'},
          'chart_xref' => $order->{'losecs'},
          'header' => '',
          'user_time' => $system_time,
          'nct' => IBEX::EMR::NCT_HIDDEN_SECTION(),
          'section' => IBEX::EMR::SECT_ORDERS(),
          'data' => IBEX::EMR::Line::DataSegment->new({'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
                                                       'value' => $order_name,
                                                      }),
                                                });
    push @lines, $ordered_for_line;
  }

  # Add this user into the sigaud table unless interface user or ordered by user matches doctor
  if ($ordering_user != $ordered_for_user && !$self->is_inbound()) {
    $self->add_signature_audit($order->{'doctor'});
  }

  # Make sure we have lines to pass in, otherwise write_lines will try to lock chart for no reason
  if (scalar @lines) {
    $emr->write_lines(@lines);
  }
  return;
}

sub add_signature_audit {
  my $self = shift;
  my $user = shift;

  my $signature_audit = IBEX::Signatures::AuditEntry->new({
      'db' => $self->{'idb'},
      'ibex' => $self->{'ibex'},
      'user' => $user,
      'site' => $self->{'site'}
    });
  return $signature_audit->save();
}

## Method: _interface_error
##
## Purpose: Internal routine for reporting error messages to the interface
##
## Parameters: 0 - the error messsage
##
## Returns: None, and exits.
sub _interface_error {
  my $self = shift;
  my $message = shift;

  printf INTERFACE_ERROR_FORMAT, $message;
  exit;
}

## Method: _is_valid_hospid
##
## Purpose: verify an ordering physician has a valid hospid
##
## Parameters: None
##
## Returns: an error when the ordering physician does not have a valid hospid, nothing otherwise
sub _is_valid_hospid {
  my $self   = shift;

  my $hospid = $self->{'idb'}->select_row("select hospid from drs where num=$self->{'ord_doctor'}")->{'hospid'};

  if ($hospid !~ /\S/) {
    return INVALID_HOSPID;
  } else {
    $self->{'ord_hospid'} = $hospid;
    return;
  }
}

## Method: _set_site_settings
##
## Purpose: internal routine used to load the site's org values
##
## Parameters: None
##
## Returns: None
sub _set_site_settings {
  my $self = shift;

  my @site_columns = qw(site timeout nct opts name ccowclsid ccowsuffix ccowpage exitcs
    maxdepts root generic orderprtcopy svccs gotord gotrad gotchg
    smtpserver smtpport orderentry gotdemo);
  $self->{'site_settings'} = { IBEX::OE::load_site_settings($self->{'site'}, @site_columns) };

  my $config_file = $self->{'site_settings'}{'root'} . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'ip.xml';
  if (-e $config_file) {
    require XML::Simple;
    my $config_xml = XML::Simple::XMLin(
      $config_file,
      KeyAttr       => { 'face' => 'name', 'set' => 'name' },
      ForceArray    => ['face'],
      SuppressEmpty => '',
    );
    $self->{'check_visitnumber'} = $config_xml->{'options'}{'ibexsnd'}{'set'}{'check_visitnumber'}{'val'};
  }

  $self->{'has_core_oe'} = $self->{'site_settings'}{'gotord'} eq 'S' ||
    $self->{'site_settings'}{'gotrad'} eq 'S';
  $self->{'order_table'} =
    substr($self->{'site_settings'}{'orderentry'}, 1, 1) eq 'Y' ? 'ord_info' :
                                                                  'ord';
  return;
}

## Method: _set_user_settings
##
## Purpose: internal routine used to load the user's drs values
##
## Parameters: None
##
## Returns: None
##
## Note: this routine will cause the program to exit if user values are
##        not properly set
sub _set_user_settings {
  my $self = shift;

  my @user_columns = qw(grid shw site tb first last sess ip timeout init type home num email);
  $self->{'user_settings'} = { IBEX::OE::load_user_settings($self->{'user'}, @user_columns) };
  $self->{'site'} = $self->{'user_settings'}->{'site'};
  if ($self->{'user_settings'}->{'grid'} eq '') {
    if ($self->is_inbound()) {
      $self->_interface_error("Unknown user - $self->{'user'}");
    } else {
      IBEX::Utils::wlr('U');
    }
  } else {
    require IBEX::Permission;
    my $perm = IBEX::Permission->new($self->{'user_settings'}->{'grid'});
    if (!$perm->is_write(IBEX::Permission::ORDERS())) {
      if ($self->is_inbound()) {
        $self->_interface_error("User $self->{'user'} does not have write permissions to orders");
      } else {
        IBEX::Utils::wlr('G');
      }
    }
  }
  return;
}

## Method: _sql_insert
##
## Purpose: internal routine used to generate and execute the sql for placing an order
##
## Parameters: 0 - the table the orders will be placed in
##             1 - a hash reference with keys and values matching up to column names and values for the orders table
##
## Returns: a sql error number on failure, undef otherwise
sub _sql_insert {
  my $self  = shift;
  my $table = shift;
  my $data  = shift;

  if (exists $data->{'name'}) {
    $data->{'name'} = substr($data->{'name'}, 0, 80);
  }

  my $columns      = join ', ', keys %{$data};
  my @vals         = values %{$data};
  my $placeholders = join ',', map { '?' } @vals;

  my $sql = "INSERT INTO $table ($columns) VALUES ($placeholders)";
  unless ($self->{'idb'}->execute($sql, @vals)) {
    my $error = $self->{'idb'}->error();

    IBEX::Utils::dtfl("$sql [" . (join ',', @vals) . ']', $error->text(), $self->{'site_settings'}{'root'}, $self->{'site'});
    return $error->num();
  }
  return;
}

## Method: _update_select_all
##
## Purpose: update the user's drs.shw value to indicate the "Select All" checkbox should be marked
##
## Parameters: 0 - the new value of substr(drs.shw, 13, 1) for the user
##
## Returns: None
sub _update_select_all {
  my $self       = shift;
  my $select_all = shift;

  substr $self->{'user_settings'}{'shw'}, 13, 1, $select_all;
  $self->{'idb'}->execute("UPDATE drs SET shw='$self->{'user_settings'}{'shw'}' WHERE num=$self->{'user'}");
  return;
}

1;
