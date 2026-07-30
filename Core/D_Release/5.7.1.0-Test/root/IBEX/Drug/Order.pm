#################################################################
### Copyright 2019 Picis Clinical Solutions, Inc. hereinafter referred to as “PulseCheck”. - All rights reserved. ###
### 844-240-9554                       ###
#################################################################
use strict;
use feature 'state';
use IBEX::Escape;

## Package - IBEX::Drug::Order
##
## Purpose - Provide a method that can be shared by the Prescription Writer and Med Services drugordering
##
## Methods -
##    new         - Create the package
##    save_parm   - build the information based on the sequential pars of the HTML parameter pairs
##    place_order - Perform the operations required to place and then do a 'print_order'
##    print_order - Output a hardcopy (for 'place_order' and reprints)
##
## Tests - None

package IBEX::Drug::Order;

use JSON;

require 'lib34.ibx';
require 'lib14.ibx';

use IBEX::Escape;
use IBEX::Utils;
use IBEX::Time;
use IBEX::Transaction;
use IBEX::WS::ERx;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::FinalDiagnosis;
use IBEX::DrugDB;
use IBEX::DurationOverride::Actions;
use IBEX::Indication::Actions;
use IBEX::SitePreferences;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::SecurityToken;

use Fcntl qw(:DEFAULT :flock);

#
# Constants defining the types of orders handled
#
# Recall orders use an index value to associate the drug/overrides and 'rxr' file entries
# A single drug order uses the 'rxl' number to associate drug/overrides
# a drug order from a group uses an index value to associate drug/overrides
#
# Both the single drug and drug from a group supply the 'rxl' number for tracking
#
use constant {
  RECALL_ORDER    => 1,
  RXL_DRUG_ORDER  => 2,
  RXL_GROUP_ORDER => 3,
  SEARCH_ORDER    => 'S',
  FAILURE_ORDER   => 'F',
  CHANGES_ORDER   => 'C',
  NON_MED_ORDER   => 'N',
  REFILLS_ORDER   => 'R',

  NOTE_INDENT => '    ',

  PARM_NAMED => {
    'dest'        => '',
    'pharm_val'   => 0,
    'send_to'     => '',
    'erx_submit'  => 0,
  },

  ZERO_REFILLS => 'No Refills',
  NOT_APPLICABLE => 'N/A',
  EPCS_REPRINT_MSG => '**** THIS IS A DUPLICATE COPY. NOT VALID FOR DISPENSING. ****',
};

use constant NOTE_DELIMITER => "\n" . NOTE_INDENT;

use constant AUTH_METHOD_DESCRIPTIONS => {
  'A' => 'Biometrics and Password',
  'O' => 'Biometrics or Password',
  'B' => 'Biometrics',
  'P' => 'Password'
};

my $duration_override_descriptions;
my $final_diagnosis_descriptions;

# method: new
# Create the object.
#
#  Inputs:  none
#  Returns: object pointer
#
sub new {
  my $class = shift;

  # prepare some variables as proper types
  my $self  = {
    'extra_opts'     => [],
    'meta_opts'      => [],
    'rx_order'       => [],
  };
  bless $self, $class;
  
  return $self;
}

# method: store_parm
#  Add information used to place orders as read in from the HTML input using the get_parms routine(s)
#
#  Inputs: $name & $parm - used to build the order/print selection info
#  Returns: 1 if the parm was processed, else 0 if the parm was not processed
#
#  Creates items for the object:
#   ibex          - the 'ibex' number of the patient for whom the drugs are being ordered.
#   rxl_order     - an array of the 'type'/'overrides' sel/rxl ids for the drugs being ordered.
#   inactivate    - an array of the 'losecs' of orders to inactivate - there ill generally only be 1.
#   printer       - the selecion ID of the printer to use
#   override      - An array of the override criteria + text criteria for the entry
#   dispense      - A hash of the dispense quantity
#   units         - A hash of the strength/dose
#   quantity      - A hash of the of units for each use
#   original_quantity - A hash of quantities as entered by user
#   schedule      - A hash of when to use the prescription
#   interactions  - A hash of interactions/allergies associated with the order
#   extra_opts    - An array of the site defined print/other options selected
#   print_opts    - A hash of specific system defined print options selected
#   notes         - Notes to be applied to all drugs being placed
#
#   ndc               - The Primary drug ID for a prescribable drug
#   erx_ndc           - The actual NDC used for the order
#   erx_rcopia        - The actual RcopiaId used for the order (if available)
#   write_rx          - Directive used in RX Long List
#   add_quick_list    - Directive used in RX Long List
#   cat               - Selected Drug Catalog ID
#

#
# When ordering, the information (quantity, dispensed, etc.) for each drug is
# identified by a 'key' made up of the 'type'.'id' where the recall uses an index
# into the '.rxr' file and the others use the num value for the 'rxl' table
# The 'key' for selecting overrides is the 'type'.'index' for recall and group order
# and is 'type'.'rxl num' for single rxl drugs since multiple drugs reference the same
# overrides for grouped drugs. The 'type' must be prepended since the recall index,
# group index and rxl num values could without is could cause duplicate selections.
sub store_parm {
  my ( $self, $name, $value ) = @_;

  if ( $name eq 'p' ) {
    $self->{'ibex'} = substr( $value, 0, 14 );
  }
  elsif (substr($name, 0, 6) eq 'recall') {
    $self->{'recall_drug'}->{substr($name, 7)} = $value;## make it 7 to skip the first digit, which ids it as a recall
  }
  elsif ($name eq 'w') {
    my $drug_id = ( $1 | $value );
    my $type = uc substr($drug_id, 0, 1);

    next if ($type eq CHANGES_ORDER || $type eq REFILLS_ORDER);
    
    my %order_info = (
      'write_rx' => 1,
      'drug_id' => $drug_id,
      'type' => $type,
    );

    if ( $order_info{'type'} eq RECALL_ORDER ) {
      $self->{'recall_drug_ordered'} = 1;
      $order_info{'rxr_num'} = substr($value, 1);
      $order_info{'override_id'} = $value;
    }
    elsif ( $order_info{'type'} == RXL_DRUG_ORDER ) {
      $order_info{'override_id'} = $value;
      $order_info{'rxl_id'} = (split '-', substr($value, 1))[0]; ##the part after the - is the tab number
    }
    elsif ( $order_info{'type'} == RXL_GROUP_ORDER ) {
      ($order_info{'drug_id'}, $order_info{'override_id'}) = split /\_/, $value, 2;
      $order_info{'rxl_id'} = (split '-', substr($order_info{'drug_id'}, 1))[0]; ##the part after the - is the tab number
    }
    elsif ($order_info{'type'} eq SEARCH_ORDER) {
      $order_info{'search_num'} = $value;
      $order_info{'override_id'} = $value;
    }
    elsif ($order_info{'type'} eq FAILURE_ORDER) {
      $order_info{'losecs'} = (split('-', substr($value, 1)))[0];
      $order_info{'failure_num'} = $value;
      $order_info{'override_id'} = $value;
    }
    elsif ( $order_info{'type'} eq NON_MED_ORDER ) {
      $order_info{'other_sel'} = $value;
    }
    else {
      IBEX::Utils::wlr('K');
    }
    push @{ $self->{'rx_order'} },  \%order_info;
    push @{ $self->{'user_rxl_id'} }, $order_info{'rxl_id'} if $order_info{'rxl_id'};
  }
  elsif ($name =~ /^action(.+)/) {
    next unless $value;
    my %order_info = (
      'write_rx' => 1,
      'action' => $value,
      'drug_id' => $1,
      'type' => uc substr($1, 0, 1),
    );
    push @{ $self->{'rx_order'} },  \%order_info;
  }
  elsif ( $name eq 'ia' && $value !~ /\D/ && $value ) {
    $self->{'inactivate'}{ $value } = 1;
  }
  elsif ( $name eq 'rw' && $value ) {
    $self->{'reprint'} = $value;
  }
  elsif ( $name eq 'prn' ) {
    $self->{'printer'} = $value;
  }

  ## selected order info
  elsif ( $name =~ /^pharmacy(.+)/ ) {
    $self->{'rx'}->{$1}->{'pharmacy'} = $value;
  }
  elsif ( $name =~ /^prior_auth(.+)/ ) {
    $self->{'rx'}->{$1}->{'prior_auth'} = $value;
  }
  elsif ( $name =~ /^base_order_number(.+)/ ) {
    $self->{'rx'}->{$1}->{'base_order_number'} = $value;
  }
  elsif ( $name =~ /^base_rx_rcopia(.+)/ ) {
    $self->{'rx'}->{$1}->{'base_rx_rcopia'} = $value;
  }
  elsif ( $name =~ /^rxchange_type(.+)/ ) {
    $self->{'rx'}->{$1}->{'rxchange_type'} = $value;
  }
  elsif ( $name =~ /^change_code(.+)/ ) {
    $self->{'rx'}->{$1}->{'change_code'} = $value;
  }
  elsif ( $name =~ /^change_note(.+)/ ) {
    $self->{'rx'}->{$1}->{'change_note'} = $value;
  }
  elsif ( $name =~ /^ndc(.+)/ ) {
    $self->{'rx'}->{$1}->{'ndc'} = $value;
  }
  elsif ( $name =~ /^erx_ndc(.+)/ ) {
    $self->{'rx'}->{$1}->{'erx_ndc'} = $value;
  }
  elsif ( $name =~ /^erx_rcopia(.+)/ ) {
    $self->{'rx'}->{$1}->{'erx_rcopia'} = $value;
  }
  elsif ( $name =~ /^drug_description(.+)/ ) {
    $self->{'rx'}->{$1}->{'drug_description'} = $value;
  }
  elsif ( $name =~ /^erx_id(.+)/ ) {
    $self->{'rx'}->{$1}->{'erx_id'} = $value;
  }
  elsif ( $name =~ /^dea_schedule(.+)/ ) {
    $self->{'rx'}->{$1}->{'dea_schedule'} = int $value;
  }
  elsif ( $name =~ /^epcs_print(.+)/ ) {
    $self->{'rx'}->{$1}->{'epcs_print'} = int $value;
  }
  elsif ( $name =~ /^cat([^_]+)/ ) {
    $self->{'rx'}->{$1}->{'list_cat'} = $value;
  }
  elsif ( $name =~ /^dispunit(.+)/ ) {
    $self->{'rx'}->{$1}->{'dispense_unit'} = $value;
  }
  elsif ( $name =~ /^disp(.+)/ ) {
    $self->{'rx'}->{$1}->{'dispense'} = ( $value =~ /^\s*$/ ? '*' : strip_zeroes($value) );
  }
  elsif ( $name =~ /^unit(.+)/ ) {
    $self->{'rx'}->{$1}->{'unit'} = $value;
  }
  elsif ( $name =~ /^quan(.+)/ ) {
    $self->{'rx'}->{$1}->{'original_quantity'} = $value;
    $self->{'rx'}->{$1}->{'quantity'} = ( $value  =~ /^\s*$/ ? '*' : strip_zeroes($value) );
    strip_zeroes($value);
  }
  elsif ( $name =~ /^schd(.+)/ ) {
    $self->{'rx'}->{$1}->{'schedule'} = $value;
  }
  elsif ( $name =~ /^refills(.+)/ ) {
    $self->{'rx'}->{$1}->{'refills'} = $value;
  }
  elsif ( $name =~ /^indication(.+)/ ) {
    $self->{'rx'}->{$1}->{'indication'} = $value;
  }
  elsif ( $name =~ /^csind(.+)/ ) {
    $self->{'rx'}->{$1}->{'ctl_sub_indication'} = $value;
  }
  elsif ( $name =~ /^duration(.+)/ ) {
    $self->{'rx'}->{$1}->{'duration'} = $value;
  }
  elsif ( $name =~ /^daily_med_mme(.+)/ ) {
    $self->{'rx'}->{$1}->{'daily_med_mme'} = $value;
  }
  elsif ( $name =~ /^subs(.+)/ ) {
    $self->{'rx'}->{$1}->{'substitute'} = $value;
  }
  elsif ( $name =~ /^notes(.+)/ ) {
    $self->{'rx'}->{$1}->{'shortnote'} = $value;
  }
  elsif ( $name =~ /^nadean_(.+)$/ ) {
    $self->{'rx'}->{$1}->{'nadean'} = $value;
    $self->{'rx'}->{$1}->{'prefix'} = 'NADEAN:';
  }
  elsif ( $name =~ /^ghb_(.+)$/ ) {
    $self->{'rx'}->{$1}->{'ghb'} = $value;
    $self->{'rx'}->{$1}->{'prefix'} = 'GHB:';
  }
  elsif ( $name =~ /^hidden_override_reason(.+)$/ ) { #DRC override from RX
    $self->{'rx'}->{$1}->{'DRC_override'} = $value;
  }
  elsif ( $name =~ /^drc_status_(.+)$/ ) { #DRC status from RX
    $self->{'rx'}->{$1}->{'DRC_status'} = $value;
  }
  elsif ( $name =~ /^drc_message_(.+)$/ ) { #DRC message from RX
    $self->{'rx'}->{$1}->{'DRC_message'} = $value;
  }
  elsif ( $name =~ /^drc_percent_over_(.+)$/ ) { #DRC percent over from RX
    $self->{'rx'}->{$1}->{'DRC_percent_over'} = $value;
  }
  elsif ( $name =~ /^name(.+)$/ ) {
    $self->{'rx'}->{$1}->{'non_meds'} = $value;
  }
  elsif ( $name =~ /^inters(.+)$/ ) {
    $self->{'rx'}->{$1}->{'interactions'} = $value;
  }
  elsif ( $name =~ /^override_([^_]+)\_(.+)$/ ) {
    push @{ $self->{'rx'}->{$1}->{'overrides'}->{$2} }, $value;
  }
  elsif ( $name =~ /^othertext_([^_]+)\_(.+)$/ ) {
    my ($id1, $id2) = ($1, $2);
    if ($value =~ /\S/) { # Skip empty values
      push @{ $self->{'rx'}->{ $id1 }->{'overrides'}->{ $id2 } }, $value;
    }
  }
  elsif ( $name =~ /^aql(.+)$/ ) {
    my $key = $1;
    my %ql_data = (
      'drug_id' => $key,
      'add_quick_list' => 1,
      'type' => uc substr ( $key, 0, 1 ),
    );
    push @{$self->{'rx_order'}}, \%ql_data;
  }
  # end of selected order info

  elsif ( $name eq 't' ) {
    $self->{'notes'} = $value;
  }
  elsif ( $name eq 'extopts' ) {
    push @{ $self->{'extra_opts'} }, $value;
  }
  elsif (    $name eq 'pw'
          or $name eq 'ps'
          or $name eq 'pdea'
          or $name eq 'prxc'
          or $name eq 'pmln'
          or $name eq 'pnpi'
          or $name eq 'att_dea'
          or $name eq 'att_mln'
          or $name eq 'att_name'
          or $name eq 'att_npi' )
  {
    $self->{'print_opts'}{ $name } = $value;
  }
  elsif ( PARM_NAMED()->{$name} ) {
    $self->{$name} = $value;
  }
  elsif ($name eq 'insurance') {
    $self->{'insurance'} = $value;
  }
  elsif ($name eq 'supervisor') {
    $self->{'supervisor'} = $value;
  }
  elsif ($name eq 'auth_token') {
    $self->{'auth_token'} = $value;
  }
  elsif ($name eq 'auth_failure') {
    $self->{'auth_failure'} = $value;
  }
  elsif ($name eq 'auth_wants_mail') {
    $self->{'auth_wants_mail'} = $value;
  }
  else {
    $self->{$name} = $value;
  }

  return;
}

