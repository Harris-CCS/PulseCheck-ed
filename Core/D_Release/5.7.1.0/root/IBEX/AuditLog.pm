use strict;

## Package: IBEX::AuditLog
##
## Purpose: Methods to audit actions to the audit log.
##
## Methods: audit_chart_search
##          new
##          get_full_log
##          _parse_line
##          _get_user
##          _idb

package IBEX::AuditLog;

use IBEX::DB;
use IBEX::Drs;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::Patient;
use IBEX::Permission;

use constant CHART_VIEW => 'CHART VIEW';

# Define non-human users
use constant {
  INTERFACE_USER => 'Interface',
  SYSTEM_USER    => 'System',
};


my $USERS_CACHE = {};

# Method:  new
# Purpose: create new object for reading audit log
# Params:  0: hashref with keys
#             pat: ibex, pat_hash, or IBEX::Patient (required)
#             drs: user, drs_hash, or IBEX::Drs (optional)
# Returns: self
sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {}, $class;

  my $pat = $params->{'pat'};
  if (ref $pat ne 'IBEX::Patient') {
    $pat = IBEX::Patient->new({'ibex'=>$pat});
  }
  return if !$pat->ibex();
  $self->{'pat'} = $pat;

  $self->{'emr'} = IBEX::EMR->new($pat->get_field('site'), $pat->ibex(), {
    'for_writing'    => 1,
  });

  $self->{'info'} = {
    'pat_name' => $pat->get_name(),
    'medrec'   => $pat->get_field('medrec'),
    'acctnum'  => $pat->get_field('acctnum'),
  };

  my $drs = $params->{'drs'};
  if (ref $drs ne 'IBEX::Drs') {
    $drs = IBEX::Drs->new($drs);
  }
  return if $drs->is_invalid_user();
  $self->{'drs'} = $drs;
  $USERS_CACHE->{$drs->user()} = $drs;

  my $perm = $drs->permissions();
  $self->{'chart_perm'} = $perm->is_at_least_read( IBEX::Permission::PHYSICIAN_CHART() ) || $perm->is_at_least_read( IBEX::Permission::NURSE_CHART() ) || $perm->is_at_least_read( IBEX::Permission::CARE_COORD_CHART() );
  
  return $self;
}

# Method:  get_full_log
# Purpose: get audit log for patient
# Params:  none
# Returns: arrayref of audit log entries
sub get_full_log {
  my $self = shift;

  my $emr = $self->{'emr'};
  $emr->reload_emr();

  my $emr_lines = $emr->get_emr_lines();

  my $med_svc = {};
  my @deletes;
  my @entries;
  foreach my $line (@{$emr_lines}) {
    next if !$line->{'sys_time'};
    if ($line->{'nct'} == IBEX::EMR::NCT_MED_SVC()) {
      if (my $losecs = $line->{'losecs'}) {
        if (exists $med_svc->{$losecs}) {
          my $prev = $med_svc->{$losecs};
          if (grep {$_->value() =~ /Deleted by:/} @{IBEX::EMR::Line->new($line)->data()}) {
            $prev->{'line_number'} = $line->{'line_number'};
            $prev->{'data'} = $line->{'data'};
            next;
          }
          $line->{'sys_time'} = $prev->{'inactive_time'};
          $line->{'user'} = $prev->{'inactive_user'};
          $line->{'part'} = $prev->{'part'};
        }
        else {
          $line->{'user'} = $self->_idb()->select_row('SELECT order_usr FROM med WHERE ibex=? AND losecs=?', $self->{'pat'}->ibex(), $losecs)->{'order_usr'};
        }
        if ($line->{'status'} eq 'I') {
          $med_svc->{$losecs} = $line;
        }
      }
    }
 
    my @overlap;
    while (@deletes && $deletes[0]->{'sys_time'} <= $line->{'sys_time'}) {
      my $delete_line = shift @deletes;
      if ($delete_line->{'sys_time'} ne $line->{'sys_time'}) {
        push @entries, $self->_parse_line($delete_line);
      }
      elsif ($delete_line->{'user'} == $line->{'user'} &&
             $delete_line->{'nct'} == $line->{'nct'} &&
             $delete_line->{'section'} eq $line->{'section'} &&
             $delete_line->{'part'} eq $line->{'part'}) {
        $line->{'action'} = 'MODIFIED';
      }
      else {
        push @overlap, $delete_line;
      }
    }
    unshift @deletes, @overlap if @overlap;

    push @entries, $self->_parse_line($line);

    if ($line->{'status'} eq 'I' && $line->{'inactive_time'}) {
      $line->{'sys_time'} = $line->{'inactive_time'};
      $line->{'user'} = $line->{'inactive_user'};
      $line->{'action'} = 'DELETED';
      @deletes = sort {$a->{'sys_time'} <=> $b->{'sys_time'}} $line, @deletes;
    }
  }
  foreach my $delete_line (@deletes) {
    push @entries, $self->_parse_line($delete_line);
  }

  return \@entries;
}

