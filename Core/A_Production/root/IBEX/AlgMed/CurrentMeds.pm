use strict;

## Package: IBEX::AlgMed::CurrentMeds
##
## Purpose: Handles operations associated with current medications.
##
## Methods: new
##          get_drug_xref
##          get_patient_erx_history
##          get_patient_hie_meds
##          get_patient_meds
##          get_previous_visit_prescriptions
##          medrec_update_meds
##          _get_patient_meds
##          _set_patient_hie_meds
##          _set_patient_meds
##          _use_previous_visit_info
##
## Tests:   IBEX_AlgMed_CurrentMeds.t
package IBEX::AlgMed::CurrentMeds;
use base 'IBEX::AlgMed';
use IBEX::OrgOptions;
use IBEX::DrugDB;

use constant {
  ACTIVE_STATUS         => 'A',
  ALL_VISITS            => 'av',
  INACTIVE_STATUS       => 'I',
  PREVIOUS_VISIT        => 'pv',
  EDIT_MODE             => 'e',
};

sub new {
  my $class = shift;
  my %args  = (ref($_[0]) eq ref {}) ? %{ $_[0] } : @_;

  unless (exists $args{'target'}) {
    $args{'target'} = $class->SUPER::CURRENT_MEDICATIONS();
  }

  return $class->SUPER::new(\%args);
}

sub get_drug_xref {
  my $self = shift;

  return {} unless $self->_use_previous_visit_info();

  if (exists $self->{'drug_xref'}) {
    return $self->{'drug_xref'};
  } else {
    $self->get_previous_visit_prescriptions();
    return $self->{'drug_xref'};
  }
}

sub get_patient_erx_history {
  my $self = shift;
  return [] unless my $rcopia = $self->{'pat'}->{'rcopia'};

  my $drugdb  = IBEX::DrugDB->new();

  my @erx_history;
  for my $info ( $drugdb->get_drug_info_by_rcopia_id( $rcopia ) ) {
    $info->{'ibex'}     = $self->{'pat'}->{'ibex'};
    $info->{'actionstatus'} = IBEX::AlgMed::UNCONFIRMED();
    $info->{'provider'} = 'e-Rx';
    $info->{'type'}     = 'P';
    $info->{'name'}     = $info->{'source_drug_description'} || $info->{'drug_brand'} || $info->{'drug_generic'} || $info->{'md_brand'};
    $info->{'unit'}     = $info->{'dose_unit'};
    $info->{'schedule'} = $info->{'dose_timing'};
    $info->{'doseform'} = ' : ' . ( $info->{'drug_form'}     || $info->{'md_dose'} ) . 
                          ' : ' . ( $info->{'drug_strength'} || $info->{'md_strength'} ) .
                          ' : ' . ( $info->{'drug_route'}    || $info->{'md_route'} );
    push @erx_history, $info;
  }
  return \@erx_history;
}

sub get_patient_hie_meds {
  my ($self, $arrange) = @_;

  return $self->_get_patient_meds($arrange, 'hie_meds');
}

sub get_patient_meds {
  my ($self, $arrange) = @_;

  return $self->_get_patient_meds($arrange, 'meds');
}

# Gather previous Prescription information from the Transaction records
sub get_previous_visit_prescriptions {
  my $self = shift;

  return {} unless $self->_use_previous_visit_info();

  my $drugdb  = IBEX::DrugDB->new();

  unless (exists $self->{'previous_visit_prescriptions'}) {
    $self->{'previous_visit_prescriptions'} = {};
    $self->{'drug_xref'} = {};

		my %lookup_drug_id;
    my $previous_visits = $self->get_ibex_hst();
    my $sql = 'SELECT ibex,usr,sysdate,name,dose,unit,schedule,short_notes,ndc,form_id,drug_id,status FROM rx WHERE site=? AND status=? AND ibex IN (' . join(',', (('?') x @{$previous_visits})) . ')';
    while (my $info = $self->{'db'}->select_rows($sql, $self->{'site'}, ACTIVE_STATUS, @{$previous_visits})) {
      $info->{'provider'} = 'PulseCheck Rx';
      ($info->{'dname'}, $info->{'form'}, $info->{'base_unit'}, $info->{'route'}) = split(/ : /, $info->{'name'});
      $self->{'drug_xref'}->{ $info->{'dname'} } = $info->{'drug_id'};
			$lookup_drug_id{$info->{'dname'}} = 1 unless $info->{'drug_id'};  # drug numbers will be updated next
      push @{ $self->{'previous_visit_prescriptions'}->{$info->{'ibex'}} }, $info;
    }

    # Gather the drug numbers for drugs that did not have one
    if (%lookup_drug_id) {
      for my $res ( $drugdb->get_drug_ids_by_brand( keys %lookup_drug_id ) ) {
        $self->{'drug_xref'}->{ $res->{'brand'} } = $res->{'drug'};
      }
    }
  }

  return $self->{'previous_visit_prescriptions'};
}

# Method:  medrec_update_meds
#
# Purpose: When a medical record number changes, change a patient's active/
#          unconfirmed current meds appropriately.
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
sub medrec_update_meds {
  my $self = shift if ref $_[0] eq __PACKAGE__;
  my %args = (ref($_[0]) eq ref {}) ? %{ $_[0] } : @_;

  $args{'db'} = IBEX::AlgMed::_get_db($args{'db'});

  $args{'org'} = $args{'db'}->select_row("SELECT * FROM org WHERE site=?", $args{'site'});
  $args{'org_opts'} = IBEX::OrgOptions->new($args{'org'}->{'opts'});

  # Now remove previous visit current meds from the patient
  _remove_previous_visit_meds(\%args);

  return 1;
}

