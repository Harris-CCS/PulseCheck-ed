use strict;

## Package - IBEX::Drug::Rx
##
## Purpose - Creates an object to get prescription-specific information, either for a patient
##             or for (object-oriented) or not (simple method calls)
##
## Methods - _get_org_value        - Returns the value of the column in the org table, caching looked-up values
##           _get_rx               - Returns a list of the patient's prescriptions
##           _get_schedule         - Returns a hash reference to idx id/names for the patient's prescription schedules
##           _get_unit             - Returns the unit description for a given unit id
##           get_rx_printout       - Returns a list of the Prescriptions, ready for printing
##           get_schedule_from_ids - Returns a hash reference to idx id/names for prescription schedules
##           new                   - Creates a new IBEX::Drug::Rx object
##
## Tests - None
package IBEX::Drug::Rx;

use IBEX::DB;
use constant ESC => chr( 27 );

## Method - new
##
## Purpose - Creates a new IBEX::Drug::Rx object
##
## Parameters - 0 - a hash with the following keys
##                db  - database handle
##                site - patient's site
##                ibex - patient's ibex number
##                org  - an IBEX::Org object or a hash or org data
##
## Returns - A reference to an IBEX::Drug::Rx object
sub new {
  my $class = shift;
  my $opts = shift;  
  
  return unless $opts->{'db'} and $opts->{'site'} =~ /^\d{1,3}$/ and $opts->{'ibex'} =~ /^\d{14}$/;

  my $self = {};
  bless $self, $class;

  $self->{'db'}                         = $opts->{'db'};  
  $self->{'site'}                       = $opts->{'site'};
  $self->{'patient'}->{'ibex'}          = $opts->{'ibex'};
  $self->{'patient'}->{'prescriptions'} = $self->_get_rx();
  
  if (ref $opts->{'org'} ne 'IBEX::Org') {
    require IBEX::Org;
    if (!$opts->{'org'}) {
      $self->{'org'} = IBEX::Org->new($opts->{'site'});
    }
    else {
      $self->{'org'} = IBEX::Org->new($opts->{'org'}); 
    }
  }
  else {
    $self->{'org'} = $opts->{'org'}; 
  }

  return $self;
}

## Method - _get_rx
##
## Purpose - Returns a list of the patient's prescriptions
##
## Parameters - none, only uses the object
##
## Returns - a reference to an array of hash references with basic information on the patient's prescriptions
sub _get_rx {
  my $self = shift;

  my %prescriptions;
  my $prescription_count = 0;
  my $sql = 'SELECT * FROM rx WHERE ibex=? AND site=? AND status<>?';
  while (my $res = $self->{'db'}->select_rows($sql, $self->{'patient'}->{'ibex'}, $self->{'site'}, 'I')) {
    my $route = substr($res->{'name'}, rindex($res->{'name'}, ':') + 2);
    push @{$prescriptions{$res->{'pharmacy'}}}, {
      'name'          => $res->{'name'},
      'dispense'      => $res->{'dispense'} !~ /\S/ ? '*' : $res->{'dispense'},
      'quantity'      => $res->{'dose'} !~ /\S/ ? '*' : $res->{'dose'},
      'unit'          => $res->{'unit'} !~ /\S/ ? '*' : $res->{'unit'},
      'route'         => $route !~ /\S/ ? '*' : $route,
      'schedule'      => $res->{'schedule'},
      'dispense_unit' => $res->{'dispense_unit'},
    };    ##use an array to keep order
    $prescription_count++;
  }
  $self->{'prescription_count'} = $prescription_count;
  return \%prescriptions;
}

## Method - _get_org_value
##
## Purpose - Returns the value of the column in the org table
##
## Parameters - 0 - the name of the org column to look up
##
## Returns - the value of the column from the org table
##
## Note - values are cached, so if it already looked up a value, it will use that one
sub _get_org_value {
  my $self         = shift;
  my $value_to_get = shift;

  ##if we know the value already, return it.  Otherwise, look it up and store it so we can have it for later.
  if ( $self->{ 'org' }{ $value_to_get } ) {
    return $self->{ 'org' }{ $value_to_get };
  }
  else {
    my $orgval =
      $self->{ 'db' }->select_row(
          "select $value_to_get from org where site = $self->{'site'}" )
      ->{ $value_to_get };
    $self->{ 'org' }{ $value_to_get } = $orgval;
    return $orgval;
  }
}

## Method - get_count
##
## Purpose - Returns the number of prescriptions for the patient
##
## Parameters - None
##
## Returns - the total number of prescriptions for the patient
sub get_count {
  my $self = shift;
  return $self->{'prescription_count'};
}

