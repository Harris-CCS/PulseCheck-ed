use strict;

## Package: IBEX::AlgMed::Allergies
##
## Purpose: Deal with patient allergies
##
## Methods: new
##          get_patient_allergies
##          get_patient_hie_allergies
##          medrec_update_allergies
##          _allergy_key
##          _copy_previous_visit_allergies
##          _remove_previous_visit_allergies
##          _set_patient_allergies
##          _set_patient_hie_allergies
##
## Tests: IBEX_AlgMed_Allergies.t

package IBEX::AlgMed::Allergies;

use base 'IBEX::AlgMed';
use IBEX::OrgOptions;
use IBEX::DrugDB;

#===============================================================================
#
# Method - new
#
# Purpose - creates the IBEX::AlgMed::Allergies object
#
# Parameters - 0 - class name
#              1 - hash reference
#                  {
#                    ibex => ibex number,
#                    site => site id,
#                    org  => reference to org table
#                    drs  => reference to drs table
#                    order_by_alg => "field1 ASC or DESC, field2 ASC" opitonal
#                    order_by_hie_alg => "field1 ASC or DESC, field2 ASC" opitonal
#                  }
#
# Returns - a reference to the IBEX::AlgMed::Allergies object
#
##===============================================================================
sub new {
  my ($class, $input_hash) = @_;
  return undef if ref $input_hash ne ref {};

  $input_hash->{'target'} = 'A';
  my $self = $class->SUPER::new($input_hash);

  ## collect patient's alergies
  if (exists $input_hash->{'order_by_alg'}) {
    $self->_set_patient_allergies($input_hash->{'order_by_alg'});
  } else {
    $self->_set_patient_allergies();
  }

  ## collect patient's HIE information
  if (exists $input_hash->{'order_by_hie_alg'}) {
    $self->_set_patient_hie_allergies($input_hash->{'order_by_hie_alg'});
  } else {
    $self->_set_patient_hie_allergies();
  }

  return $self;
}

#===============================================================================
#
# Method - get_patient_allergies
#
# Purpose - returns the patient's allergies
#
# Parameters - 0 - reference to IBEX::AlgMed::Allergies object
#              1 - array reference of array references of statuses to be returned (optional)
#                  example: [['A'], ['I']] makes all active allergies to be listed
#                           together and all inactive allergies to be listed together
#                           and all remaining put in a list
#
# Returns - no parameters - array reference containing a hash reference of
#                           allergies from the alg table
#           optional parameter - array reference of array reference containing
#                                a hash reference of allergies from the alg table
#           undef - failure
#
#===============================================================================
sub get_patient_allergies {
  my ($self, $arrange) = @_;

  if ($arrange) {
    if (ref $arrange ne ref []) {
      $self->_add_error(undef, 'Invalid arguments: $arrange is not an array reference');
      return {};
    }

    return $self->_sort_statuses($arrange, 'alg');
  }

  return $self->{'alg'};
}

#===============================================================================
#
# Method - get_patient_hie_allergies
#
# Purpose - returns the patient's HIE allergies
#
# Parameters - 0 - reference to IBEX::AlgMed::Allergies object
#              1 - array reference of array references of statuses to be returned
#                  example: [['A', 'N'], ['H']] makes all active and new allergies
#                           to be listed together and all held allergies to be listed
#                           together and all remaining put in a list
#
# Returns - no parameters - array reference containing a hash reference of
#                           allergies from the hie_alg table
#           optional parameter - array reference of array reference containing
#                                a hash reference of allergies from the hie_alg table
#           undef - failure
#
#===============================================================================
sub get_patient_hie_allergies {
  my ($self, $arrange) = @_;

  if ($arrange) {
    if (ref $arrange ne ref []) {
      $self->_add_error(undef, 'Invalid arguments: $arrange is not an array reference');
      return {};
    }

    return $self->_sort_statuses($arrange, 'hie_alg');
  }

  return $self->{'hie_alg'};
}