# Method - place_order();
#
#   idb  - the database handle
#   org  - the contents read from the sites 'org' entry
#   drs  - the contents read from the users 'drs' entry
#   user - the user ID of the person placing the order
#   type - 'R' for Rx Writer - 'M' for Medication Services
#
sub place_order {
  my $self = shift;
  ( $self->{'idb'}, $self->{'org'}, $self->{'drs'}, $self->{'user'}, $self->{'patient'} ) = @_;

	if ( $self->{'send_to'} eq 'erx' ) {
		unless ( $self->{'patient'}->get_field('rcopia') ) {
			IBEX::HEADER::editcheck($self->{'drs'}, $self->{'org'}, 0, "Patient has no e-Rx identfier to complete the order");
		}
		unless ( $self->{'drs'}->{'state'} ) {
			IBEX::HEADER::editcheck($self->{'drs'}, $self->{'org'}, 0, "User has no State for e-Rx to complete the order");
		}
	}

  $duration_override_descriptions = IBEX::DurationOverride::Actions->new($self->{'org'})->get_duration_override_descriptions()
    unless defined $duration_override_descriptions;

  unless (defined $final_diagnosis_descriptions) {
    my $patient_diagnoses = IBEX::FinalDiagnosis->new({'db'  => $self->{'db'},
                                                       'drs' => $self->{'drs'},
                                                       'org' => $self->{'org'},
                                                       'pat' => $self->{'patient'}})->get_diagnoses();
    for my $diagnosis (@$patient_diagnoses) {
      my $code = $diagnosis->{'code'}->{'code'};
      $final_diagnosis_descriptions->{$code} = ($diagnosis->{'description'} =~ /^${code}/ ? $diagnosis->{'description'} : "$code $diagnosis->{'description'}");
    }
  }

  # Do not place orders if the Drug Database Update was started
  $self->{'root'} = $self->{'org'}->get_field('root');
  return if -e $self->{'root'} . 'temp' . $IBEX::DIR . 'rxhold';

  # Prepare for inactivating/placing/printing an order
  $self->{'ibex'} = $self->{'drs'}->{'ibex'}  if !$self->{'ibex'}; # should be supplied by parm parse
  $self->{'site'} = $self->{'drs'}->{'site'};

  $self->{'drugdb'} = IBEX::DrugDB->new($self->{'org'}, $self->{'idb'});
  $self->{'emr'} = IBEX::EMR->new($self->{'site'}, $self->{'ibex'});

  $self->{'trxdate'} = IBEX::Time::timestamp_no_seconds();
  $self->{'sysdate'} = IBEX::Time::timestamp();

  my $patient = $self->{'patient'}->get_all_fields();

  if (exists $self->{'inactivate'}) {
    # inactivate the selected order
    $self->_inactivate();
  }
  elsif (exists $self->{'rx_order'} || exists $self->{'reprint'}) {
    # Get Patient address only if the patient has medrec
    $self->{'adr_info'} = {};
    if ( $patient->{'medrec'} =~ /\S/ ) {
      my $sql = "select * from adr where medrec=? AND site=?";
      $self->{'adr_info'} = $self->{'idb'}->select_row( $sql, $patient->{'medrec'}, $self->{'site'} );
    }

    ###   Get the attending doctor record   ###
    $self->{'att_doctor'} = $self->{'idb'}->select_row( "SELECT first,last,dea,mln,npi FROM drs WHERE num=?", $patient->{'doctor'} );
    $self->{'att_doctor'}->{'name'} = $self->{'att_doctor'}->{'last'} . ', ' . $self->{'att_doctor'}->{'first'};

    my $sql = "SELECT id,misc,name FROM idx WHERE type=? AND site=?";
    while ( my $res = $self->{'idb'}->select_rows( $sql, 'BE', $self->{'org'}->get_field('medunitcs') ) ) {
      $self->{'ordered_unit'}{ $res->{'id'} } = $res->{'name'} || $res->{'id'};
      $self->{'printed_unit'}{ $res->{'id'} } = $res->{'misc'} || $res->{'name'} || $res->{'id'};
    }

    $sql = "SELECT id,name FROM idx WHERE type=? AND site=?";
    while ( my $res = $self->{'idb'}->select_rows( $sql, 'S', $self->{'org'}->get_field('tidcs') ) ) {
      $self->{'printed_schedule'}{ $res->{'id'} } = $res->{'name'} || $res->{'id'};
    }

    $self->{'printed_indication'} = IBEX::Indication::Actions->new($self->{'org'})->get_medication_indication_descriptions();

    $self->{'ptype'} = $self->{'idb'}->select_row( "SELECT ptype FROM dvc WHERE site=? AND num=?", $self->{'site'}, $self->{'printer'} )->{'ptype'};
    my $rxtemplate = $self->{'root'} . 'inc' . $IBEX::DIR . $self->{'site'} . $IBEX::DIR . 'rxtemplate';
    if ( -e "$rxtemplate.pdf" ) {
      $self->{'pdf'} = 'Y';
    }
    else {
      $self->{'pdf'} = 'N';
      if ( $self->{'ptype'} eq 'P' && -e "$rxtemplate.txt" ) {
        open my $tmpl, '<', "$rxtemplate.txt";
        while ( <$tmpl> ) {
          chomp;
          my ( $key, $val ) = split /\|/;
          $self->{'rxtemplate'}{ $key } = $val;
        }
        close $tmpl;
      }
    }

    if ( $self->{'reprint'} ) {
      # if this is a re-print, only do what is necessary for the reprint
      $self->_prepare_reprint();
    }
    else {
      # place an order and generate the printout
      $self->_place_order();
    }
  }
}