sub _get_patient_meds {
  my ($self, $arrange, $table) = @_;

  if ($table eq 'hie_meds') {
    $self->_set_patient_hie_meds() unless exists $self->{$table};
  } elsif ($table eq 'meds') {
    $self->_set_patient_meds() unless exists $self->{$table};
  } else {
    $self->_add_error(undef, "Invalid arguments: table '$table' is not valid");
    return {};
  }

  if ($self->_use_previous_visit_info()) {
    $self->get_previous_visit_prescriptions();
  }

  if ($arrange) {
    if (ref $arrange ne ref []) {
      $self->_add_error(undef, 'Invalid arguments: $arrange is not an array reference');
      return {};
    }

    return $self->_sort_statuses($arrange, $table);
  }

  return $self->{$table};
}

# Method:  _remove_previous_visit_meds
#
# Purpose: Remove current meds determined to be added to the patient from a
#          previous visit by an interface.  Typically done when a patient's
#          medical record number changes.
#
# Params:  0: Arguments hash ref.  See medrec_update_meds for key/value
#             descriptions.
#
# Returns: 1 for success
sub _remove_previous_visit_meds {
  my $args = shift;

  # Do nothing unless we received an ibex number and a site
  return unless $args->{'ibex'} =~ /\S/ && $args->{'site'} =~ /\S/;

  $args->{'db'} = IBEX::AlgMed::_get_db($args->{'db'});

  my $auto_confirm_cms = ($args->{'org_opts'}->is_YES(IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM()));
  # If the site is treating ADT current meds as confirmed, remove the active,
  # confirmed current meds on this patient that were entered by user 0 and have not
  # been changed by a non-zero user since their initial entry.
  if ( $auto_confirm_cms ) {
    my @remove_med;
    my $sql = "SELECT num,name FROM alg WHERE ibex=? AND site=? AND type=? AND actionstatus=? AND usr=? AND usrchg=?";
    while ( my $res = $args->{'db'}->select_rows( $sql, $args->{'ibex'}, $args->{'site'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), IBEX::AlgMed::CONFIRMED(), 0, 0 ) ) {
      push( @remove_med, $res );
    }

    foreach (@remove_med) {
      IBEX::AlgMed::activate_inactivate_alg_med(
        'num'        => $_->{'num'},
        'db'         => $args->{'db'},
        'ibex'       => $args->{'ibex'},
        'site'       => $args->{'site'},
        'org'        => $args->{'org'},
        'type'       => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'new_status' => IBEX::AlgMed::INACTIVATE(),
        'user'       => 0,
        'reason'     => '',
        'delete'     => 1,
        'newmedrec'  => $args->{'medrec'},
        'oldmedrec'  => $args->{'oldmedrec'}
      );
    }
  }

  # Just delete any remaining unconfirmed current meds for this patient from the alg table.
  my $sql = "DELETE FROM alg WHERE ibex=? AND site=? AND type=? AND actionstatus=?";
  $args->{'db'}->execute( $sql, $args->{'ibex'}, $args->{'site'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), IBEX::AlgMed::UNCONFIRMED() );

  return 1;
}

sub _set_patient_hie_meds {
  my $self = shift;

  $self->{'hie_meds'} = [];
  return unless ($self->{'person'} =~ /\S/ && $self->{'acctnum'} =~ /\S/);

  while ( my $info = $self->{'db'}->select_rows(
      'SELECT * FROM hie_meds WHERE person = ? AND acctnum = ? AND site = ? ORDER BY name, statusdt desc',
      $self->{'person'}, $self->{'acctnum'}, $self->{'site'})
  ) {
    $info->{'hie_num'}  = $info->{'num'};
    $info->{'ccd_date'} = $info->{'statusdt'};
    $info->{'ccd_med'}  = 'ccd';
    $info->{'cmt'}      = $info->{'comment'};
    $info->{'type'}     = IBEX::AlgMed::CURRENT_MEDICATIONS();
    delete $info->{'num'};
    delete $info->{'comment'};

    push @{ $self->{'hie_meds'} }, $info;
  }

  return;
}

sub _set_patient_meds {
  my $self = shift;

  my $table = 'meds';
  $self->{$table} = [];

  my @previous_visits = @{ $self->get_ibex_hst() };

  my @ibex_list = ($self->{'ibex'});
  if (@previous_visits && $self->{'mode'} ne EDIT_MODE) {
    if ($self->{'mode'} eq PREVIOUS_VISIT) {
      push(@ibex_list, $previous_visits[0]);
    } elsif ($self->{'mode'} eq ALL_VISITS) {
      push(@ibex_list, @previous_visits);
    }
  }
  my $in_ibex = join("','", @ibex_list);
  my $sql_alg = "SELECT * FROM alg WHERE site = ? AND IBEX in ('$in_ibex') AND type = ?";
  $sql_alg .= " ORDER BY " . $self->{'order_by_meds'} if ($self->{'order_by_meds'} =~ /\S/);
  while (my $med_ref = $self->{'db'}->select_rows($sql_alg, $self->{'site'}, $self->SUPER::CURRENT_MEDICATIONS())) {
    $med_ref->{'provider'} = $med_ref->{'provider'} eq IBEX::AlgMed::INTERFACE_SOURCE() ? 'ADT' : 'ED PulseCheck';
    $med_ref->{'html_doseform'} = $med_ref->{'doseform'};
    $med_ref->{'table'}  = $table;
    $med_ref->{'num'} = '' unless $med_ref->{'ibex'} eq $self->{'ibex'}; # num is only needed for current visit
    push @{ $self->{ $table } }, $med_ref;
  }

  return;
}

sub _use_previous_visit_info {
  my $self = shift;

  return ($self->{'mode'} eq ALL_VISITS || $self->{'mode'} eq PREVIOUS_VISIT);
}

1;
