use strict;

## Package: IBEX::Bed
##
## Purpose: Bed handling
##
## Methods: add_bed
##          bed_class
##          bed_status_name
##          delete_bed
##          get_bed
##          get_beds_html
##          get_occupied_beds_areas
##          transfer_event
##          transfer_patient
##          update_bed
##          _add_params_to_sql
##          _bed_exists
##
## Tests:   IBEX_Bed.t

package IBEX::Bed;
use IBEX::AUTH;
use IBEX::DB;
use IBEX::Department;
use IBEX::Time;
use IBEX::Transaction;
use IBEX::Ward;

use constant {
  # Bed status constants
  AMBULANCE              => 'A',  
  EMPTY                  => 'E',
  ENVIRONMENTAL_SERVICES => 'ES',
  INACTIVE               => 'I',
  MAINTENANCE            => 'M',
  RESERVED               => 'R',
  SHARED                 => 'S',
};

# Define CSS classes for certain status values
use constant STATUS_CLASSES => {
  AMBULANCE()              => 'bed_ambulance',
  EMPTY()                  => 'template',
  ENVIRONMENTAL_SERVICES() => 'bed_housekeeping',
  MAINTENANCE()            => 'bed_maintain',
  RESERVED()               => 'bed_reserved',
  SHARED()                 => 'bed_shared',
};

# Define names for certain status values
use constant STATUS_NAMES => {
  AMBULANCE()              => 'Ambulance',
  EMPTY()                  => '',
  ENVIRONMENTAL_SERVICES() => 'Environmental Services',
  INACTIVE()               => 'Inactive',
  MAINTENANCE()            => 'Maintenance',
  RESERVED()               => 'Reserved',
};

## Method:  add_bed
##
## Purpose: Add a new bed to the system
##
## Params:  0 - hash or hash reference of bed information with the following:
##              REQUIRED:
##                'bed'  - Bed name
##                'dept' - Department ID
##                'site' - Site number
##                'ward' - Ward ID
##
##              OPTIONAL:
##                'gotextel' - org.gotextel value
##                             (will be looked up if not provided)
##                'id'       - ID for bed in Indoor Positioning System
##                'monitor'  - Bed monitor
##                'status'   - Bed status (defaults to EMPTY)
##                'url'      - Bed URL
##                'user'     - User responsible for adding the bed
##                             (defaults to $IBEX::AUTH::USER)
##
## Returns: undef on success or a message on error
sub add_bed {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $db = IBEX::DB->allocate();
  my @msg = _bed_exists($db, @arg{'site','dept','ward','bed'});
  return @msg if (@msg);
  
  my $insert =
    'INSERT INTO bed (bed, ward, site, dept, monitor, url, [user], status, id, date) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';

  $arg{'status'} ||= EMPTY;
  if (!defined $arg{'user'}) {
    require IBEX::AUTH;
    $arg{'user'} = $IBEX::AUTH::USER;
  }

  $db->execute('BEGIN TRANSACTION');
  $db->execute($insert, @arg{'bed', 'ward', 'site', 'dept', 'monitor', 'url', 'user', 'status', 'id'}, IBEX::Time::timestamp_no_seconds());

  IBEX::Department::_error_check($db, $insert, 1);

  unless (exists $arg{'gotextel'}) {
    $arg{'gotextel'} = $db->select_row('SELECT gotextel FROM org WHERE site=?', $arg{'site'})->{'gotextel'};
  }
  if ($arg{'gotextel'} eq 'Y') {
    my $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, change, type, time) VALUES (?, ?, ?, ?, ?, ?, ?)';
    $db->execute($insert, @arg{'site', 'dept', 'ward', 'bed'}, 'I', 'B', IBEX::Time::sql_datetime());

    IBEX::Department::_error_check($db, $insert, 1);
  }
  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  bed_class
##
## Purpose: Retrieve the CSS class for a given bed status
##
## Params:  0 - Bed status
##
## Returns: Defined CSS class or empty string if CSS class has not been defined
sub bed_class {
  my $status = shift;
  
  return (exists STATUS_CLASSES->{$status}) ? STATUS_CLASSES->{$status} : '';
}