sub _inactivate {
  my $self = shift;

  my $chart = IBEX::EMR->new(
    $self->{'site'},
    $self->{'ibex'}
  );

  $chart->apply_filter_all_unsigned($self->{'org'});
  $chart->apply_filter_nct_sections(IBEX::EMR::NCT_PRESCRIPTION());
  my (@inactive, @cia);
  while (my $chart_line = $chart->read_emr_lines()) {
    if ($self->{'inactivate'}{$chart_line->{'losecs'}}) {
      if ($self->{'inactivate_failed'} || $chart_line->{'user'} == $self->{'user'}) {
        push @inactive, $chart_line->{'losecs'};
        push @cia,      $chart_line->{'line_number'};
      }
    }
  }
  if ( @inactive ) {
    $self->{'emr'}->inactive(@cia);
    my $sql = 'UPDATE rx SET status=?,chgdate=? WHERE ibex=? AND site=? AND losecs IN (' . ( join ',', ('?') x @inactive ) . ')';
    $self->{'idb'}->execute( $sql, 'I', $self->{'trxdate'}, $self->{'ibex'}, $self->{'site'}, @inactive );
  }
}

sub _write_rx_order {
  my $self = shift;
  my $rx = shift;

  state $losecs_offset = 0;

  my %rx_order = (
    'ibex'          => $self->{'ibex'},
    'site'          => int $self->{'site'},
    'usr'           => $self->{'user'},
    'losecs'        => 0, # This will be filled in when doing the insert
    'sysdate'       => $self->{'sysdate'},
    'chgdate'       => '',

    'status'        => 'A',
    'ndc'           => $rx->{'ndc'}, # No NDC is a free text
    'erx_ndc'       => $rx->{'erx_ndc'},
    'name'          => substr( $rx->{'drugname'}, 0, 255 ),
    'form_id'       => int $rx->{'multum'},
    'drug_id'       => $rx->{'drug'},
    'drug_cat'      => int $rx->{'drugcat'},
    'dea_schedule'  => $rx->{'dea_schedule'},

    'dose'          => $rx->{'quantity'},
    'unit'          => $rx->{'unit'},
    'schedule'      => $rx->{'schedule'},
    'dispense'      => $rx->{'dispense'},
    'dispense_unit' => $rx->{'dispense_unit'},
    'substitute'    => $rx->{'substitute'},
    'refills'       => $rx->{'refills'},
    'notes'         => $self->{'notes'},
    'short_notes'   => $rx->{'shortnote'},
    'opt_notes'     => $rx->{'optnote'},
    'indication'    => $rx->{'indication'},
    'ctl_sub_indication' => $rx->{'ctl_sub_indication'},
    'duration'      => $rx->{'duration'},
    'daily_med_mme' => $rx->{'daily_med_mme'},
    'rcopia'        => '',
    'erx_status'    => ( $rx->{'do_erx'} ? 'P' : '' ),

    'erx_event'     => ( $rx->{'do_erx'} ? 'Not yet been submitted to e-Rx' : '' ),
    'pharmacy'      => ( $rx->{'do_erx'} ? $self->{'pharm_val'} : undef ),
    'ibex_dt'       => IBEX::Time::sql_datetime($self->{'ibex'}),
    'drug_form_id'  => '',

    'pharmacy_note' => ( $rx->{'ghb'} || $rx->{'nadean'} ),
    'pharmacy_note_prefix' => $rx->{'prefix'},

    'supervisor' => $self->{'supervisor'} || 0,
  );
  $self->{'drugdb'}->set_rxcui( \%rx_order );

  my $l = IBEX::Time::diff_seconds($self->{'ibex'}, IBEX::Time::timestamp()) + (++$losecs_offset);
  my $losecs_sql = "SELECT losecs FROM trx WHERE ibex=? AND site=? AND losecs=? UNION SELECT losecs FROM rx WHERE ibex=? AND site=? AND losecs=?";
  my $sql = 'INSERT INTO rx (' . join ( ',', keys %rx_order ) . ') VALUES (' .  ( join ',', ('?') x keys %rx_order ) . ')';

  for ( my $i = $l; $i < ( $l + 1000 ); $i += int( rand( 100 ) ) ) {
    # Do not use an existing trx.losecs or med.losecs
    if ($self->{'idb'}->select_row($losecs_sql, @{$self}{'ibex','site'},$i, @{$self}{'ibex','site'},$i)->{'losecs'}) {
      next;
    }

    ## Attempt to insert the new info using the new losecs
    $rx_order{'losecs'} = $i;
    if ( $self->{'idb'}->execute( $sql, values %rx_order ) ) {
      $rx->{'losecs'} = $i;
      $rx->{'order_number'} = $self->{'idb'}->select_row('SELECT @@IDENTITY AS order_number')->{'order_number'};
      last;
    }
  }

  my $ERR = $self->{'idb'}->error();

  if ( $ERR->num() > 0 ) {
    IBEX::Utils::dtfl( $sql, $ERR->text(), $self->{'root'}, $self->{'site'} );
    IBEX::Utils::wlr('F');
  }
  
  if ($self->{'auth_failure'}) {
    require IBEX::Event;
    my $auth_failure_event = {
      'action' => 'Print',
      'ibex'   => $self->{'ibex'},
      'losecs' => $rx->{'losecs'},
      'site'   => $self->{'site'},
      'user'   => $self->{'user'},
      'type'   => 'rx',
      'name'   => $rx_order{'name'} . ' : ' . $rx_order{'dose'} . ' ' . $rx_order{'unit'}
    };
    IBEX::Event::authentication_failure($self->{'idb'}, $auth_failure_event);
  }

  return $rx->{'losecs'};
}