## Method - get_rx_print_out
##
## Purpose - Returns a list of the lines of the patient's prescriptions print out
##
## Parameters - none, only uses the object
##
## Returns - a reference to an array of the patient's prescriptions, formatted for printing
sub get_rx_print_out {
  my $self = shift;

  my $schedule = $self->_get_schedule();
  my @rxlist;

  my %pharmacy_location = (
    '' => {'Name' => 'Printed'},
  );

  ## We'll loop through the pharmacies to do a search for each.
  ## Kind of anticipating they won't have many (1 or 2ish), so don't need to worry 
  ## for the performance
  my @pharmacy_list = map { {'rcopia' => $_, 'org' => $self->{'org'}} } grep { /\S/ } keys %{$self->{'patient'}->{'prescriptions'}};
  if (@pharmacy_list) {
    require IBEX::WS::ERx;
    foreach my $pharmacy (@pharmacy_list) {
      my $erx = IBEX::WS::ERx->new($self->{'db'}, $pharmacy);
  
      my $response = $erx->send_command('search_pharmacy');
      if ($response->{'PharmacyList'}) {
        $pharmacy_location{$pharmacy->{'rcopia'}} = $response->{'PharmacyList'}->{'Pharmacy'}->[0];## sending an Rcopia ID will get one result
      }
    }
  }
  
  foreach my $pharm (keys %{$self->{'patient'}->{'prescriptions'}}) {
    my $pharm_data = $pharmacy_location{$pharm};
    push @rxlist, ESC . '(f3', $pharm_data->{'Name'} . ' (' . scalar(@{$self->{'patient'}->{'prescriptions'}->{$pharm}}) . ')';
    if ($pharm_data->{'RcopiaID'}) {
      push @rxlist, $pharm_data->{'Phone'}, $pharm_data->{'Address1'};
      if ($pharm_data->{'Address2'} =~ /\S/) {
        push @rxlist, $pharm_data->{'Address2'};
      }
      if ($pharm_data->{'CrossStreet'} =~ /\S/) {
        push @rxlist, $pharm_data->{'CrossStreet'}; 
      }
      push @rxlist, $pharm_data->{'City'} . ', ' . $pharm_data->{'State'};
    }
    push @rxlist, '';
    
    foreach my $rx (@{$self->{'patient'}->{'prescriptions'}->{$pharm}}) {
      my $rxnameline = '  ' . $rx->{'name'};
      my $rxinfoline = "      Quantity: $rx->{'quantity'}, Unit: ";
      $rxinfoline .= $self->_get_unit( $rx->{ 'unit' } ) . ", Route: ";
      $rxinfoline .= $rx->{ 'route' } . ", Schedule: ";
      $rxinfoline .= exists $schedule->{ $rx->{ 'schedule' } }
        ? # Attach schedule - if the schedule is not in idx table then use it for schedule
        $schedule->{ $rx->{ 'schedule' } }
        : $rx->{ 'schedule' };
      $rxinfoline .= ", Dispense: $rx->{'dispense'}" 
        . ($rx->{'dispense_unit'} =~ /\S/ ? ' Unit: ' .  $self->_get_unit($rx->{'dispense_unit'}) : '');
      push @rxlist, ESC . '(f3', $rxnameline, $rxinfoline, '';
    }
  }
  return \@rxlist;
}

## Method - _get_schedule
##
## Purpose - get only the schedules for the patient's prescriptions, instead of all of the schedules stored in idx
##
## Parameters - none, only uses the object
##
## Returns - a reference to a hash with schedule (idx.id) => idx.name
sub _get_schedule {
  my $self = shift;
  my @schedules;
  foreach my $rx (values %{$self->{'patient'}->{'prescriptions'}}) {
    push @schedules, map { $_->{ 'schedule' } } @{$rx};
  }
  return get_schedule_from_ids(
    $self->{ 'db' },
    $self->_get_org_value('tidcs'),    
    \@schedules,
  );
}

## Method - get_schedule_from_ids
##
## Purpose - get the display values of schedules from the idx table
##
## Parameters - 0 - a database handle
##              1 - the tidcs site
##              2 - (optional) a reference to an array of schedule ids
##
## Returns - a reference to a hash with schedule (idx.id) => idx.name
sub get_schedule_from_ids {
  my ( $db, $tidcs_site, $ids ) = @_;

  return unless ref( $db ) eq 'IBEX::DB' and $tidcs_site =~ /^\d{1,3}$/;

  my (%schedule, $idlistwhere);
  if (ref $ids eq ref [] && @{$ids}) {
    $idlistwhere = ' and id in (' . ( join ',', map { "'$_'" } @{ $ids } ) . ')';
  }

  my $sql = "select id, name from idx where site = $tidcs_site and type='S'$idlistwhere";
  while ( my $res = $db->select_rows( $sql ) ) {
    $schedule{ $res->{ 'id' } } = $res->{ 'name' };
  }
  return \%schedule;
}

## Method - _get_unit
##
## Purpose - get the printable unit description for a provided unit id (idx.type='BE', misc column)
##
## Parameters - 0 - unit id
##
## Returns - The unit description or the provided unit id if the description is not found
sub _get_unit {
  my ( $self, $unit_id ) = @_;

  my $medunitcs_site = $self->_get_org_value( 'medunitcs' );
  my $res = $self->{ 'db' }->select_row("SELECT misc,name FROM idx WHERE type=? AND site=? AND id=?", 'BE', $medunitcs_site, $unit_id);

  return $res->{'misc'} =~ /\S/ ? $res->{'misc'} : $res->{'name'} =~ /\S/ ? $res->{'name'} : $unit_id;
}

1;