## Method:  bed_status_name
##
## Purpose: Retrieve the status name for a given bed status
##
## Params:  0 - Bed status
##
## Returns: Defined status name or empty string if status name has not been defined
sub bed_status_name {
  my $status = shift;
  
  return (exists STATUS_NAMES->{$status}) ? STATUS_NAMES->{$status} : '';
}

## Method:  delete_bed
##
## Purpose: Remove a bed from the system
##
## Params:  0 - hash or hash reference of bed information with the following:
##              'bed'  - Bed name
##              'dept' - Department ID
##              'site' - Site number
##              'ward' - Ward ID
##
## Returns: undef on success or a message on error
sub delete_bed {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $db = IBEX::DB->allocate();

  my $pat_in_bed = get_occupied_beds_areas(%arg);
  my $key = join('|', @arg{'dept','ward','bed'});

  if (exists $pat_in_bed->{$key}) {
    return 'A patient still occupies this bed.';
  }

  my $delete = 'DELETE FROM bed WHERE site=? AND bed=? AND ward=? AND dept=?';

  $db->execute($delete, @arg{'site', 'bed', 'ward', 'dept'});

  IBEX::Department::_error_check($db, $delete);
  
  return;
}

## Method:  get_bed
##
## Purpose: Retrieve bed information from the database
##
## Params:  0 - hash or hash reference of bed information with the following:
##              REQUIRED:
##                'site' - Site number
##
##              OPTIONAL:
##                'bed'    - Bed name
##                'dept'   - Department ID
##                'ward'   - Ward ID
##                'status' - Constant from this package
##
## Returns: Reference to a hash of bed information, where the keys are of the
##          format "dept|ward|bed"
sub get_bed {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my ($sql, @params) = _add_params_to_sql(
    'SELECT * FROM bed WHERE site=?', \%arg, ['bed','ward','dept'],
  );
  
  my @status;
  if (defined $arg{'status'}) {
    if (ref $arg{'status'} ne ref []) {
      $arg{'status'} = [$arg{'status'}];
    }
    
    @status = grep { /\S/ } @{$arg{'status'}};
    if (@status) {
      $sql .= ' AND status IN(' . join(',', ('?') x @status) . ')';
      push(@params, @status);
    }
  }  
  
  my $db = IBEX::DB->allocate();
  my %beds;
  while (my $hashref = $db->select_rows($sql, $arg{'site'}, @params)) {
    $beds{"$hashref->{'dept'}|$hashref->{'ward'}|$hashref->{'bed'}"} = $hashref;
  }

  return \%beds;
}