sub _place_order {
  my $self = shift;
  my $dealabel = IBEX::Escape::html_escape($self->{'org'}->get_field('dealabel') || 'DEA');

  push @{ $self->{'meta_opts'} },
    'Prescriber '. $dealabel.': '. $self->{'drs'}->{'dea'}
      if $self->{'print_opts'}{'pdea'};
  push @{ $self->{'meta_opts'} },
    'Prescriber Medical License Number: ' . $self->{'drs'}->{'mln'}
      if $self->{'print_opts'}{'pmln'};
  push @{ $self->{'meta_opts'} },
    'Prescriber NPI: ' . $self->{'drs'}->{'npi'}
      if $self->{'print_opts'}{'pnpi'};
  push @{ $self->{'meta_opts'} },
    'Attending Name: ' . $self->{'att_doctor'}->{'name'}
      if $self->{'print_opts'}{'att_name'};
  push @{ $self->{'meta_opts'} },
    'Attending '. $dealabel.': '.$self->{'att_doctor'}->{'dea'}
      if $self->{'print_opts'}{'att_dea'};
  push @{ $self->{'meta_opts'} },
    'Attending Medical License Number: ' . $self->{'att_doctor'}->{'mln'}
      if $self->{'print_opts'}{'att_mln'};
  push @{ $self->{'meta_opts'} },
    'Attending NPI: ' . $self->{'att_doctor'}->{'npi'}
      if $self->{'print_opts'}{'att_npi'};
  push @{ $self->{'meta_opts'} },
    $self->{'org'}->get_field('rxcustomid') . ': ' . $self->{'drs'}->{'rxcustom'}
      if $self->{'print_opts'}{'prxc'} && $self->{'org'}->get_field('rxcustomid');

  my %user_rxl_drug;
  if ( exists $self->{'user_rxl_id'} ) {
    my $num_list = join( ',', @{ $self->{'user_rxl_id'} } );
    my $sql = "
      SELECT num,brand,doseform,strength,route,multum,ndc,dnum,drugcat,notes,dispense,dispense_unit,qty as quantity,unit,schedule
      FROM rxl WHERE num IN ($num_list) AND usr=$self->{'user'}";
    while ( my $res = $self->{'idb'}->select_rows($sql) ) {
      $res->{'brand'}    =~ s/\s+$//;
      $res->{'strength'} =~ s/\s+$//;
      $res->{'route'}    =~ s/\s+$//;
      $res->{'doseform'} =~ s/\s+$//;
      $user_rxl_drug{ $res->{'num'} } = $res;
    }
  }

  $self->{'quicklist_drugs'} = \%user_rxl_drug;

  my $has_epcs = $self->{'org'}->get_setting( 'erx_epcs' ) eq 'Y';
  my $can_epcs = $has_epcs && $self->{'drs'}->{'epcs_status'} eq 'A';

  my @rx_orders;
  my @erx_orders;
  foreach my $sel (@{ $self->{'rx_order'} }) {

    my $rx = $self->{'rx'}->{$sel->{'drug_id'}};
    $rx->{'type'} = $sel->{'type'};
  
    if ( $sel->{'drug_id'} =~ /C(\d*)/ || $sel->{'drug_id'} =~ /R(\d*)/) {
     $rx->{'notification_id'} = $1;
    }

    if ($sel->{'add_quick_list'}) {
      my $rxl_info;
      my $res = {};
      if ( $sel->{'type'} ne NON_MED_ORDER ) {
        $res = $self->{'drugdb'}->get_drug_info_by_ndc([$rx->{'ndc'}])->[0];
        $rxl_info = $self->{'idb'}->select_row(
          'SELECT num, usage FROM rxl WHERE usr=? AND type=? AND site=? AND brand=? AND doseform=? AND strength=?' .
            ' AND route=? AND dispense=? AND dispense_unit=? AND unit=? AND schedule=? AND qty=? AND multum=? AND ndc=? AND dnum=?',
          $self->{'user'}, 'P', $self->{'site'}, $res->{'brand'}, $res->{'dose_form'},$res->{'strength'}, $res->{'route'},
          $rx->{'dispense'}, $rx->{'dispense_unit'}, $rx->{'unit'}, $rx->{'schedule'}, $rx->{'quantity'},
          $res->{'multum'}, $res->{'ndc'}, $res->{'drug'}
        );
      }
      else {
        $rxl_info = $self->{'idb'}->select_row(
          'SELECT num, usage FROM rxl WHERE usr=? AND type=? AND site=? AND ndc=? AND brand=?',
          $self->{'user'}, 'P', $self->{'site'}, $rx->{'ndc'}, $rx->{'drugname'},
        );
        $res->{'brand'} = $rx->{'non_meds'};
      }
      unless ($rxl_info->{'num'}) {
        my $usage = $sel->{'write_rx'} ? $rxl_info->{'usage'} + 1 : 0;

        $self->{'drugdb'}->insert_quick_list_data ( {
          'site'          => $self->{'site'},
          'usr'           => $self->{'user'},
          'type'          => 'P',
          'brand'         => $res->{'brand'},
          'doseform'      => $res->{'dose_form'},
          'strength'      => substr( $res->{'strength'}, 0, 255 ),
          'route'         => $res->{'route'},
          'multum'        => $res->{'multum'} || '',
          'ndc'           => $res->{'ndc'} || '',
          'class'         => $res->{'druggroup'} || '',
          'drugcat'       => $res->{'drugcat'},
          'cat'           => $res->{'drugcat'},
          'dnum'          => $res->{'drug'} || '',
          'dispense'      => $rx->{'dispense'} || '',
          'dispense_unit' => $rx->{'dispense_unit'},
          'qty'           => $rx->{'quantity'} || '',
          'unit'          => $rx->{'unit'} || '',
          'schedule'      => $rx->{'schedule'} || '',
          'listcat'       => $rx->{'list_cat'},
          'interactions'  => '',
          'notes'         => ($rx->{'shortnote'} || $self->{'notes'}),
          'repeat'        => '',
          'usage'         => $usage,
        } );
      }
      next;
    }

    if ($sel->{'type'} ne CHANGES_ORDER) {
      if ( $sel->{'drug_id'} ne $sel->{'override_id'} ) {
        my $ovr = $self->{'rx'}->{$sel->{'override_id'}};
        $rx->{'interactions'} = $ovr->{'interactions'};
        $rx->{'overrides'}    = $ovr->{'overrides'};
      }
    }

    if ( $rx->{'epcs_print'} ) {
		  # EPCS has many reasons to flag an order as print only
      $rx->{'do_print'} = 1;
		}
		elsif (
      $self->{'send_to'} eq 'erx' &&
      $sel->{'type'} ne NON_MED_ORDER &&
      ( $rx->{'dea_schedule'} == 0 || ( $has_epcs && $can_epcs ) )
    ) {
      $rx->{'do_erx'} = 1;
      push @erx_orders, $sel;
    }
    else {
      $rx->{'do_print'} = 1;
    }

    $rx->{'ounit'}        = $self->{'ordered_unit'}->{$rx->{'unit'}} || $rx->{'unit'};
    $rx->{'punit'}        = $self->{'printed_unit'}->{$rx->{'unit'}} || $rx->{'unit'};
    $rx->{'pschedule'}    = $self->{'printed_schedule'}->{$rx->{'schedule'}};
    $rx->{'disp_punit'}   = $self->{'printed_unit'}->{$rx->{'dispense_unit'}} || $rx->{'dispense_unit'};
    $rx->{'disp_indication'} = $self->{'printed_indication'}->{$rx->{'indication'}} || $rx->{'indication'};
    $rx->{'optnote'}     .= join( "\n", @{$self->{'extra_opts'}}, @{$self->{'meta_opts'}} );
    $rx->{'ordered_user'} = $self->{'user'};
    $rx->{'pharmacy_note'} = ( $rx->{'ghb'} || $rx->{'nadean'} );
    $rx->{'pharmacy_note_prefix'} = $rx->{'prefix'};

    if ($sel->{'type'} == RXL_DRUG_ORDER || $sel->{'type'} == RXL_GROUP_ORDER) {
      # ordered from the users quick list entries
      my $res = $user_rxl_drug{ $sel->{'rxl_id'} };
      $rx->{'drugname'} = $res->{'brand'} . ' : ' . $res->{'doseform'} . ' : ' . $res->{'strength'} . ' : ' . $res->{'route'};
      $rx->{'route'}    = $res->{'route'};
      $rx->{'multum'}   = $res->{'multum'};
      if ($res->{'ndc'}) {
        $rx->{'ndc'}    = $res->{'ndc'};
        $rx->{'erx_id'} = '' if $rx->{'do_print'};
      }
      else { ## A non-med from the QL, which should not be e-prescribable
        $rx->{'erx_id'} = '';
      }
      $rx->{'drug'}     = $res->{'dnum'};
      $rx->{'drugcat'}  = $res->{'drugcat'} || 0;
    }
    elsif ($sel->{'type'} eq SEARCH_ORDER) {

      my $res = $self->{'drugdb'}->get_drug_info_by_ndc([$rx->{'ndc'}])->[0];

      IBEX::Utils::wlr('K') unless $res->{'ndc'};

      my $LIST_CAT = $rx->{'list_cat'};

      $rx->{'drugname'}  = $res->{'brand'} . ' : ' . $res->{'dose_form'} . ' : ' . $res->{'strength'} . ' : ' . $res->{'route'};
      $rx->{'ndc'}       = $res->{'ndc'};
      $rx->{'multum'}    = $res->{'multum'};
      $rx->{'drug'}      = $res->{'drug'};
      $rx->{'route'}     = $res->{'route'};
      $rx->{'drugcat'}   = ( $res->{'drugcat'} || 0 );
      $rx->{'erx_id'}    = '' if $rx->{'do_print'};
    }
    elsif ($sel->{'type'} eq FAILURE_ORDER) {
      my $sql = 'SELECT ndc FROM rx WHERE ibex = ? AND losecs = ?';
      my @sql_params = ($self->{'ibex'}, $sel->{'losecs'});
      my $failed_order = $self->{'idb'}->select_row($sql, @sql_params);
      my $drug_info = $self->{'drugdb'}->get_drug_info_by_ndc([$failed_order->{'ndc'}])->[0];
      $rx->{'drugname'} = $drug_info->{'brand'} . ' : ' . $drug_info->{'dose_form'} . ' : ' . $drug_info->{'strength'} . ' : ' . $drug_info->{'route'};
      $rx->{'route'}    = $drug_info->{'route'};
      $rx->{'multum'}   = $drug_info->{'multum'};
      $rx->{'ndc'}      = $drug_info->{'ndc'};
      $rx->{'drug'}     = $drug_info->{'drug'};
      $rx->{'drugcat'}  = $drug_info->{'drugcat'};
      $rx->{'erx_id'}   = '' if $rx->{'do_print'};

      $self->{'inactivate'}{$sel->{'losecs'}} = 1;
      $self->{'inactivate_failed'} = 1;
    }
    elsif ($sel->{'type'} eq CHANGES_ORDER) {
      
      # Dr First does not support action 'change', use 'approve' instead (2017 Script).
      # approve -> approve
      # change -> approve
      # deny -> rxchange_deny (differentiate from refill deny)
      $rx->{'action'} = ($sel->{'action'} eq 'change') ? 'approve' : 
        ($sel->{'action'} eq 'deny') ? 'rxchange_deny' : $sel->{'action'};
      
      my $drug_info = $self->{'drugdb'}->get_drug_info_by_drug_rcopia($rx->{'erx_rcopia'})->[0];
      if ($sel->{'action'} eq 'change') {
        #approved with changes
        my $res = $self->{'drugdb'}->get_drug_info_by_ndc([$rx->{'ndc'}])->[0];

        IBEX::Utils::wlr('K') unless $res->{'ndc'};

        my $LIST_CAT = $rx->{'list_cat'};

        #replace pharmacy request med name by the one from search all
        $rx->{'drug_description'} = $res->{'long_brand'};
        
        $rx->{'drugname'}  = $res->{'brand'} . ' : ' . $res->{'dose_form'} . ' : ' . $res->{'strength'} . ' : ' . $res->{'route'};
        $rx->{'ndc'}       = $res->{'ndc'};
        $rx->{'multum'}    = $res->{'multum'};
        $rx->{'drug'}      = $res->{'drug'};
        $rx->{'route'}     = $res->{'route'};
        $rx->{'drugcat'}   = ( $res->{'drugcat'} || 0 );
        $rx->{'erx_id'}    = '' if $rx->{'do_print'};
      } else {
        $rx->{'drugname'} = $drug_info->{'brand'} . ' : ' . $drug_info->{'dose_form'} . ' : ' . $drug_info->{'strength'} . ' : ' . $drug_info->{'route'};
        $rx->{'route'}    = $drug_info->{'route'};
        $rx->{'multum'}   = $drug_info->{'multum'};
        $rx->{'ndc'}      = $drug_info->{'ndc'};
        $rx->{'drug'}     = $drug_info->{'drug'};
        $rx->{'drugcat'}  = $drug_info->{'drugcat'};
        $rx->{'erx_id'}   = '' if $rx->{'do_print'};
        $self->{'inactivate'}{$sel->{'losecs'}} = 1;
        $self->{'inactivate_failed'} = 1;
      }
      
      my $ovr = $self->{'rx'}->{$sel->{'drug_id'}};
      $rx->{'interactions'} = $ovr->{'interactions'};
      $rx->{'overrides'}    = $ovr->{'overrides'};
    }
    elsif ($sel->{'type'} eq REFILLS_ORDER) {
      # here to swap out the DR FIRST action for REFILL
      # approve -> refill
      # change -> replace
      # deny -> refill_deny (differentiate from rxchange deny)
      $rx->{'action'} = ($sel->{'action'} eq 'approve') ? 'refill' : 
        ($sel->{'action'} eq 'change') ? 'replace' : 
        ($sel->{'action'} eq 'deny') ? 'refill_deny' : $sel->{'action'};

      my $drug_info = $self->{'drugdb'}->get_drug_info_by_drug_rcopia($rx->{'erx_rcopia'})->[0];
      
      if ($sel->{'action'} ne 'deny') { #refill/replace
        #approved with changes
        my $res = $self->{'drugdb'}->get_drug_info_by_ndc([$rx->{'ndc'}])->[0];

        IBEX::Utils::wlr('K') unless $res->{'ndc'};

        my $LIST_CAT = $rx->{'list_cat'};

        #replace pharmacy request med name by the one from search all
        $rx->{'drug_description'} = $res->{'long_brand'};
        
        $rx->{'drugname'}  = $res->{'brand'} . ' : ' . $res->{'dose_form'} . ' : ' . $res->{'strength'} . ' : ' . $res->{'route'};
        $rx->{'ndc'}       = $res->{'ndc'};
        $rx->{'multum'}    = $res->{'multum'};
        $rx->{'drug'}      = $res->{'drug'};
        $rx->{'route'}     = $res->{'route'};
        $rx->{'drugcat'}   = ( $res->{'drugcat'} || 0 );
        $rx->{'erx_id'}    = '' if $rx->{'do_print'};
      } else {
        $rx->{'drugname'} = $drug_info->{'brand'} . ' : ' . $drug_info->{'dose_form'} . ' : ' . $drug_info->{'strength'} . ' : ' . $drug_info->{'route'};
        $rx->{'route'}    = $drug_info->{'route'};
        $rx->{'multum'}   = $drug_info->{'multum'};
        $rx->{'ndc'}      = $drug_info->{'ndc'};
        $rx->{'drug'}     = $drug_info->{'drug'};
        $rx->{'drugcat'}  = $drug_info->{'drugcat'};
        $rx->{'erx_id'}   = '' if $rx->{'do_print'};
        $self->{'inactivate'}{$sel->{'losecs'}} = 1;
        $self->{'inactivate_failed'} = 1;
      } 
    }
    elsif ($sel->{'type'} eq NON_MED_ORDER) {
      # ordered from the single free text type entry
      $rx->{'drugname'} = $rx->{'non_meds'} ? $rx->{'non_meds'} : 'Non-medication';

      $rx->{'multum'}   = '';
      $rx->{'ndc'}      = '';
      $rx->{'drug'}     = '';
      $rx->{'drugcat'}  = 0;

    }
    elsif ($sel->{'type'} == RECALL_ORDER) {
      my @FLDS = split /\|/, $self->{'recall_drug'}->{$sel->{'rxr_num'}};
      $rx->{'drugname'} = $FLDS[0];
      $rx->{'multum'}   = $FLDS[1];
      $rx->{'ndc'}      = $FLDS[2];
      $rx->{'drug'}     = $FLDS[3];
      $rx->{'route'}    = $FLDS[4];
      $rx->{'drugcat'}  = $FLDS[5] || 0;
      $rx->{'erx_id'}   = '' if $rx->{'do_print'};
    }

    push @rx_orders, $rx;

    if ( $sel->{'rxl_id'} ) {
      $self->{'idb'}->execute( "UPDATE rxl SET usage=(usage+1) WHERE num=?", $sel->{'rxl_id'} );
    }
  }

  # quick list entry creation without writing a prescription
  unless ( @rx_orders || @erx_orders ) {
    print "content-type:application/json\n\n", JSON::to_json( { "prescriptions" =>  [] } );
    exit;
  }

  # inactivate failed e-Rx orders that are being replaced
  if ($self->{'inactivate_failed'}) {
    $self->_inactivate();
  }

  IBEX::Utils::wlr('K') unless $self->check_auth();

  # Process the initial order(s)
  my %svcnum = (
    'ALLERGY'  => 260,
    'MINOR'    => 270,
    'MODERATE' => 280,
    'SEVERE'   => 290
  );

  foreach my $sel ( @rx_orders ) {
    next if ( ($sel->{'type'} eq CHANGES_ORDER || $sel->{'type'} eq REFILLS_ORDER) && $sel->{'action'} eq 'deny' );
  
    $sel->{'lastlosecs'} = $self->_write_rx_order($sel);

    if ( $sel->{'interactions'} ) {
      # The alienkey value for the type V entry should display the drug id of the interacting drug
      # and not the id of the drug that is being ordered
      my $drug = ( $sel->{'drugname'} =~ /^([^\:]+)\:.+/ ) ? $1 : $sel->{'drugname'};
      chomp $drug;
      for ( split( /\|/, $sel->{'interactions'} ) ) {
        my( $dnum, $inttype, $ints ) = split( /\^/, $_ );
        $ints = IBEX::Escape::html_unescape($ints);
        $ints =~ s/^\'//;
        $ints =~ s/\'$//;
        for my $int ( split /', '/, $ints ) {
          my( $type, $inter ) = split( /\s/, $inttype );
          if ( $svcnum{$type} && $drug ) {
            my %trxhash = (
              'type'       => 'V',
              'service'    => $svcnum{$type},
              'svctype'    => $sel->{'drugcat'},
              'name'       => substr( "$int interacts with $drug", 0, 80 ),
              'qty'        => $sel->{'quantity'},
              'tid'        => $sel->{'schedule'},
              'alienkey'   => $dnum,
              'dispense'   => $sel->{'dispense'},
              'face'       => 'P',
              'apc'        => $sel->{'unit'},
              'losecslink' => $sel->{'lastlosecs'},
              'sysdate'    => $self->{'sysdate'}
            );

            IBEX::Transaction::add_transaction(
              $self->{'idb'}, $self->{'site'}, $self->{'ibex'}, $self->{'user'}, $self->{'patient'}->get_all_fields(), \%trxhash
            );
          }
        }
      }
    }

    # special case for pharmacy notes
    $sel->{'notes'} = $sel->{'notes'} || $self->{'notes'};

    # Prepares both print and chart info.
    $self->_prepare_print($sel);
  }

  # Write the chart entries for all prescriptions.
  $self->_process_chart_write();

  # Print the non e-Rx orders.
  if ( exists $self->{'formatted_output'} || exists $self->{'pdf_files'} ) {
    $self->_print_order();
  }
  # Submit the e-Rx prescriptions after the entries have been created.
  $self->_process_erx_submit( \@erx_orders );

}