# Method:  medrec_update_allergies
#
# Purpose: When a medical record number changes, change a patient's active/
#          unconfirmed allergies appropriately.
#
# Params:  0: Arguments hash/hash ref
#             'user':   User number
#             'site':   Site number
#             'ibex':   Patient's ibex number
#             'medrec': Patient's medical record number
#             'oldmedrec': Patient's old medical record number
#             'db':     Optional IBEX::DB object
#
# Returns: 1
sub medrec_update_allergies {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  my %args = (ref($_[0]) eq ref {}) ? %{ $_[0] } : @_;

  $args{'db'} = IBEX::AlgMed::_get_db($args{'db'});

  $args{'org'} = $args{'db'}->select_row("SELECT * FROM org WHERE site=?", $args{'site'});
  $args{'org_opts'} = IBEX::OrgOptions->new($args{'org'}->{'opts'});

  # If a medical record number is provided, first remove previous visit
  # allergies from the patient, then copy the active/unconfirmed allergies
  # from the previous visit.
  #
  # If a medical record number is not provided, just remove the previous visit
  # allergies from the patient.
  _remove_previous_visit_allergies(\%args);
  _copy_previous_visit_allergies(\%args);

  return 1;
}

# Method:  _allergy_key
#
# Purpose: Determine an allergy identification key used to filter out
#          duplicate instances of the same allergy\\
#
# Params:  0: Allergy information hashref.
#
# Returns: Generated key.
sub _allergy_key {
  my $alg = shift;

  return lc(join('|', @{$alg}{'class','cat','alg_drug_id','parent_id','name'}));
}

# Method:  _copy_previous_visit_allergies
#
# Purpose: Copy previous visit allergies to a particular patient visit.
#
# Params:  0: Arguments hash ref.  See medrec_update_allergies for key/value
#             descriptions.
#
# Returns: 1 for success
sub _copy_previous_visit_allergies {
  my $args = shift;

  # Do nothing unless we received a medical record number and a site
  return unless $args->{'medrec'} =~ /\S/ && $args->{'site'} =~ /\S/;

  $args->{'db'} = IBEX::AlgMed::_get_db( $args->{'db'} );

  my $most_recent_visit = IBEX::AlgMed::most_recent_visit( $args->{'db'}, $args->{'site'}, $args->{'medrec'} );

  # Do nothing unless operating on the patient's most recent visit
  return unless $args->{'ibex'} eq $most_recent_visit;

  my $hx_pc_confirmed = ( $args->{'org_opts'}->get_option( IBEX::OrgOptions::PC_CONFIRMED_HX_ALG() ) eq IBEX::OrgOptions::YES() );

  # Previous visit will always be in Archive.
  my $previous_visit = $args->{'db'}->select_row( "SELECT TOP 1 ibex FROM hst WHERE medrec=? AND site=? AND ibex<? ORDER BY ibex DESC",
                                                $args->{'medrec'}, $args->{'site'}, $args->{'ibex'} )->{'ibex'};
  return unless $previous_visit =~ /\S/;

  # First determine which confirmed allergies are already on the patient
  my ( %seen, @temp_allergies, @copy_allergies );
  my $sql = "SELECT * FROM alg WHERE site=? AND type=? AND ( ( ibex=? AND actionstatus=? ) OR ( ibex=? AND actionstatus<>? ) ) ORDER BY actionstatus";
  while ( my $res = $args->{'db'}->select_rows( $sql, $args->{'site'}, IBEX::AlgMed::ALLERGIES(), $args->{'ibex'}, IBEX::AlgMed::CONFIRMED(), $previous_visit, IBEX::AlgMed::REJECTED() ) ) {
    if ( $res->{'ibex'} eq $args->{'ibex'} ) {
      $seen{_allergy_key($res)} = 1;
    } else {
      push @temp_allergies, $res;
    }
  }

  # Now determine which allergies are going to be added.  Ordering by
  # actionstatus so that confirmed allergies are used first.
  for my $res ( @temp_allergies ) {
    next if $seen{_allergy_key($res)}++;

    $res->{'previous_visit_num'} = $res->{'num'};
    delete $res->{'num'};
    $res->{'actionstatus'} = IBEX::AlgMed::UNCONFIRMED();
    $res->{'ibex'}         = $args->{'ibex'};

    push( @copy_allergies, $res );
  }

  # If treating HX PulseCheck allergies as confirmed, write these additions to
  # the chart
  if ($hx_pc_confirmed) {
    require IBEX::Time;
    my %nums;
    my $SYSDATE = IBEX::Time::timestamp();

    # Module to generate XML for trigger file
    require IBEX::AlgMed::XML;
    my $trigger_xml = IBEX::AlgMed::XML->new(db => $args->{'db'}, 'site' => $args->{'site'});

    foreach (@copy_allergies) {
      my %store;
      $_->{'actionstatus'}   = IBEX::AlgMed::CONFIRMED();
      $_->{'write_to_chart'} = 1;
      $_->{'newmedrec'}      = $args->{'medrec'};
      $_->{'oldmedrec'}      = $args->{'oldmedrec'};
      $_->{'store'}          = \%store;
      IBEX::AlgMed::enter_alg_info( IBEX::AlgMed::ALLERGIES(), $args->{'ibex'}, $args->{'site'}, undef, $_, $args->{'org'} );
      foreach my $new_entry (keys %store) {
        $nums{$new_entry} = join('|', $new_entry, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CONFIRMED, 0, $SYSDATE, $trigger_xml->generate_xml($new_entry, $args->{'site'}, IBEX::AlgMed::CONFIRMED, $args->{'org'}));
      }
    }

    IBEX::AlgMed::update_queue_file($args->{'org'}, $args->{'ibex'}, \%nums );

    # Otherwise just put them in the database - when the user confirms them they
    # will write to the chart.
  } else {
    foreach (@copy_allergies) {
      $_->{'usr'} = 0;
      $_->{'usrchg'} = 0;
      $_->{'dateadd'} = '';
      $_->{'datechg'} = '';
      $_->{'unconfirmed'} = 1;
      IBEX::AlgMed::enter_alg_info( IBEX::AlgMed::ALLERGIES(), $args->{'ibex'}, $args->{'site'}, undef, $_, $args->{'org'} );
    }
  }

  return 1;
}