## Method:  get_beds_html
##
## Purpose: Retrieve bed drop down HTML
##
## Params:  0 - hash or hash reference of bed information with the following:
##              REQUIRED:
##                'site' - Site number
##                'dept' - Department ID
##
## Returns: HTML scalar that can be used to render the bed transfer drop down
sub get_beds_html {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $occupied_beds_areas_info = get_occupied_beds_areas({'site' => $arg{'site'}, 'dept' => $arg{'dept'}});
  my $bed_info = get_bed({'site' => $arg{'site'}, 'dept' => $arg{'dept'}});
  my $ward_info = IBEX::Ward::get_ward({'site' => $arg{'site'}, 'dept' => $arg{'dept'}, 'status' => [IBEX::Ward::ACTIVE(), IBEX::Ward::DEFAULT()]});

  my(@no_hold_areas, @bed_wards, @bed_beds, @beds);
  foreach my $dept_ward (keys %{$ward_info}) {
    my $info = $ward_info->{$dept_ward};
    if ($info->{'type'} eq IBEX::Ward::HOLDING_AREA()) {
      push(@bed_wards, {
        'opt_val'  => $arg{'dept'} . '|' . $info->{'ward'} . '^HB',
        'opt_name' => $info->{'name'} . ' (Hold Bed)'
      });
      push(@no_hold_areas, {
        'opt_val'  => $arg{'dept'} . '|' . $info->{'ward'},
        'opt_name' => $info->{'name'},
      });
    }
  }
  
  push(@beds, sort { lc $a->{'opt_name'} cmp lc $b->{'opt_name'} } @bed_wards);
  @no_hold_areas = sort { lc $a->{'opt_name'} cmp lc $b->{'opt_name'} } @no_hold_areas;
  $no_hold_areas[0]->{'firstbed'} = 1;

  foreach my $dept_ward_bed (keys %{$bed_info}) {
    my $info = $bed_info->{$dept_ward_bed};
    my $key = join('|', @{$info}{'dept','ward'});
    next unless exists $ward_info->{$key};
    if (!exists $occupied_beds_areas_info->{$dept_ward_bed} && $info->{'status'} eq EMPTY) {
      push(@bed_beds, {
        'opt_val'  => "$arg{'dept'}|$info->{'ward'}|$info->{'bed'}",
        'opt_name' => "$info->{'ward'} $info->{'bed'}",
      });
    }
  }
  
  @bed_beds = sort { lc $a->{'opt_name'} cmp lc $b->{'opt_name'} } @bed_beds;
  $bed_beds[0]->{'firstbed'} = 1;
  push(@beds, 
    @bed_beds,
    @no_hold_areas,
    { 'opt_val' => '**RTB**',   'opt_name' => '**Return to Bed**', 'firstbed' => 1 },
    { 'opt_val' => '**SHARE**', 'opt_name' => '**Share**' },
    { 'opt_val' => '**OOD**',   'opt_name' => '**Out of Dept**' },
  );

  my $html;
  foreach my $bed (@beds) {
    $html .=
      qq[<IBEX:ibex_option value="$bed->{'opt_val'}" display="$bed->{'opt_name'}"] .
      ($bed->{'firstbed'} ? ' class="standard_top_border" mouseoverclass="highlighted_top_border"' : '') .
      q[></IBEX:ibex_option>];

  }

  return $html;
}

## Method:  get_occupied_beds_areas
##
## Purpose: Retrieve the beds that are currently occupied
##
## Params:  0 - hash or hash reference of bed information with the following:
##              REQUIRED:
##                'site' - Site number
##
##              OPTIONAL:
##                'bed'  - Bed name
##                'dept' - Department ID
##                'ibex' - Patient ibex number
##                'ward' - Ward ID
##
## Returns: Reference to a hash of occupied ward/bed information, where the
##          keys are of the format "dept|ward|bed". The values are a reference 
##          to a list of ibex numbers that occupy that ward/bed. If there is 
##          more than one element in the list, the bed is considered shared.
sub get_occupied_beds_areas {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my ($sql, @params) = _add_params_to_sql(
    'SELECT ibex, dept, ward, bed FROM pat WHERE site=?', \%arg, ['bed','ward','dept','ibex'],
  );
  
  my $db = IBEX::DB->allocate();
  my %occupied_beds_areas;
  while (my $res = $db->select_rows($sql, $arg{'site'}, @params)) {
    push @{$occupied_beds_areas{"$res->{'dept'}|$res->{'ward'}|$res->{'bed'}"}}, $res->{'ibex'};
  }

  return \%occupied_beds_areas;
}