sub _prepare_reprint {
  my $self = shift;


  my $customid = $self->{'org'}->{'rxcustomid'};
  my $res = $self->{'idb'}->select_row( 'SELECT * FROM rx WHERE ibex=? AND site=? AND losecs=?',
                                         $self->{'ibex'}, $self->{'site'}, $self->{'reprint'} );
  $res->{'opt_notes'} =~ s/\s*(&?\^m=\s*|Prescriber DEA:|Prescriber Medical License Number:|Prescriber NPI:|\Q$customid\E:|Attending Name:|Attending DEA:|Attending Medical License Number:|Attending NPI:).*$//;

  my %info = (
    'do_print'      => 1,
    'lastlosecs'    => $self->{'reprint'},
    'drugname'      => $res->{'name'},
    'multum'        => $res->{'form_id'},
    'ndc'           => $res->{'ndc'},
    'drug'          => $res->{'drug_id'},
    'quantity'      => $res->{'dose'},
    'unit'          => $res->{'unit'},
    'punit'         => $self->{'printed_unit'}{ $res->{'unit'} },
    'pschedule'     => $self->{'printed_schedule'}{ $res->{'schedule'} },
    'route'         => (split / : /, $res->{'name'})[-1],
    'dispense'      => $res->{'dispense'},
    'dispense_unit' => $res->{'dispense_unit'},
    'disp_punit'    => $self->{'printed_unit'}{ $res->{'dispense_unit'} },
    'shortnote'     => $res->{'short_notes'},
    'notes'         => $res->{'notes'},
    'refills'       => $res->{'refills'},
    'substitute'    => $res->{'substitute'},
    'ordered_user'  => $res->{'usr'},
    'dea_schedule'  => $res->{'dea_schedule'},
    'pharmacy_note' => $res->{'pharmacy_note'},
    'pharmacy_note_prefix'  => $res->{'pharmacy_note_prefix'},
    'duration'      => $res->{'duration'},
    'daily_med_mme' => $res->{'daily_med_mme'},
    'ctl_sub_indication' => $res->{'ctl_sub_indication'},
  );
  $self->{'extra_opts'}  = [$res->{'opt_notes'}] if $res->{'opt_notes'} =~ /\S/;


  chomp $info{'route'};
  $self->_prepare_print( \%info );
  $self->_process_chart_write();
  return $self->_print_order();
}

sub _print_order {
  my $self = shift;
  require IBEX::Print;
  my $prn = $self->{'printer'} || $self->{'drs'}->{'rxprn'} || $self->{'drs'}->{'prn'};
  ##don't try to print the prescriptions if no prescriptions were selected
  if ( $self->{'pdf'} eq 'Y' ) {
    foreach my $fl ( @{ $self->{'pdf_files'} } ) {
      IBEX::Print::make_print( $prn, $fl, 1 );
    }
  }
  elsif (!exists $self->{'rxtemplate'}) {
    my $fmlt = $self->{'root'} . 'temp' . $IBEX::DIR . $self->{user} . time() . 'mlt.txt';
    open my $flh, '>>', $fmlt;
    print $flh @{ $self->{'formatted_output'} };
    close $flh;
    IBEX::Print::make_print( $prn, $fmlt, 1 );
  }
  if ( $self->{'printer'} && $self->{'drs'}->{'rxprn'} != $self->{'printer'} ) {
    $self->{'idb'}->execute( "UPDATE drs SET rxprn=? WHERE num=?", $self->{'printer'}, $self->{'user'} );
  }
  return;
}

sub _process_chart_write {
  my $self = shift;
  
  return unless exists $self->{'los'}; # only rc Changes of Deny are done

  my @chartlines;
  my @losecs   = @{$self->{'los'}};
  my @parts    = @{$self->{'nctnam'}};
  my @data     = @{$self->{'nctdtl'}};
  for (@{$self->{'nctnam'}}) {
    push @chartlines, IBEX::EMR::Line->new({
      'sys_time' => $self->{'sysdate'},
      'user'     => $self->{'user'},
      'losecs'   => (shift @losecs),
      'nct'      => IBEX::EMR::NCT_RX,
      'section'  => IBEX::EMR::SECT_RX,
      'part'     => (shift @parts),
      'data'     => (shift @data),
    });
  }

  $self->{'emr'}->write_lines(@chartlines);
  IBEX::CHART::on_chart_write( $self->{'idb'}, $self->{'ibex'}, $self->{'user'}, $self->{'site'}, $self->{'org'} );
}