# Method:  _remove_previous_visit_allergies
#
# Purpose: Remove allergies determined to be copied to the patient from a
#          previous visit.  Typically done when a patient's medical record
#          number changes.
#
# Params:  0: Arguments hash ref.  See medrec_update_allergies for key/value
#             descriptions.
#
# Returns: 1 for success
sub _remove_previous_visit_allergies {
  my $args = shift;

  # Do nothing unless we received an ibex number and a site
  return unless $args->{'ibex'} =~ /\S/ && $args->{'site'} =~ /\S/;

  $args->{'db'} = IBEX::AlgMed::_get_db($args->{'db'});

  my $hx_pc_confirmed  = ( $args->{'org_opts'}->get_option( IBEX::OrgOptions::PC_CONFIRMED_HX_ALG() )  eq IBEX::OrgOptions::YES() );
  my $hx_adt_confirmed = ( $args->{'org_opts'}->get_option( IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG() ) eq IBEX::OrgOptions::YES() );

  # If the site is treating historical allergies as confirmed, remove the active,
  # confirmed allergies on this patient that were entered by user 0 and have not
  # been changed by a non-zero user since their initial entry.
  my @previous_value;
  if ( $hx_pc_confirmed || $hx_adt_confirmed ) {
    my @remove_alg;
    my $sql = "SELECT num,name FROM alg WHERE ibex=? AND site=? AND type=? AND actionstatus=? AND usr=? AND usrchg=?";
    while ( my $res = $args->{'db'}->select_rows( $sql, $args->{'ibex'}, $args->{'site'}, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CONFIRMED(), 0, 0 ) ) {
      push( @remove_alg, $res );
    }

    foreach (@remove_alg) {
      IBEX::AlgMed::activate_inactivate_alg_med(
        'num'        => $_->{'num'},
        'db'         => $args->{'db'},
        'ibex'       => $args->{'ibex'},
        'site'       => $args->{'site'},
        'org'        => $args->{'org'},
        'type'       => IBEX::AlgMed::ALLERGIES(),
        'new_status' => IBEX::AlgMed::INACTIVATE(),
        'user'       => 0,
        'reason'     => '',
        'delete'     => 1,
        'newmedrec'  => $args->{'medrec'},
        'oldmedrec'  => $args->{'oldmedrec'}
      );
    }
  }

  # Just delete any remaining unconfirmed allergies from the alg table.
  my $sql = "DELETE FROM alg WHERE ibex=? AND site=? AND type=? AND actionstatus=?";
  $args->{'db'}->execute( $sql, $args->{'ibex'}, $args->{'site'}, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::UNCONFIRMED() );

  return 1;
}