## Method:  transfer_event
##
## Purpose: Retrieve the beds that are currently occupied
##
## Params:  0 - hash or hash reference of bed information with the following:
##                'hold_bed' - Flag (Y/N) to mark old location as held
##                'newbed'   - New bed name
##                'newdept'  - New department ID
##                'newward'  - New ward ID
##                'oldbed'   - Old bed name
##                'olddept'  - Old department ID
##                'oldward'  - Old ward ID
##                'remove'   - Show 'Removed from' instead of the old bed info
##                'return'   - Flag (Y/N) to mark return to old location
##                'start'    - The operation used to place a patient in place
##                             of the 'oldbed' info
##
## Returns: IBEX::EMR::Line object suitable for writing to the chart
sub transfer_event {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;
  
  my (@old_location, @new_location);

  my $old_dept_info = IBEX::Department::get_dept({'site' => $arg{'site'}, 'dept' => $arg{'olddept'}});
  my $olddept = $arg{'olddept'};
  if (exists $old_dept_info->{$arg{'olddept'}}) {
    $olddept = $old_dept_info->{$arg{'olddept'}}->{'name'};
  }
  push @old_location, $olddept;
  if ($arg{'olddept'} ne $arg{'newdept'}) {
    my $new_dept_info = IBEX::Department::get_dept({'site' => $arg{'site'}, 'dept' => $arg{'newdept'}});    
    my $newdept = $arg{'newdept'};
    if (exists $new_dept_info->{$arg{'newdept'}}) {
      $newdept = $new_dept_info->{$arg{'newdept'}}->{'name'};
    }
    push @new_location, $newdept;
  }

  my $old_ward_info = IBEX::Ward::get_ward({'site' => $arg{'site'}, 'dept' => $arg{'olddept'}, 'ward' => $arg{'oldward'}});  
  my $oldward = $arg{'oldward'};
  my $key = join('|', @arg{'olddept','oldward'});
  if (exists $old_ward_info->{$key}) {
    $oldward = $old_ward_info->{$key}->{'name'};
  }
  push @old_location, $oldward;

  if (@new_location || $arg{'oldward'} ne $arg{'newward'}) {
    my $new_ward_info = IBEX::Ward::get_ward({'site' => $arg{'site'}, 'dept' => $arg{'newdept'}, 'ward' => $arg{'newward'}});
    my $newward = $arg{'newward'};
    my $key = join('|', @arg{'newdept','newward'});
    if (exists $new_ward_info->{$key}) {
      $newward = $new_ward_info->{$key}->{'name'};
    }
    push @new_location, $newward;
  }
  
  push(@old_location, $arg{'oldbed'}) if ($arg{'oldbed'} =~ /\S/);
  if ($arg{'hold_bed'} eq 'Y') {
    push(@new_location, '(Hold Bed)'); 
  }
  push(@new_location, $arg{'newbed'}) if ($arg{'newbed'} =~ /\S/);
  
  my $transfer_info;
  if (exists $arg{'start'}) {
    $transfer_info = $arg{'start'} . ' to ' . join(' ', @new_location);
  } elsif (exists $arg{'remove'}) {
    $transfer_info = 'Removed from ' . join(' ', @old_location);
  } elsif ($arg{'return'} eq 'Y') {
    push(@old_location, $arg{'newbed'}) if ($arg{'newbed'} =~ /\S/);
    $transfer_info = 'Return to ' . join(' ', @old_location);
  } else {
    $transfer_info = join(' ', @old_location) . ' to ' . join(' ', @new_location);
  }
  
  require IBEX::EMR::Line;
  require IBEX::EMR::Line::DataSegment;
  return IBEX::EMR::Line->new({
    'sys_time' => IBEX::Time::timestamp,
    'user'     => $arg{'user'},
    'nct'      => 238,
    'section'  => 'EVENTS',
    'part'     => 'TRANSFER',
    'data'     => [
      IBEX::EMR::Line::DataSegment->new({
        'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
        'value' => $transfer_info,
      }),
    ],
  });
}