sub _prepare_print {
  my( $self, $rx ) = @_;

  my $patient = $self->{'patient'}->get_all_fields();
  @{ $patient }{ keys %{$self->{'adr_info'}} } = values %{$self->{'adr_info'}};

  $patient->{'patname'} = IBEX::HEADER::patname($patient);
  $patient->{'drextender'} = $patient->{'drextender'} || 0;

  $rx->{'notes'} =~ s/^\s+//;
  $rx->{'notes'} =~ s/\s*$//;
  $rx->{'notes'} =~ s/\n{2,}/\n\n/g;

  $rx->{'shortnote'} =~ s/^\s+//;
  $rx->{'shortnote'} =~ s/\s*$//;
  $rx->{'shortnote'} =~ s/\n{2,}/\n\n/g;


  my $user_sql = 'select first,last from drs where num=?';
  my $username= $self->{'idb'}->select_row ($user_sql,$rx->{'ordered_user'});
  $rx->{'ordered_user_num'} = $rx->{'ordered_user'};
  $rx->{'ordered_user'} = "$username->{'first'} $username->{'last'}";
  my $nx = index( $rx->{'drugname'}, ' : ' );
  my $drugname = $nx == -1 ? $rx->{'drugname'} : substr $rx->{'drugname'}, 0, $nx;
  $drugname .= ' (REPRINT)' if $self->{'reprint'};
  push @{ $self->{'nctnam'} }, $drugname;
  push @{ $self->{'los'} }, $rx->{'lastlosecs'};

  my $druginfo;
  $druginfo = substr( $rx->{'drugname'}, $nx + 3 ) if $nx > 0;

  my $duration_override_text;
  if ($rx->{'duration'} =~ /\S/) {
    if (exists $duration_override_descriptions->{$rx->{'duration'}}) {
      $duration_override_text = $duration_override_descriptions->{$rx->{'duration'}};
    } else {
      $duration_override_text = $rx->{'duration'};
    }
  }

  my $final_diagnosis_text;
  if ($rx->{'ctl_sub_indication'} =~ /\S/) {
    if (exists $final_diagnosis_descriptions->{$rx->{'ctl_sub_indication'}}) {
      $final_diagnosis_text = $final_diagnosis_descriptions->{$rx->{'ctl_sub_indication'}};
    } else {
      $final_diagnosis_text = $rx->{'ctl_sub_indication'};
    }
  }

  my $DRC_RX_print_info;
  ## If we don't have an NDC, it should mean that a non-med is getting ordered, so skip
  ## the things we can't fill out
  if ($rx->{'ndc'}) {
    $druginfo .= ' : Quantity: *** ' . $rx->{'quantity'} . ' ***  Unit: ' . $rx->{'punit'} . '.' .
                 ' Route: ' . $rx->{'route'} . '.' .
                 ' Schedule: ' . $rx->{'pschedule'} . '.' .
                 ( $rx->{'daily_med_mme'} =~ /\S/ ? " Daily MED/MME: $rx->{'daily_med_mme'}." : '' ) .
                 ' Dispense: *** ' . $rx->{'dispense'} . ' *** ';
    $druginfo .= ' Unit: ' . $rx->{'disp_punit'} . '.' if $rx->{'dispense_unit'} =~ /\S/;
    $druginfo .= "\n" . ' Duration Override Reason: ' . $duration_override_text if defined $duration_override_text;
    $druginfo .= "\n" . ' Antimicrobial Indication: ' . $rx->{'disp_indication'} if $rx->{'disp_indication'} =~ /\S/;
    $druginfo .= "\n" . ' Rx Indication: ' . $final_diagnosis_text if defined $final_diagnosis_text;
    $druginfo .= "\n" . (($rx->{'substitute'} eq 'Y') ? 'May substitute.' : 'Dispense as written.');
    $druginfo .= ' Refills: *** ' . ($rx->{'refills'} ? $rx->{'refills'} : ZERO_REFILLS()) . ' ***';
    if ( $rx->{'do_erx'} ) {
      unless (exists $self->{'pharmacy_locations'}{$self->{'pharm_val'}}) {
        my $erx = IBEX::WS::ERx->new($self->{'idb'},
          {
            'rcopia' => $self->{'pharm_val'},
            'org' => $self->{'org'}
          }
        );
        my $response = $erx->send_command('search_pharmacy');
        if ($response->{'PharmacyList'}) {
          $self->{'pharmacy_locations'}{$self->{'pharm_val'}} =
            $response->{'PharmacyList'}->{'Pharmacy'}->[0]; ## sending an Rcopia ID will get one result
        }
      }
      my $pharmacy_info = $self->{'pharmacy_locations'}{$self->{'pharm_val'}};
      $druginfo .= "\nSubmitted for delivery. Pharmacy: $pharmacy_info->{'Name'} " .
                   "$pharmacy_info->{'Address1'} $pharmacy_info->{'Address2'}, " .
                   "$pharmacy_info->{'City'}, $pharmacy_info->{'State'} $pharmacy_info->{'Phone'}";

      if ($self->{'supervisor'}) {
        if (!$self->{'supervisor_data'}) {
          $self->_set_supervisor_data();
        }
        $druginfo .= "\nSupervisor: $self->{'supervisor_data'}->{'last'}, $self->{'supervisor_data'}->{'first'}";
      }
    }

    if ( $rx->{'interactions'} ) {
      foreach my $interact ( split( /\|/, $rx->{'interactions'} ) ) {
        my( $dnum, $inttype, $drug ) = split( /\^/, $interact );
        $drug = IBEX::Escape::html_unescape($drug);
        $druginfo .= "\nPOTENTIAL $inttype: $drug";
        if ( exists $rx->{'overrides'} && exists $rx->{'overrides'}->{$dnum} ) {
          $druginfo .= "\nOverride Rationale: " . join ', ', @{ $rx->{'overrides'}->{$dnum} };
        }
      }
    }

    if ( defined $rx->{'DRC_status'} ) {
      # Insert data in to the ibex..drc_results table
      my $insert = 'INSERT INTO drc_results (ibex, num, type, site, usr, status, message, percent_over, override_description, sysdate)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';
      $self->{'idb'}->execute($insert, $self->{'ibex'}, $rx->{'lastlosecs'}, 'P', $self->{'site'}, $self->{'user'}, $rx->{'DRC_status'}, $rx->{'DRC_message'}, $rx->{'DRC_percent_over'},
                       $rx->{'DRC_override'}, $self->{'sysdate'});

      my $ERR = $self->{'idb'}->error();
      if ( $ERR->num() > 0 ) {
        IBEX::Utils::dtfl( $insert, $ERR->text(), $self->{'root'}, $self->{'site'} );
      }

      # Add line to the chart entry
      if ( $rx->{'DRC_override'} =~ /\S/ && !$self->{'reprint'} ) {
        my $DRC_override = $rx->{'DRC_override'};
        my $DRC_message  = $rx->{'DRC_message'};
        $druginfo .= "\n$DRC_message - Rationale: $DRC_override";
        $DRC_RX_print_info = "$rx->{'DRC_message'} - Rationale: $rx->{'DRC_override'}";
      }
    }
  }
  else {
    ## set the values that can't be changed to N/A for Free Text orders for interfaces
    $rx->{'schedule'} = $rx->{'route'} = $rx->{'dispense'} = $rx->{'disp_punit'} = $rx->{'punit'} = $rx->{'quantity'} = $rx->{'refills'} = NOT_APPLICABLE;
  }

  s/&?\^m=// foreach($rx->{'notes'}, $rx->{'shortnote'});
  my @all_notes;
  push @all_notes, $rx->{'pharmacy_note_prefix'} . ' ' . (
    $rx->{'pharmacy_note'} ? $rx->{'pharmacy_note'} : (
      $rx->{'pharmacy_note_prefix'} eq 'GHB:' ? '________________________________________________' : '_________________________'
    )
  ) if $rx->{'pharmacy_note_prefix'};
  push @all_notes, $rx->{'shortnote'}       if $rx->{'shortnote'} =~ /\S/;
  push @all_notes, $rx->{'notes'}           if $rx->{'notes'}     =~ /\S/;
  push @all_notes, @{$self->{'extra_opts'}} if @{$self->{'extra_opts'}};

  my $note_segment;
  if (@all_notes && $rx->{'action'} ne 'rxchange_deny') {
    $note_segment = IBEX::EMR::Line::DataSegment->new({
      'chart_writer' => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN,
      'value'        => NOTE_DELIMITER . join(NOTE_DELIMITER, @all_notes),
    });
  }

  my $meta_opts_segment;
  if (grep {/\S/} @{$self->{'meta_opts'}}) {
    $meta_opts_segment = IBEX::EMR::Line::DataSegment->new({
      'chart_writer' => IBEX::EMR::Line::DataSegment::TYPE_META,
      'value'        => NOTE_DELIMITER . join(NOTE_DELIMITER, grep {/\S/} @{$self->{'meta_opts'}}),
    });
  }

  # Save the information created for the Chart
  my $auth_method_used = '';
  if ( AUTH_METHOD_DESCRIPTIONS()->{$self->{'auth_method_used'}} ) {
    $auth_method_used = "\nAuthenticated using " . AUTH_METHOD_DESCRIPTIONS()->{$self->{'auth_method_used'}};
  } elsif ( AUTH_METHOD_DESCRIPTIONS()->{$self->{'auth_method'}} ) {
    $auth_method_used = "\nAuthenticated using " . AUTH_METHOD_DESCRIPTIONS()->{$self->{'auth_method'}};
  }
  my $chart_info = [IBEX::EMR::Line::DataSegment->new({
    'chart_writer' => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN,
    'value'        => $druginfo . $auth_method_used . ($note_segment || $meta_opts_segment ? "\n" : ''),
  })];

  if ($self->{'reprint'}) {
    # Get the drc override rationale for reprint
    my $rationale = $self->{'idb'}->select_row( 'SELECT message, override_description FROM drc_results WHERE site = ? AND IBEX = ? AND num = ?',
                                      $self->{'site'}, $self->{'ibex'}, $self->{'reprint'} );
    $DRC_RX_print_info = "$rationale->{'message'} - Rationale: $rationale->{'override_description'}" if $rationale->{'override_description'} =~ /\S/;
  }
  unless ($self->{'reprint'}) {
    if ($note_segment || $meta_opts_segment) {
      push @$chart_info, IBEX::EMR::Line::DataSegment->new({
        'chart_writer' => IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX,
        'value'        => '<B>Notes: </B>',
      });
      for ($note_segment, $meta_opts_segment) {
        push @$chart_info, $_ if $_;
      }
    }
  }

  push @{ $self->{'nctdtl'} }, $chart_info;

  # If the order is using e-Rx, skip printing orders
  return unless $rx->{'do_print'};

  my $org = $self->{'org'}->get_all_fields();
  my $hospname = $org->{'name'};

  my $erx_epcs_reprint = ($self->{'reprint'} && $rx->{'dea_schedule'}) ? EPCS_REPRINT_MSG : '';

  require IBEX::PostScript::Template;
  my $FL = $self->{'root'} . 'temp' . $IBEX::DIR . $rx->{'ndc'} . $rx->{'drug'} . $self->{'user'};
  if ( $self->{'pdf'} eq 'Y' ) {
    $FL .= '.pdf';

    my $notes_pdf = join '\n', @all_notes;
    $notes_pdf =~ s/&?\^m=//;
    $notes_pdf = IBEX::Escape::chart_unescape($notes_pdf);

    push @{ $self->{'pdf_files'} }, $FL;
    IBEX::PostScript::Template::pdftemplate(
      $self->{'idb'}, $FL, $self->{'printer'}, $self->{'root'}, $self->{'ibex'}, $rx->{'drugname'}, $rx->{'dispense'},
      $rx->{'quantity'}, $rx->{'punit'}, $rx->{'pschedule'}, $notes_pdf, $rx->{'route'}, $self->{'site'}, $rx->{'ordered_user_num'},
      $rx->{'refills'}, ($rx->{'substitute'} eq 'Y'), $rx->{'disp_punit'}, $erx_epcs_reprint, $duration_override_text, $rx->{'daily_med_mme'},
      $rx->{'ctl_sub_indication'},
    );
  }
  elsif ( exists $self->{'rxtemplate'} ) {
    $FL .= '.txt';
    my @note_content;
    my $qdelim = quotemeta(NOTE_DELIMITER);
    foreach(@all_notes) {
      next unless /\S/;
      s/(?:$qdelim)+/ /g;
      push(@note_content, $_);
    }

    my $notes_ps = join ', ', @note_content;
    $notes_ps =~ s/&?\^m=//;

    push @{ $self->{'ps_files'} }, $FL;
    IBEX::PostScript::Template::pstemplate(
      $FL,                     $self->{'printer'},           $self->{'rxtemplate'}, $patient,
      $self->{'drs'},          $rx->{'drugname'},            $rx->{'dispense'},     $rx->{'quantity'},
      $rx->{'punit'},          $rx->{'pschedule'},           $notes_ps,             $rx->{'route'},
      $self->{'drs'}->{'dea'}, $self->{'drs'}->{'mln'},      uc $hospname,          $rx->{'ordered_user'},
      $org->{'rxcustomid'},    $self->{'drs'}->{'rxcustom'}, $rx->{'refills'},      ($rx->{'substitute'} eq 'Y'),
      $rx->{'disp_punit'},     $erx_epcs_reprint,            $duration_override_text,     $rx->{'daily_med_mme'},
      $rx->{'ctl_sub_indication'},
      $self->{'att_doctor'}     #The attending doctor has to be the last field in the argument list
    );
  }
  else {
    require 'lib47.ibx';
    my %popts = $self->{'print_opts'} ? %{ $self->{'print_opts'} } : ();
    $popts{'ptype'}         = $self->{'ptype'};
    $popts{'ndc'}           = $rx->{'ndc'};
    $popts{'drugname'}      = $rx->{'drugname'};
    $popts{'dispense'}      = $rx->{'dispense'};
    $popts{'unit'}          = $rx->{'punit'};
    $popts{'quantity'}      = $rx->{'quantity'};
    $popts{'tid'}           = $rx->{'pschedule'};
    $popts{'daily_med_mme'} = $rx->{'daily_med_mme'};
    $popts{'route'}         = $rx->{'route'};
    $popts{'drug'}          = $rx->{'drug'};
    $popts{'refills'}       = $rx->{'refills'};
    $popts{'substitute'}    = $rx->{'substitute'};
    $popts{'dispense_unit'} = $rx->{'disp_punit'};
    $popts{'ordered_user'}  = $rx->{'ordered_user'};
    $popts{'drc_rationale'} = $DRC_RX_print_info;
    $popts{'cs_reprint'}    = $self->{'reprint'} && $rx->{'dea_schedule'};
    $popts{'duration'}      = $duration_override_text;
    $popts{'ctl_sub_indication'} = $rx->{'ctl_sub_indication'}; # Only send the diagnosis _code_ to printouts, to address patient privacy issues

    push @all_notes, @{$self->{'meta_opts'}} if @{$self->{'meta_opts'}};
    $popts{'notes'} = join "\n", @all_notes;

    my %gender = (
                   'M' => 'Male',
                   'F' => 'Female',
                   'O' => 'Other',
                   'U' => 'Unknown'
                 );
    my $sex = $gender{ $patient->{'gender'} } || $patient->{'gender'};

    my $age = $patient->{'age'};
    $age .= $patient->{'ageunits'} if $patient->{'ageunits'} ne 'Y';

    my $patline = 'Name: ' . $patient->{'patname'} . '  Age: ' . $age . '  Gender: ' . $sex;

    my $weight;
    if ( $patient->{'weight'} != 0 ) {
      $weight = sprintf( '  Wt: %.1f Kg', abs( $patient->{'weight'} ) );
    }
    if ( $patient->{'weight'} < 0 ) { $weight .= ' (est.)'; }

    require IBEX::Print;
    $patline .= $weight if ( $weight );
    $patline .= "  MR: " . IBEX::Print::mask_medrec($patient->{'medrec'}) if ( $patient->{'medrec'} =~ /\S/ );

    my $prepline = '  Prepared: ' . IBEX::Time::date2str( $self->{'sysdate'} ) . ' by ' . $self->{'drs'}->{'first'} . ' ' . $self->{'drs'}->{'last'};
    $prepline = ' ' x ( ( 80 - length($prepline) ) / 2 ) . $prepline;

    my @output = lib47_RxPrint( $org, $self->{'drs'}, $patient, \%popts );
    if ( $self->{'ptype'} eq 'P' ) {
      push @{ $self->{'formatted_output'} }, IBEX::Print::text2ps( \@output, $patline, $prepline, $hospname, 'PRESCRIPTION', $org, $patient, 3 );
    }
    else {
      push @{ $self->{'formatted_output'} }, IBEX::Print::text2pcl( \@output, $patline, $prepline, '', $hospname, 'PRESCRIPTION' );
    }
  }
  return;
}