#===============================================================================
#
# Method - _set_patient_allergies
#
# Purpose - collects the patient's allergies
#
# Parameters - 0 - reference to IBEX::AlgMed::Allergies object
#              1 - order by phrase (example: 'name ASC, dateadd DESC') optional
#
# Returns - N/A
#
#===============================================================================
sub _set_patient_allergies {
  my ($self, $order_by) = @_;
  $order_by = "ORDER BY $order_by" if $order_by;

  my $ibex = $self->get_ibex();
  my $sql_alg = "SELECT * FROM alg WHERE site = ? AND ibex = ? AND type = ?";
  $sql_alg .= " $order_by" if $order_by;
  while (my $alg_ref = $self->{'db'}->select_rows($sql_alg, $self->{'site'}, $ibex, 'A')) {
    $alg_ref->{'table'} = 'alg';
    $alg_ref->{'data_source'} = $alg_ref->{'provider'};
    $alg_ref->{'provider'}    = 'ED PulseCheck' if $alg_ref->{'data_source'} eq IBEX::AlgMed::PULSECHECK_SOURCE();;
    push @{ $self->{ $alg_ref->{'table'} } }, $alg_ref;
  }

  return;
}

#===============================================================================
#
# Method - _set_patient_hie_allergies
#
# Purpose - collects the patient's HIE allergies
#
# Parameters - 0 - reference to IBEX::AlgMed::Allergies object
#              1 - order by phrase (example: 'name ASC, statusdt DESC') optional
#
# Returns - N/A
#
#===============================================================================
sub _set_patient_hie_allergies {
  my ($self, $order_by) = @_;
  $order_by = "ORDER BY $order_by" if $order_by;

  $self->{'hie_alg'} = [];
  return if ($self->{'person'} !~ /\S/ || $self->{'acctnum'} !~ /\S/);

  my @hie_status_list;
  my $sql_hie_alg = "SELECT * FROM hie_alg WHERE person = ? AND acctnum = ? AND site = ?";
  $sql_hie_alg .= " $order_by" if $order_by;
  while (my $hie_alg = $self->{'db'}->select_rows($sql_hie_alg, $self->{'person'}, $self->{'acctnum'}, $self->{'site'})) {
    $hie_alg->{'table'}       = 'hie_alg';
    $hie_alg->{'type'}        = IBEX::AlgMed::ALLERGIES();
    $hie_alg->{'data_source'} = $hie_alg->{'provider'} = IBEX::AlgMed::EXTERNAL_SOURCE();

    $hie_alg->{'hie_num'} = $hie_alg->{'num'};
    delete $hie_alg->{'num'};

    $hie_alg->{'cmt'} = $hie_alg->{'comment'};
    delete $hie_alg->{'comment'};

    $hie_alg->{'reaction'}      = $hie_alg->{'sensitive'};
    $hie_alg->{'reaction_text'} = $hie_alg->{'sensitive_desc'};
    $hie_alg->{'severity_text'} = $hie_alg->{'severity_desc'};

    push @{ $self->{'hie_alg'} }, $hie_alg;
  }

  return;
}

1;