## Method:  transfer_patient
##
## Purpose: Transfer a patient to a new location
##
## Params:  0 - hash or hash reference of bed information with the following:
##              REQUIRED:
##                'bed'  - Bed name
##                'dept' - Department ID
##                'org'  - Reference to a hash of org information for the site
##                'site' - Site number
##                'ward' - Ward ID
##
##              OPTIONAL:
##                'hold_bed' - Flag (Y/N) to mark old location as held
##                'return'   - Flag (Y/N) to mark return to old location
##                'start'    - The operation used to place a patient in place
##                             of the 'oldbed' info
##
## Returns: undef on success or a message on error
sub transfer_patient {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $db = IBEX::DB->allocate();
  $db->execute('BEGIN TRANSACTION');

  ## Get department info
  my $dept_info = IBEX::Department::get_dept({'site' => $arg{'site'}, 'dept' => $arg{'dept'}});

  ## Get current patient information
  $arg{'user'} = $IBEX::AUTH::USER unless $arg{'user'};
  my $sql = 'SELECT * FROM pat WHERE ibex=? AND site=?';
  my $old_pat_info = $db->select_row($sql, $arg{'ibex'}, $arg{'site'});
  my %new_pat_info = %{$old_pat_info};

  my $update;
  my $date = IBEX::Time::timestamp_no_seconds();
  if ($arg{'hold_bed'} eq 'Y') {
    ## Cannot transfer to hold area if already there
    my $occupied = get_occupied_beds_areas({'site' => $arg{'site'}, 'ibex' => $arg{'ibex'}});
    my $dept_ward_bed = join('|', @arg{'dept','ward','bed'});
    if (exists $occupied->{$dept_ward_bed}) {
      $db->execute('ROLLBACK');
      return "This patient is already in $arg{'ward'}.";
    }

    ## Update pat table setting the patient's ward2 field indicating that they are in a holding area
    $update = 'UPDATE pat SET ward2=? WHERE site=? AND ibex=?';
    $db->execute($update, @arg{'ward', 'site', 'ibex'});
    $new_pat_info{'ward2'} = $arg{'ward'};
    @new_pat_info{'dept','ward','bed'} = @arg{'dept','ward','bed'}; # So that add_transaction below shows patient as being moved to a holding area rather than the the bed they're already in
  } elsif ($arg{'return'} eq 'Y') {
    ## Update pat table clearing the patient's ward2 field indicating that they have returned to the bed or area
    $update = 'UPDATE pat SET ward2=? WHERE site=? AND ibex=?';
    $db->execute($update, '', @arg{'site', 'ibex'});
    $new_pat_info{'ward2'} = '';
  } else {
    my $now = time;
    my $deptdate;
    if ($arg{'dept'} ne $old_pat_info->{'dept'}) {
      $deptdate = ", deptdate = '$date'";
    }

    if ($arg{'org'}->{'gottriadt'} eq 'Y') {
      my $A02file = $arg{'org'}->{'root'} . 'link\\tri\\A02' . $arg{'ibex'} . '.txt';
      my $msg = "$arg{'user'}|$old_pat_info->{'dept'}^$old_pat_info->{'ward'}^$old_pat_info->{'bed'}|$arg{'dept'}^$arg{'ward'}^$arg{'bed'}|\n";

      open my $tx, '>>', $A02file;
      print $tx $msg;
      close $tx;

      $A02file = $arg{'org'}->{'root'} . 'link\\tri\\88_' . $arg{'ibex'};
      open $tx, '>>', $A02file;
      print $tx $msg;
      close $tx;
    }

    ## Make sure new location is still valid
    my $loc_arg = {
      'site'   => $arg{'site'},
      'dept'   => $arg{'dept'},
      'ward'   => $arg{'ward'},
      'status' => IBEX::Ward::ACTIVE(),
    };
    if ($arg{'bed'} =~ /\S/) {
      $loc_arg->{'bed'} = $arg{'bed'};
      $loc_arg->{'status'} = EMPTY();
      my $key = join('|', @{$loc_arg}{'dept','ward','bed'});
      my $location = get_bed($loc_arg);
      if ($location->{$key}->{'bed'} ne $arg{'bed'}) {
        $db->execute('ROLLBACK');        
        return "This bed ($dept_info->{$arg{'dept'}}->{'name'} - $arg{'ward'} - $arg{'bed'}) is not available.";
      }

      if ($arg{'share'} ne 'Y') {
        my $occupied = get_occupied_beds_areas(\%arg);
        my $dept_ward_bed = join('|', @arg{'dept','ward','bed'});      
        if (exists $occupied->{$dept_ward_bed} && @{$occupied->{$dept_ward_bed}} > 0) {
          $db->execute('ROLLBACK');        
          return "This bed ($dept_info->{$arg{'dept'}}->{'name'} - $arg{'ward'} - $arg{'bed'}) is already occupied.";
        }
      }
    } else {
      $loc_arg->{'status'} = [IBEX::Ward::ACTIVE(), IBEX::Ward::DEFAULT()];
      my $location = IBEX::Ward::get_ward($loc_arg);
      my $dept_ward = join('|', @arg{'dept','ward'});
      if ($location->{$dept_ward}->{'ward'} ne $arg{'ward'}) {
        $db->execute('ROLLBACK');        
        return "$dept_info->{$arg{'dept'}}->{'name'} - $arg{'ward'} is not a valid location.";
      }
    }

    ## Update pat table with new location of patient and clear out the patient's ward2 field
    ## if patient was in holding area before transfer
    @new_pat_info{'dept','ward','bed','roomtimer'} = (@arg{'dept','ward', 'bed'}, $now);
    $new_pat_info{'deptdate'} = $date if $deptdate;
    $update =
      "UPDATE pat SET dept=?, ward=?, bed=?, ward2=?, roomtimer=?$deptdate WHERE site=? AND ibex=?";
    if ($arg{'bed'} =~ /\S/) {
      $db->execute($update, @arg{'dept', 'ward', 'bed'}, '', $now, @arg{'site', 'ibex'});
    } else {
      $db->execute($update, @arg{'dept', 'ward'}, '', '', $now, @arg{'site', 'ibex'});
      $new_pat_info{'bed'} = '';
    }
  }

  IBEX::Department::_error_check($db, $update, 1);

  ## Patient is being assigned to a bed for the first time
  my $losecs;
  if ($old_pat_info->{'bed'} !~ /\S/ && $new_pat_info{'bed'} =~ /\S/ && $arg{'return'} ne 'Y') {
    my $trx_select = 'SELECT ibex FROM trx WHERE ibex=? AND site=? AND type=? AND service=?';
    my $exist_trx_entry = $db->select_row($trx_select, @arg{'ibex', 'site'}, 'S', '10')->{'ibex'};

    if (!$exist_trx_entry) {
      $losecs = IBEX::Transaction::add_transaction(
        $db,
        $arg{'site'},
        $arg{'ibex'},
        $arg{'user'},
        \%new_pat_info,
        {
          'name'     => 'Time to Bed',
          'service'  => 10,
          'type'     => 'S',
          'mins'     => IBEX::Time::diff_minutes($arg{'ibex'}),
          'trxdate'  => $arg{'ibex'},
          'thrudate' => $date,
        },
        {
          'yesroll' => 1,
          'nowlr'   => 1,
          'losecs'  => $losecs,
        }
      );

      unless ($losecs) {
        return 'Transaction for "Time to Bed" was not able to be recorded!';
      }
    }
  }

  if ($arg{'hold_bed'} ne 'Y') {
    my $ward = $old_pat_info->{'ward'};
    my $bed  = $old_pat_info->{'bed'};

    if ($arg{'return'} eq 'Y') {
      $ward = $new_pat_info{'ward2'};
      $bed  = '';
    }

    my $trx_select = 'SELECT trxdate,losecs FROM trx
                          WHERE ibex=? AND type=? AND thrudate=? AND site=? AND dept=? AND ward=? AND bed=?';
    my $trxdate_losecs =
      $db->select_row($trx_select, $arg{'ibex'}, 'B', ' ', $arg{'site'}, $old_pat_info->{'dept'}, $ward, $bed);

    if ($trxdate_losecs->{'trxdate'} =~ /\S/) {
      my $trxmins = IBEX::Time::diff_minutes($trxdate_losecs->{'trxdate'}, $date);
      my $update = 'UPDATE trx SET mins=?, thrudate=? WHERE ibex=? AND site=? AND losecs=?';
      $db->execute($update, $trxmins, $date, @arg{'ibex', 'site'}, $trxdate_losecs->{'losecs'});

      IBEX::Department::_error_check($db, $update, 1);
    }
  }

  ## Patient is transferring to a new bed or area
  if ($arg{'return'} ne 'Y') {
    my $trx_name = 'Transfer to ';
    $trx_name .= "$dept_info->{$arg{'dept'}}->{'name'} - $arg{'ward'} $arg{'bed'}";

    my $losecs = IBEX::Transaction::add_transaction(
      $db,
      $arg{'site'},
      $arg{'ibex'},
      $arg{'user'},
      \%new_pat_info,
      {               # transaction info hash
        name    => $trx_name,
        service => 20,
        type    => 'B'
      },
      {               # optional hash
        yesroll => 1,    # Rollback on failure
        nowlr   => 1,    # Don' t die on error;
      }
    );

    unless ($losecs) {
      $db->execute('ROLLBACK');
      return "Transaction for '$trx_name' was not able to be recorded!";
    }
  }

  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  update_bed
##
## Purpose: Updated bed information
##
## Params:  0 - hash or hash reference of bed information with the following:
##              REQUIRED:
##                'bed'  - Bed name
##                'dept' - Department ID
##                'site' - Site number
##                'ward' - Ward ID
##
##              OPTIONAL:
##                'new_comment' - New comment
##                'new_monitor' - New monitor value
##                'new_status'  - New status, a constant from this package
##                'new_url'     - New URL
##
## Returns: 1 on success, undef on error
sub update_bed {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my %updates;
  foreach ('status', 'monitor', 'url', 'comment') {
    next unless exists $arg{"new_$_"};
    $updates{$_} = $arg{"new_$_"}; 
  }
  return unless %updates;
  
  $updates{'date_change'} = IBEX::Time::timestamp_no_seconds();
  $updates{'user_change'} = $arg{'user'} ? $arg{'user'} : $IBEX::AUTH::USER;
  
  my @params = values %updates;
  my $update = 'UPDATE bed SET ' . join(',', map { "$_=?" } keys %updates) . ' WHERE site=? AND bed=? AND ward=? AND dept=?';
  push(@params, @arg{'site','bed','ward','dept'});

  my $db = IBEX::DB->allocate();
  $db->execute('BEGIN TRANSACTION');  
  $db->execute($update, @params);
  IBEX::Department::_error_check($db, $update, 1);

  unless(exists $arg{'gotextel'}) {
    $arg{'gotextel'} = $db->select_row('SELECT gotextel FROM org WHERE site=?', $arg{'site'})->{'gotextel'};
  }
  if ($arg{'gotextel'} eq 'Y' && exists $arg{'new_status'}) {
    my $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, type, time, change) VALUES (?, ?, ?, ?, ?, ?, ?)';
    my @params = (@arg{'site', 'dept', 'ward', 'bed'}, 'B', IBEX::Time::sql_datetime());
    push(@params, ($arg{'new_status'} ne INACTIVE ? 'D' : 'I')); # TODO: CHECK THIS, IT MAY NOT BE CORRECT
    $db->execute($insert, @params);    
    IBEX::Department::_error_check($db, $insert, 1);
  }
  $db->execute('COMMIT TRANSACTION');

  return 1;
}