sub _process_erx_submit {
  my ($self, $erx_orders) = @_;
  # prepare the data for the Java submits
  my $org_preferences = IBEX::SitePreferences->new($self->{'idb'}, $self->{'site'})->{'prefs'}->{IBEX::SitePreferences::ORG_PREFERENCES()};
  my $supervisor = $self->{'supervisor_data'} || {};
  if ($self->{'supervisor'} && !%{$supervisor}) {
    $supervisor = $self->_set_supervisor_data();
  }

  my @order_info;
  foreach my $order ( @{$erx_orders} ) {
    my $rx = $self->{'rx'}->{$order->{'drug_id'}};

    my $denorm = $self->{'drugdb'}->get_drug_info_by_ndc([$rx->{'ndc'}])->[0];

    my $nadean = $rx->{'nadean'} || $self->{'nadean'} || '';
    my $pharmacy_notes = $nadean ? 'NADEAN: ' . $nadean : '';
    $pharmacy_notes = 'GHB: ' . $rx->{'ghb'} if $rx->{'ghb'};
    
    if ($rx->{'ctl_sub_indication_description'} || $rx->{'ctl_sub_indication'}) {
      $pharmacy_notes .= ' - ' if $pharmacy_notes;
      $pharmacy_notes .= ( 'Rx Indication: ' . $rx->{'ctl_sub_indication'} );
    }
    if ($rx->{'daily_med_mme'} =~ /\S/) {
      $pharmacy_notes .= ' - ' if $pharmacy_notes;
      $pharmacy_notes .= ( 'Daily MED/MME: ' . $rx->{'daily_med_mme'} );
    }
    if ($rx->{'duration'} =~ /\S/) {
      $pharmacy_notes .= ' - ' if $pharmacy_notes;
      $pharmacy_notes .= ( 'Duration Override Reason: ' . ( $duration_override_descriptions->{$rx->{'duration'}} || $rx->{'duration'} ) );
    }
    if ($self->{'notes'}) {
      $pharmacy_notes .= ' - ' if $pharmacy_notes;
      $pharmacy_notes .= $self->{'notes'};
    }

    my $org_preferences = IBEX::SitePreferences->new($self->{'idb'}, $self->{'site'})->{'prefs'}->{IBEX::SitePreferences::ORG_PREFERENCES()};

    my $order_info = {
      'ibex'     => $self->{'ibex'},
      'orderId'  => ( $rx->{'order_number'} || $rx->{'base_order_number'} ),
      'provider' => {
        'username' => $self->{'drs'}->{'rcopia_username'},
        'externalId' => $org_preferences->{'erx_external_id'},
        'officeName' => $self->{'org'}->get_field('name'),
        'address1'   => $self->{'org'}->get_field('street_1'),
        'address2'   => $self->{'org'}->get_field('street_2'),
        'city'       => $self->{'org'}->get_field('city'),
        'state'      => $self->{'org'}->get_field('state'),
        'zip'        => $self->{'org'}->get_field('zip'),
        'phone'      => $org_preferences->{'phone'},
        'fax'        => $org_preferences->{'fax'},
      },
      'supervisor' => {
        'username'  => ( $supervisor->{'rcopia_username'} | '' ),
        'firstName' => ( $supervisor->{'first'} | '' ),
        'lastName'  => ( $supervisor->{'last'} | '' ),
        'address1'  => ( $supervisor->{'addr1'} | '' ),
        'address2'  => ( $supervisor->{'addr2'} | '' ),
        'city'      => ( $supervisor->{'city'} | '' ),
        'state'     => ( $supervisor->{'state'} | '' ),
        'zip'       => ( $supervisor->{'zip'} | '' ),
        'phone'     => ( $supervisor->{'phone'} | '' ),
        'fax'       => ( $supervisor->{'fax'} | '' ),
        'dea'       => ( $supervisor->{'dea'} | '' ),
        'npi'       => ( $supervisor->{'npi'} | '' ),
      },
      'drug' => {
        'rcopiaId'              => $rx->{'erx_rcopia'},
        'ndc'                   => $rx->{'erx_ndc'},
        "brandName"             => $denorm->{'med_name'},
        "form"                  => $denorm->{'dose_form'},
        "strength"              => $denorm->{'strength'},
        "drugDescription"       => $denorm->{'med_name'} . ' ' . $denorm->{'strength'} . ' ' . $denorm->{'dose_form'},
        "isControlledSubstance" => $rx->{'dea_schedule'} > 0 ? 'true' : 'false',
      },
      "patient" => {
        "rcopiaId" => $self->{'patient'}->get_field('rcopia'),
        "insurance" => $self->{'insurance'},
      },
      "pharmacy" => {
        "rcopiaId" => ( $rx->{'pharmacy'} || $self->{'pharm_val'} ), # rx change reques must go to the original pharmacy
      },
      "observation" => {
        "weight"   => abs($self->{'patient'}->get_field('weight')),
        "height"   => abs($self->{'patient'}->get_field('height')),
        "age"      => $self->{'patient'}->get_field('age'),
        "ageunits" => $self->{'patient'}->get_field('ageunits'),
      },
      "dose"                  => $rx->{'quantity'} | '',
      "doseUnit"              => $rx->{'ounit'} | '',
      "route"                 => $rx->{'route'} | '', 
      "doseTiming"            => $rx->{'pschedule'} | '',
      "quantity"              => $rx->{'dispense'} | '',
      "quantityUnit"          => $rx->{'disp_punit'} | '',
      "refills"               => $rx->{'refills'} | '',
      "substitutionPermitted" => lc $rx->{'substitute'},
      "otherNotes"            => $pharmacy_notes,
      "patientNotes"          => $rx->{'shortnote'} | '',
      "nadean"                => $nadean,
      "comments"              => '',
    };
    
    $rx->{'action'} ||= '';
    if ($rx->{'type'} eq CHANGES_ORDER) {
      $order_info->{'action'} = $rx->{'action'};
      $order_info->{'notificationID'} = $rx->{'notification_id'};
      $order_info->{'rxchangeType'} = $rx->{'rxchange_type'};
      $order_info->{'changeCode'} = $rx->{'change_code'};
      $order_info->{'changeNote'} = $rx->{'change_note'};
      $order_info->{'baseOrderId'} = $rx->{'base_order_number'};
      $order_info->{'baseRxRcopia'} = $rx->{'base_rx_rcopia'};
      $order_info->{'changeRxRefNo'} = $rx->{'change_rx_ref_no'};
      $order_info->{'drug'}->{'drugDescription'} = $rx->{'drug_description'};
      
    } elsif ($rx->{'type'} eq REFILLS_ORDER) {
      $order_info->{'action'} = $rx->{'action'};
      $order_info->{'notificationID'} = $rx->{'notification_id'};
      $order_info->{'rxchangeType'} = $rx->{'rxchange_type'};
      $order_info->{'changeCode'} = $rx->{'change_code'};
      $order_info->{'changeNote'} = $rx->{'change_note'};
      $order_info->{'baseOrderId'} = $rx->{'base_order_number'};
      $order_info->{'baseRxRcopia'} = $rx->{'base_rx_rcopia'};
      $order_info->{'changeRxRefNo'} = $rx->{'change_rx_ref_no'};
      $order_info->{'drug'}->{'drugDescription'} = $rx->{'drug_description'};
      
    } else {
      $order_info->{'action'} = '';
    }
    push @order_info, $order_info;
  }

  print "content-type:application/json\n\n", JSON::to_json( { "prescriptions" =>  \@order_info } );
  
  exit;
}