## Method: audit_chart_search
##
## Purpose: Logs audit chart searches.
##
## Params: site: Site the patient belongs to.
##         ibex: Patient's ibex #.
##         user: EDPC user currently logged in.
##         search_text: Actual search query to be logged.
##
## Return: 1 to indicate the process finished.
sub audit_chart_search {
  my %args = @_;

  # Ensure we have data before continuing.
  return unless $args{'site'} && $args{'site'} =~ /\S/;
  return unless $args{'ibex'} && $args{'ibex'} =~ /\S/;
  return unless $args{'user'} && $args{'user'} =~ /\S/;
  return unless $args{'search_text'} && $args{'search_text'} =~ /\S/;

  my $emr = IBEX::EMR->new(
    $args{'site'},
    $args{'ibex'},
  );

  my $log_entry = {
   'sys_time' => IBEX::Time::timestamp(),
   'user'     => $args{'user'},
   'nct'      => IBEX::EMR::NCT_CHART_VIEW(),
   'section'  => IBEX::EMR::SECT_ADMIN(),
   'part'     => CHART_VIEW(),
   'data'     => IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'value' => 'SEARCH - ' . $args{'search_text'},
     }),
  };

  # Write the chart entry.
  $emr->write_lines(IBEX::EMR::Line->new($log_entry));

  # Return a JSON message to the caller so it knows the audit was successful.
  return 1;
}

# Method:  _parse_line
# Purpose: parse chart line into log entry
# Params:  0: chart line hashref
# Returns: hashref of log entry
sub _parse_line {
  my $self = shift;
  my $line = shift;

  my $section = $line->{'section'};
  my $action = $line->{'action'} ? $line->{'action'} : 'CREATED';
  my @date = IBEX::Time::parse_time_info($line->{'sys_time'});

  my @data_segments = @{IBEX::EMR::Line->new($line)->data()};
  my @segment_values = (ref($data_segments[0])) ? map {$_->value()} @data_segments : @data_segments;

  my $user_name;
  if (my $user_num = $line->{'user'}) {
    my $user = $self->_get_user($user_num);
    $user_name = $user->get_name();
  }
  else {
    $user_name = (grep {/interface/i} @segment_values) ? INTERFACE_USER() : SYSTEM_USER();
  }

  if ($line->{'section'} eq IBEX::EMR::SECT_ADMIN()) {
    if ($line->{'nct'} == IBEX::EMR::NCT_CHART_VIEW()) {
      $section = 'CHART';
      $action = (grep {/SEARCH - /} @segment_values) ? 'SEARCHED' : 'ACCESSED';
    }
    elsif ($line->{'nct'} == IBEX::EMR::NCT_CHART_PRINT()) {
      $section = 'CHART';
      $action = 'PRINTED';
    }
    elsif ($line->{'nct'} == IBEX::EMR::NCT_MEANINGFUL_USE()) {
      my $loc = rindex $line->{'part'}, ' ';
      $section = substr $line->{'part'}, 0, $loc;
      $action = substr $line->{'part'}, $loc+1;
    }
    elsif ($line->{'nct'} == IBEX::EMR::NCT_PATIENT_DATA_CHANGE()) {
      $section = 'PATIENT DATA';
      $action = 'MODIFIED';
    }
    else {
      $section = $line->{'part'};
    }
  }
  elsif ($line->{'nct'} == IBEX::EMR::NCT_MED_SVC()) {
    if ($line->{'part'} eq 'PRINTED') {
      $action = 'PRINTED';
    }
  }
  elsif ($line->{'nct'} == IBEX::EMR::NCT_PROBLEM_LIST_AUDIT()) {
    if (grep {/Added/} @segment_values) {
      $action = 'CREATED';
    }
    elsif (grep {/Edited/} @segment_values) {
      $action = 'MODIFIED';
    }
    elsif (grep {/Deleted/} @segment_values) {
      $action = 'DELETED';
    }
    $section = 'PROBLEM LIST';
  }
  elsif ($line->{'nct'} == IBEX::EMR::NCT_PRESCRIPTION()) {
    if ($line->{'part'} =~ / \(REPRINT\)$/) {
      $action = 'PRINTED';
    }
  }

  if ($line->{'section'} eq IBEX::EMR::SECT_ORDERS()) {
    if ($line->{'nct'} == IBEX::EMR::NCT_HIDDEN_SECTION()) {
      return;
    }
  }
  elsif ( $line->{'nct'} == IBEX::EMR::NCT_ALLERGY() && $line->{'section'} eq 'ALLERGY'
          && (grep {$_->chart_writer() eq 'c' && $_->value() eq 'Removed'} @data_segments)) {
    $action = 'DELETED';
  }
  elsif ( $line->{'nct'} == IBEX::EMR::NCT_FLOWSHEET_VS() && $line->{'part'} eq IBEX::EMR::SECT_VITAL_SIGNS
          && $line->{'data'} eq 'BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME^MAP^END-TIDAL CO2') {
    return;
  }
  my $link;
  if ($self->{'chart_perm'}) {
    $link = 'ibex4c.mpex?p='.$self->{'pat'}->ibex().'&single_line='.$line->{'line_number'};
  }

  return {
    %{$self->{'info'}},
    'date'      => $date[0].$date[1].$date[2],
    'time'      => join(':', $date[3],$date[4],$date[5]),
    'user_name' => $user_name,
    'section'   => $section,
    'action'    => $action,
    'link'      => $link,
    'sys_time'  => $line->{'sys_time'}, # not intended for displaying obviously, but if needed for report filtering
                                        # (without 'un-parsing' the date + time)
  };
}

# Method:  _get_user
# Purpose: get IBEX::Drs for user
# Params:  0: user number
# Returns: IBEX::Drs
sub _get_user {
  my $self = shift;
  my $user = shift;

  if (!exists $USERS_CACHE->{$user}) {
    $USERS_CACHE->{$user} = IBEX::Drs->new($user);
  }
  return $USERS_CACHE->{$user};
}

# Method:  _idb
# Purpose: get IBEX::DB object
# Params:  none
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;

  if (!exists $self->{'idb'}) {
    $self->{'idb'} = IBEX::DB->allocate();
  }
  return $self->{'idb'};
}

1;