## Method:  _add_params_to_sql
##
## Purpose: Spin through an arguments hashref and modify provided SQL to
##          include arguments if necessary, adding values to a parameters
##          list
##
## Params:  0 - SQL statement scalar
##          1 - Reference to a hash of arguments and their values
##          2 - Reference to a list of argument names to check
##
## Returns: A list with the new SQL statement in the first position, and 
##          the parameters for the statement in the remaining positions
sub _add_params_to_sql {
  my ($sql, $args, $names) = @_;
  
  my @params;
  foreach (@{$names}) {
    next unless $args->{$_} =~ /\S/;
    $sql .= " AND $_=?";
    push(@params, $args->{$_});
  }
  
  return ($sql, @params);   
}

## Method:  _bed_exists
##
## Purpose: Determine if a certain bed already exists in the system
##
## Params:  0 - DB handle
##          1 - Site number
##          2 - Department ID
##          3 - Ward ID
##          4 - Bed name
##
## Returns: Error message if bed is found in the system, otherwise undef
sub _bed_exists {
  my ($db, $site, $dept, $ward, $bed)  = @_;

  my $sql = 'SELECT COUNT(bed_id) AS cnt FROM bed WHERE site=? AND bed=? AND ward=? AND dept=?';
  if($db->select_row($sql, $site, $bed, $ward, $dept)->{'cnt'}) {
    return "Bed $bed already exists in this area";
  }
  
  return;
}

1;