## Method: _set_supervisor_data
##
## Purpose: Gather the information for a supervisor
##
## Params: None
##
## Returns: A hash ref of fields needed for the supervisor, after setting it as a property on the object
sub _set_supervisor_data {
  my $self = shift;

  return $self->{'supervisor_data'} = $self->{'idb'}->select_row('SELECT rcopia_username, first, last, addr1, addr2, city, state, zip, phone, fax, dea, npi FROM drs WHERE num=?', $self->{'supervisor'});
}

## Method: strip_zeroes
##
## Purpose: remove leading and trailing zeroes, as well as decimal points with nothing behind them
##
## Params: 0 - the number that needs the zeroes stripped
##
## Returns: The string with leading or trailing zeroes
sub strip_zeroes {
  my $value = shift;
  $value =~ s/^(0*(\d+))/$2/; ## strip leading zeroes 012 -> 12
  $value =~ s/\.0*$|(\.\d+)0+$/$1/; ## strip trailing zeroes and decimals without anything 2. -> 2, 3.4500 -> 3.45
  return $value;
}

sub check_auth {
  my $self = shift;

  my $auth_info = $self->get_auth_info();
  if ($auth_info->{'method'} eq 'N') {
    return 1;
  }
  elsif ($self->{'auth_failure'}) {
    require IBEX::UserPreferences;
    my $prefs = IBEX::UserPreferences->new($self->{'idb'}, $self->{'user'});
    if ($self->{'auth_wants_mail'} ne $prefs->get(IBEX::UserPreferences::MED_SVC_AUTH_PULSEMAIL())) {
      $prefs->set(IBEX::UserPreferences::MED_SVC_AUTH_PULSEMAIL(), $self->{'auth_wants_mail'});
      $prefs->save();
    }
    if ($self->{'auth_wants_mail'}) {
      require IBEX::Mail::Internal;
      my $internal_mail = IBEX::Mail::Internal->new({
        'db'       => $self->{'idb'},
        'site'     => $self->{'site'},
        'mailroot' => $self->{'org'}->get_field('mailroot'),
      });

      if ($internal_mail) {
        my $patient_name = $self->{'patient'}->get_field('lname') . ', ' . $self->{'patient'}->get_field('fname');
        $internal_mail->send_message({
          'from'    => 0,
          'to'      => $self->{'user'},
          'subject' => 'Prescriptions Failed Authentication',
          'message' => 'Since you were unable to authenticate prescriptions '
                    .  "for $patient_name, follow hospital policy to manually sign.\n\n"
                    .  '<a href="/ibex07.ibx?p=' . $self->{'patient'}->get_field('ibex') . '">Prescriptions</a>',
        });
      }
    }
    return 1;
  }
  else {
    my $token = IBEX::SecurityToken->new({
      'dbh'   => $self->{'idb'},
      'token' => $auth_info->{'token'}
    });
    if ($token->verify($auth_info->{'content'})) {
      $token->delete();
      $self->{'auth_method'} = $auth_info->{'method'};
      return 1;
    }
    else {
      return 0;
    }
  }
}

sub get_auth_info {
  my $self = shift;

  my $auth_settings = $self->get_auth_settings();
  my %auth_precedence = (
    'A' => 4,
    'O' => 3,
    'B' => 2,
    'P' => 1,
    'N' => 0
  );
  my @auth_precedence_reverse = ('N', 'P', 'B', 'O', 'A');
  my $ordered_drugs = $self->_get_ordered_drugs();
  my $content = join '', sort map { $_->{'ndc'} . $_->{'dose'} } @{$ordered_drugs};
  my $auth_method;
  foreach my $drug (@{$ordered_drugs}) {
    if ($auth_precedence{$auth_settings->{$drug->{'auth_method'}}} > $auth_method) {
      $auth_method = $auth_precedence{$auth_settings->{$drug->{'auth_method'}}};
    }
  }
  $auth_method = $auth_precedence_reverse[$auth_method];
  $content .= $auth_method;
  return {
    'method' => $auth_method,
    'token' => $self->{'auth_token'},
    'content' => $content
  };
}

sub get_auth_settings {
  my $self = shift;

  my $org_opts = IBEX::OrgOptions->new($self->{'org'}->get_field('opts'));
  return {
    'rx'     => 'N',
    'rx_cs'  => 'N',
    'erx'    => $org_opts->get_option(IBEX::OrgOptions::ERX_AUTHENTICATION()),
    'erx_cs' => 'N'
  };
}

sub _get_ordered_drugs {
  my $self = shift;

  my @ordered_drugs;
  foreach my $drug (@{ $self->{'rx_order'} }) {
    next if $drug->{'add_quick_list'};

    my $rx = $self->{'rx'}->{$drug->{'drug_id'}};

    my $dose = $rx->{'original_quantity'};
    my $controlled = $rx->{'dea_schedule'} > 0 ? 1 : 0;
    my $order_method = $self->{'send_to'} eq 'erx' && !$controlled ? 'electronic' : 'print';
    my $auth_method = 'rx';
    if ($order_method eq 'electronic') {
      $auth_method = 'e' . $auth_method;
    }
    if ($controlled) {
      $auth_method .= '_cs';
    }
    my $ndc = '';
    my $name;
    if ($drug->{'type'} == RXL_DRUG_ORDER || $drug->{'type'} == RXL_GROUP_ORDER) {
      my $res = $self->{'quicklist_drugs'}{$drug->{'rxl_id'}};
      $ndc = $res->{'ndc'};
      $name = $res->{'brand'} . ' : ' . $res->{'doseform'} . ' : ' . $res->{'strength'} . ' : ' . $res->{'route'};
    }
    elsif ($drug->{'type'} eq SEARCH_ORDER) {
      my $res = $self->{'drugdb'}->get_drug_info_by_ndc([$rx->{'ndc'}])->[0];
      $ndc = $res->{'ndc'};
      $name  = $res->{'brand'} . ' : ' . $res->{'dose_form'} . ' : ' . $res->{'strength'} . ' : ' . $res->{'route'};
    }
    elsif ($drug->{'type'} eq FAILURE_ORDER) {
      my $sql = 'SELECT ndc FROM rx WHERE ibex = ? AND losecs = ?';
      my @sql_params = ($self->{'ibex'}, $drug->{'losecs'});
      my $failed_order = $self->{'idb'}->select_row($sql, @sql_params);
      my $drug_info = $self->{'drugdb'}->get_drug_info_by_ndc([$failed_order->{'ndc'}])->[0];
      $ndc = $drug_info->{'ndc'};
      $name = $drug_info->{'brand'} . ' : ' . $drug_info->{'dose_form'} . ' : ' . $drug_info->{'strength'} . ' : ' . $drug_info->{'route'};
    }
    elsif ($drug->{'type'} eq NON_MED_ORDER) {
      $name = $rx->{'non_meds'};
      $controlled = 0;
      $order_method = 'print';
      $auth_method = 'rx';
    }
    elsif ($drug->{'type'} == RECALL_ORDER) {
      my @FLDS = split /\|/, $self->{'recall_drug'}->{$drug->{'rxr_num'}};
      $name = $FLDS[0];
      $ndc = $FLDS[2];
    }
    $name =~ /^(\w+)/;
    $name = $1;
    push @ordered_drugs, {
      'ndc' => $ndc,
      'name' => $name,
      'dose' => $dose,
      'controlled' => $controlled,
      'order_method' => $order_method,
      'auth_method' => $auth_method
    };
  }
  @ordered_drugs = sort { $a->{'name'} cmp $b->{'name'} || $a->{'dose'} cmp $b->{'dose'} } @ordered_drugs;
  return \@ordered_drugs;
}

1;
